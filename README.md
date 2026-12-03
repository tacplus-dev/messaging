# messaging

The platform's message primitive. One RPC (`SendMessage`), and almost all of it
is recipient fan-out.

A user calls `messaging.Messaging/SendMessage` (`RPC_PRINCIPAL_USER`);
messaging publishes N separately-keyed `Message` records onto
`messaging.MessageBus.stream`, one per recipient, s2s. EventBus takes no client
connections, so this service is the only way a user gets a message onto the bus.

- Proto: `proto/services/messaging.proto`
- Language: Rust (see `workers/big8-p1-messaging-questions.md` §2 for why —
  the `(spec.namespace)` write-side control is generated for Rust only today)
- Build: `just generate` runs `tacplus build` on the floor and `depends` that
  `tacplus.yaml` declares; generated code lands only in `target/`. `just gates`
  is the check to run before pushing (and what the looper runs): it fails if
  anything under `target/` is tracked, regenerates and fails if that changes
  anything git sees, then runs `cargo build --locked --all-targets` and
  `cargo test --locked`. It exits non-zero if any step fails

See `platform/services/vanilla/FAMILY.md` for the ecosystem conventions.

## Releasing

Releases are tags `vMAJOR.MINOR.PATCH` on main (#2). Fleets pin a release
line, `MAJOR.MINOR` (tacplus-dev/tacplus#180). On `0.x` a minor may break and a
patch never does. Until tacplus-dev's first external release, everything
follows main: no backports, and no patches to an older line
(tacplus-dev/roadmap decisions/release-cycle-2026-12-01.md).

To cut one, push an annotated tag on a green main commit:
`git tag -a v0.2.0 -m v0.2.0 <commit> && git push origin v0.2.0`. A feature is
a minor and a fix a patch. Never move or delete a pushed tag. The tag starts
`.github/workflows/release.yml`, which:

- runs the gates on the tag, as `ci/release-gates.sh` does: `just gates` in
  the build image the tag's `tacplus.lock` pins;
- builds the `Dockerfile` for each platform in `PLATFORMS`. That is arm64, as
  the fleets run; set it to `amd64 arm64` for both. The binary is built in that
  same build image, the launcher comes from its pinned release, and the base is
  distroless. The image is labelled with the version and the commit;
- pushes `ghcr.io/tacplus-dev/messaging:X.Y.Z` and moves the line tag `X.Y`
  only when `X.Y.Z` is the line's highest release (`ci/release-tags.sh`). A
  pre-release (`vX.Y.Z-rc.N`) gets only its own tag. The package is public, so
  pulls need no credential;
- creates the GitHub release. Its notes are the commits since the previous
  release (`ci/release-notes.sh`). It is marked Latest only when it is the
  highest release (`ci/release-latest.sh`).

`ci/release_test.sh` tests these scripts on fixture repositories, and the
`Dockerfile`'s pins. It runs in `just gates`.

To publish an existing tag again (one whose run failed, say), run the workflow
from main by hand: `gh workflow run release.yml -f tag=vX.Y.Z -f publish=true`.
It uses the tag's own sources and gates, with this `Dockerfile` when the tag's
own builds no binary. A tag that cannot be rebuilt as it was gated is refused,
and the next version is released instead. That covers `v0.1.0`, which has no
`tacplus.lock`, and `v0.1.1`, whose depends now need tacplus 2.7. Without
`publish` the run is a dry run of an existing tag, or of HEAD as a new
version: it prints the image tags and the notes, and publishes nothing.
