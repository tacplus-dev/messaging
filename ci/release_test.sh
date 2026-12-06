#!/usr/bin/env bash
# Tests of the release scripts (.github/workflows/release.yml), run by `just gates`: the image tags a release
# gets (release-tags.sh), whether its GitHub release is Latest (release-latest.sh) and its notes
# (release-notes.sh), each in a scratch repository with the tags given; the build context of a tag
# (release-context.sh); and that the Dockerfile takes the launcher from the release it pins, its sha256 verified,
# builds in the build image tacplus.lock pins and pins every image by digest.
#
# Usage:  ci/release_test.sh
set -euo pipefail

ci="$(cd "$(dirname "$0")" && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
failures=0

check() { # name got want
  if [[ "$2" == "$3" ]]; then
    echo "ok   $1"
  else
    echo "FAIL $1: got [$2], want [$3]"
    failures=$((failures + 1))
  fi
}

# A fresh repository with one commit per tag given, each tag on its own commit, in that order.
repo() { # tag...
  rm -rf "$scratch/repo"
  git init -q "$scratch/repo"
  local t
  for t in "$@"; do
    git -C "$scratch/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "before $t"
    git -C "$scratch/repo" tag "$t"
  done
}
in_repo() { (cd "$scratch/repo" && "$@"); }

# Every script the workflow runs is executable in git (kernel's v0.1.2 failed before its gates on a mode 100644).
for s in "$ci"/*.sh; do
  check "$(basename "$s") is executable" "$(git -C "$ci" ls-files -s "$s" | cut -c1-6)" "100755"
done

# The first release: its own tag and the line's.
repo v0.1.0
check "first release: tags" "$(in_repo "$ci/release-tags.sh" v0.1.0)" "0.1.0 0.1"
check "first release: Latest" "$(in_repo "$ci/release-latest.sh" v0.1.0)" "--latest"
check "first release: notes list every commit" "$(in_repo "$ci/release-notes.sh" v0.1.0 | head -3)" \
  "Changes:

- before v0.1.0 ($(git -C "$scratch/repo" rev-parse --short v0.1.0))"

# A patch moves its line's tag.
repo v0.1.0 v0.1.1
check "patch: moves the line" "$(in_repo "$ci/release-tags.sh" v0.1.1)" "0.1.1 0.1"
check "patch: Latest" "$(in_repo "$ci/release-latest.sh" v0.1.1)" "--latest"
check "patch: notes since the previous release" "$(in_repo "$ci/release-notes.sh" v0.1.1 | head -1)" \
  "Changes since v0.1.0:"
check "patch: only its own commits" "$(in_repo "$ci/release-notes.sh" v0.1.1 | grep -c '^- ')" "1"

# A patch on an older line moves that line only, and is never Latest.
repo v0.1.0 v0.1.1 v0.2.0 v0.1.2
check "older line: its tag only" "$(in_repo "$ci/release-tags.sh" v0.1.2)" "0.1.2 0.1"
check "older line: not Latest" "$(in_repo "$ci/release-latest.sh" v0.1.2)" "--latest=false"
check "older line: notes since that line's last" "$(in_repo "$ci/release-notes.sh" v0.1.2 | head -1)" \
  "Changes since v0.1.1:"
check "newer line: its own line tag" "$(in_repo "$ci/release-tags.sh" v0.2.0)" "0.2.0 0.2"

# A release below its line's highest (re-published late) never moves the line tag back.
repo v0.1.0 v0.1.1 v0.1.2
check "not the line's highest: no line tag" "$(in_repo "$ci/release-tags.sh" v0.1.1)" "0.1.1"
check "not the highest: not Latest" "$(in_repo "$ci/release-latest.sh" v0.1.1)" "--latest=false"

# By version, not lexically: 0.1.10 is above 0.1.9, 0.10 above 0.9.
repo v0.1.9 v0.1.10
check "0.1.10 above 0.1.9: line tag" "$(in_repo "$ci/release-tags.sh" v0.1.10)" "0.1.10 0.1"
check "0.1.9 below 0.1.10: no line tag" "$(in_repo "$ci/release-tags.sh" v0.1.9)" "0.1.9"
check "0.1.10 notes since 0.1.9" "$(in_repo "$ci/release-notes.sh" v0.1.10 | head -1)" "Changes since v0.1.9:"
repo v0.9.0 v0.10.0
check "0.10.0 above 0.9.0: Latest" "$(in_repo "$ci/release-latest.sh" v0.10.0)" "--latest"
check "0.9.0 below 0.10.0: not Latest" "$(in_repo "$ci/release-latest.sh" v0.9.0)" "--latest=false"

# A pre-release is not a release: only its own tag, marked pre-release, and never a previous release.
repo v0.1.0 v0.2.0-rc.1 v0.2.0
check "pre-release: its own tag" "$(in_repo "$ci/release-tags.sh" v0.2.0-rc.1)" "0.2.0-rc.1"
check "pre-release: marked" "$(in_repo "$ci/release-latest.sh" v0.2.0-rc.1)" "--prerelease"
check "after a pre-release: notes since the last release" "$(in_repo "$ci/release-notes.sh" v0.2.0 | head -1)" \
  "Changes since v0.1.0:"

# Anything else is refused.
repo v0.1.0
for bad in 0.1.0 v0.1 v0.1.0.1 vX.Y.Z latest; do
  for s in release-tags.sh release-latest.sh release-notes.sh; do
    if in_repo "$ci/$s" "$bad" > /dev/null 2>&1; then
      check "$s refuses $bad" "accepted" "refused"
    else
      check "$s refuses $bad" "refused" "refused"
    fi
  done
done

# The build context of a tag: its own sources and generated crates, and a Dockerfile building in its pinned build
# image.
root="$ci/.."
lock_image="$(sed -n -E 's/^build_image:[[:space:]]*"?([^"[:space:]]+)"?.*$/\1/p' "$root/tacplus.lock")"
tag_tree() { # dockerfile lock_image
  rm -rf "$scratch/tag" "$scratch/ctx"
  mkdir -p "$scratch/tag/src" "$scratch/tag/proto" "$scratch/tag/target/generated-sources/model" "$scratch/tag/target/debug"
  git init -q "$scratch/tag"
  printf '%s\n' "$1" > "$scratch/tag/Dockerfile"
  [[ -z "$2" ]] || printf 'tacplus: 2.6.1\nbuild_image: %s\n' "$2" > "$scratch/tag/tacplus.lock"
  touch "$scratch/tag/Cargo.toml" "$scratch/tag/Cargo.lock" "$scratch/tag/src/main.rs" "$scratch/tag/proto/x.proto" \
    "$scratch/tag/target/generated-sources/model/lib.rs" "$scratch/tag/target/debug/messaging"
  git -C "$scratch/tag" add -A
  git -C "$scratch/tag" -c user.name=t -c user.email=t@t commit -q -m tag
}
own="FROM $lock_image AS build"
tag_tree "$own" "$lock_image"
"$ci/release-context.sh" "$scratch/tag" "$scratch/ctx" > /dev/null || true
check "context: a tag's own Dockerfile when it builds the binary" "$(cat "$scratch/ctx/Dockerfile" 2>/dev/null)" "$own"
check "context: the sources and the generated crates, not the gates' build" \
  "$(cd "$scratch/ctx" && find . -type f | sort | tr '\n' ' ')" \
  "./Cargo.lock ./Cargo.toml ./Dockerfile ./proto/x.proto ./src/main.rs ./target/generated-sources/model/lib.rs "
# v0.1.1: its Dockerfile copies the gates' binary, of their machine alone; this one builds it, in the same image.
tag_tree "COPY target/release/messaging /usr/local/bin/messaging" "$lock_image"
"$ci/release-context.sh" "$scratch/tag" "$scratch/ctx" > /dev/null || true
check "context: this Dockerfile for a tag whose own builds nothing" \
  "$(cmp -s "$scratch/ctx/Dockerfile" "$root/Dockerfile" && echo this || echo another)" "this"
refused() { # name
  if "$ci/release-context.sh" "$scratch/tag" "$scratch/ctx" > /dev/null 2>&1; then
    check "$1" "accepted" "refused"
  else
    check "$1" "refused" "refused"
  fi
}
tag_tree "COPY target/release/messaging /usr/local/bin/messaging" \
  "ghcr.io/tacplus-dev/tacplus/build:2.6.0@sha256:$(printf '0%.0s' {1..64})"
refused "context: refused when the tag was gated in another build image"
tag_tree "COPY target/release/messaging /usr/local/bin/messaging" ""
refused "context: refused for a tag without tacplus.lock (v0.1.0)"
tag_tree "$own" "$lock_image"
rm -rf "$scratch/tag/target/generated-sources"
refused "context: refused before the gates generated the crates"

# The image takes the launcher from a pinned tacplus-dev/launcher release, its sha256 verified by the build.
dockerfile="$root/Dockerfile"
check "Dockerfile: the launcher version pinned" \
  "$(grep -cE '^ARG LAUNCHER_VERSION=v[0-9]+\.[0-9]+\.[0-9]+$' "$dockerfile")" "1"
for arch in amd64 arm64; do
  check "Dockerfile: launcher-linux-$arch's sha256 pinned" \
    "$(grep -cE "^ARG LAUNCHER_SHA256_$arch=[0-9a-f]{64}$" "$dockerfile")" "1"
  check "Dockerfile: launcher-linux-$arch downloaded, its sha256 verified" \
    "$(grep -cE "^ADD --chmod=0755 --checksum=sha256:\\\$\{LAUNCHER_SHA256_$arch\} \\\\$" "$dockerfile")" "1"
done
check "Dockerfile: the image runs the launcher of its own platform" \
  "$(grep -cE '^COPY --from=launcher /launcher-\$\{TARGETARCH\} /usr/local/bin/launcher$' "$dockerfile")" "1"
check "Dockerfile: the launcher probes the plaintext health port" "$(grep -c '^ENV LAUNCH_CMD="messaging" HEALTH_PORT=8444$' "$dockerfile")" "1"
# The binary is built by the toolchain the commit is gated with: move the two together (`tacplus pin`).
check "Dockerfile: the build stage is tacplus.lock's build image" \
  "$(sed -n -E 's/^FROM ([^ ]+) AS build$/\1/p' "$dockerfile")" "$lock_image"
# Every image the build pulls is pinned by digest, never a moving tag: a FROM is scratch, an earlier stage, or
# name[:tag]@sha256:<64 hex>.
stages="$(sed -nE 's/^FROM .* AS ([^ ]+)$/\1/p' "$dockerfile")"
while read -r _ image _; do
  if [[ "$image" == scratch ]] || grep -qxF "$image" <<< "$stages"; then
    continue
  fi
  if [[ "$image" =~ ^[^@:]+(:[A-Za-z0-9._-]+)?@sha256:[0-9a-f]{64}$ ]]; then
    check "Dockerfile: FROM $image pinned by digest" "pinned" "pinned"
  else
    check "Dockerfile: FROM $image pinned by digest" "unpinned" "pinned"
  fi
done < <(grep -E '^FROM ' "$dockerfile")

if ((failures)); then
  echo "$failures failed"
  exit 1
fi
echo "all passed"
