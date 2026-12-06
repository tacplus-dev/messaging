#!/usr/bin/env bash
# Stages the build context of a release image (.github/workflows/release.yml): what the Dockerfile COPYs, from
# the released commit's gated checkout (its sources and the crates its gates generated), and the Dockerfile.
#
# Usage:  ci/release-context.sh CHECKOUT DEST
#
# The Dockerfile is the checkout's own when it builds the binary itself (a build stage, FROM ... AS build). A tag
# from before that (v0.1.1, whose Dockerfile copies a binary of the gates' machine) takes this repository's, whose
# build stage must then be the build image the tag's tacplus.lock pins: the binary is built by the toolchain the
# tag was gated with, or not at all. A tag without tacplus.lock (v0.1.0) cannot be rebuilt as it was gated and is
# refused (#2: release the next patch instead). Tested by ci/release_test.sh.
set -euo pipefail

src="$(cd "$1" && pwd)"
dest="$2"
root="$(cd "$(dirname "$0")/.." && pwd)"

lock="$src/tacplus.lock"
[[ -f "$lock" ]] || { echo "release-context.sh: $src has no tacplus.lock: it cannot be built as it was gated" >&2; exit 1; }
build_image="$(sed -n -E 's/^build_image:[[:space:]]*"?([^"[:space:]]+)"?.*$/\1/p' "$lock" | head -1)"
[[ "$build_image" == *@sha256:* ]] || { echo "release-context.sh: $lock names no build_image by digest" >&2; exit 1; }
[[ -d "$src/target/generated-sources" ]] \
  || { echo "release-context.sh: $src has no target/generated-sources: run its gates first" >&2; exit 1; }

dockerfile="$src/Dockerfile"
grep -qE '^FROM [^ ]+ AS build$' "$dockerfile" || dockerfile="$root/Dockerfile"
stage="$(sed -n -E 's/^FROM ([^ ]+) AS build$/\1/p' "$dockerfile")"
[[ "$stage" == "$build_image" ]] \
  || { echo "release-context.sh: the Dockerfile builds in ${stage:-nothing}, not $build_image (tacplus.lock)" >&2; exit 1; }

rm -rf "$dest"
mkdir -p "$dest/target"
cp "$dockerfile" "$dest/Dockerfile"
cp -R "$src/Cargo.toml" "$src/Cargo.lock" "$src/src" "$src/proto" "$dest/"
cp -R "$src/target/generated-sources" "$dest/target/"
echo "context: $(git -C "$src" rev-parse HEAD), $([[ $dockerfile == "$src/Dockerfile" ]] && echo its own || echo this) Dockerfile, built in $build_image"
