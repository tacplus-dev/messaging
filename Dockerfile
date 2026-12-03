# Runtime base per #2 (hub, 2026-10-27): distroless.
FROM gcr.io/distroless/cc-debian13
COPY target/release/messaging /usr/local/bin/messaging
# Never root: distroless's nonroot user (#25).
USER 65532:65532
ENTRYPOINT ["messaging"]
