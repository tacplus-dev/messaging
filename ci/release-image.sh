#!/usr/bin/env bash
# Builds the release image (.github/workflows/release.yml) from a context ci/release-context.sh staged, once per
# platform, and publishes them as one image.
#
# Usage:  ci/release-image.sh VERSION REVISION CONTEXT [TAG...]
#
# For each platform in PLATFORMS (default "arm64"; "amd64 arm64" builds both) it builds CONTEXT labelled with
# VERSION and REVISION, then starts it, to check that the binary runs there: with no LAUNCH_CMD the launcher (the
# entrypoint) refuses to start, and messaging itself loads and runs (with no BOOTSTRAP_CONFIG it then fails to
# start the service, in the chassis's words, which are not checked). With TAGs, each platform is pushed by digest
# and $IMAGE:<TAG> (each TAG) is pointed at all of them. Without, nothing is pushed: the dry run.
set -euo pipefail

version="$1"
revision="$2"
ctx="$(cd "$3" && pwd)"
shift 3
image="${IMAGE:-ghcr.io/tacplus-dev/messaging}"
source="${SOURCE:-https://github.com/tacplus-dev/messaging}"

digests=()
for arch in ${PLATFORMS:-arm64}; do
  case "$arch" in
    amd64 | arm64) ;;
    *) echo "release-image.sh: unsupported platform $arch (amd64, arm64)" >&2; exit 1 ;;
  esac
  build=(docker buildx build --platform "linux/$arch"
    --build-arg "VERSION=$version" --build-arg "REVISION=$revision"
    --label "org.opencontainers.image.source=$source")

  # Built into the local daemon and started (the build below is then cached).
  checked="messaging-release-check:$arch"
  "${build[@]}" --output "type=docker,name=$checked" "$ctx"
  if out="$(docker run --rm --platform "linux/$arch" -e LAUNCH_CMD= "$checked" 2>&1)" \
    || [[ "$out" != *"LAUNCH_CMD is not set"* ]]; then
    echo "release-image.sh: linux/$arch: the entrypoint is not the launcher: $out" >&2; exit 1
  fi
  out="$(docker run --rm --platform "linux/$arch" --entrypoint /usr/local/bin/messaging "$checked" 2>&1)" || true
  if [[ "$out" == *"error while loading shared libraries"* || "$out" == *"exec format error"* \
    || "$out" == *"/usr/local/bin/messaging: no such file"* ]]; then
    echo "release-image.sh: linux/$arch: messaging does not run: $out" >&2; exit 1
  fi
  echo "linux/$arch: starts under the launcher, and messaging runs"

  output="type=cacheonly"
  (($#)) && output="type=image,name=$image,push-by-digest=true,name-canonical=true,push=true"
  "${build[@]}" --output "$output" --metadata-file "$ctx-$arch.json" "$ctx"
  if (($#)); then
    digest="$(jq -r '."containerimage.digest"' "$ctx-$arch.json")"
    echo "linux/$arch: $image@$digest"
    digests+=("$image@$digest")
  fi
done

(($#)) || exit 0
refs=()
for tag in "$@"; do refs+=(-t "$image:$tag"); done
docker buildx imagetools create --annotation "index:org.opencontainers.image.source=$source" \
  "${refs[@]}" "${digests[@]}"
