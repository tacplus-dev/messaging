# The release image (.github/workflows/release.yml, ci/release-image.sh): the
# binary built for each platform of the image, under the launcher, on distroless
# (#2, hub 2026-10-27). Every image is pinned by digest, and the launcher by
# release and sha256, so the image changes only in a commit that moves a pin
# (ci/release_test.sh checks both).

# The launcher every service runs under (github.com/tacplus-dev/launcher): PID 1
# that forwards signals, propagates the exit code, and kills a deadlocked child
# on gRPC health. Both binaries come from a pinned launcher release, each one's
# sha256 from that release's checksums.txt: the build fails on any other binary.
# To move it, change the version and both checksums together.
ARG LAUNCHER_VERSION=v0.1.0
ARG LAUNCHER_SHA256_amd64=903693ab56879b5a5b54779c3e20efa3ddd5f1269fb0c2274882befb7df69e0f
ARG LAUNCHER_SHA256_arm64=f07933da11e08812afa87d814ecbd187087f20c2af7f62d0c1d356754643ec16

FROM scratch AS launcher
ARG LAUNCHER_VERSION
ARG LAUNCHER_SHA256_amd64
ARG LAUNCHER_SHA256_arm64
ADD --chmod=0755 --checksum=sha256:${LAUNCHER_SHA256_amd64} \
    https://github.com/tacplus-dev/launcher/releases/download/${LAUNCHER_VERSION}/launcher-linux-amd64 /launcher-amd64
ADD --chmod=0755 --checksum=sha256:${LAUNCHER_SHA256_arm64} \
    https://github.com/tacplus-dev/launcher/releases/download/${LAUNCHER_VERSION}/launcher-linux-arm64 /launcher-arm64

# The binary, built for each platform of the image in the build image
# tacplus.lock pins (multi-arch, Debian 13 like the base below): the gates build
# for their runner's machine alone, so a binary of theirs cannot ship. The
# generated crates are the gates' (`tacplus build`). ci/release_test.sh checks
# this FROM is tacplus.lock's build_image: move them together (`tacplus pin`).
FROM ghcr.io/tacplus-dev/tacplus/build:2.6.1@sha256:91f42995e0e3d6f959a7f75177caf94b2aded90fc36c8492dbcd320ca0d187f5 AS build
WORKDIR /src
COPY Cargo.toml Cargo.lock ./
COPY src src
COPY proto proto
COPY target/generated-sources target/generated-sources
RUN cargo build --release --locked

# Public base (PROVENANCE.md): distroless's cc, with glibc, libgcc and libssl,
# as its multi-arch index's digest.
FROM gcr.io/distroless/cc-debian13:nonroot@sha256:29ee70762214fe8190cea04ef1c0a84a8365879e047ce8f911ae5a5ab2355fa2

COPY --from=build /src/target/release/messaging /usr/local/bin/messaging

ARG TARGETARCH
COPY --from=launcher /launcher-${TARGETARCH} /usr/local/bin/launcher
# The launcher's probe is plaintext, so it probes the chassis's plaintext
# grpc.health.v1 listener (health_probe_port, 8444), never TLS 8443.
ENV LAUNCH_CMD="messaging" HEALTH_PORT=8444
# messaging writes nothing to disk: it runs as distroless's nonroot, a fixed
# UID/GID the operator's securityContext (runAsUser/runAsGroup 65532) can name.
USER 65532:65532
ENTRYPOINT ["launcher"]

# Set by the release (ci/release-image.sh): the version without its v, and the commit.
ARG VERSION=dev
ARG REVISION=unknown
LABEL org.opencontainers.image.source="https://github.com/tacplus-dev/messaging" \
      org.opencontainers.image.version="$VERSION" \
      org.opencontainers.image.revision="$REVISION"
