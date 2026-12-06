# State: messaging

Overwritten to stay current (loopers and agents). Last updated: 2026-12-02 by the looper (#2).

- **Version / line:** v0.1.1 (line 0.1); tacplus floor 2.6, pinned to 2.6.1 and its build image by digest in `tacplus.lock` (#12)
- **Works:** `SendMessage` fan-out onto `messaging.MessageBus.stream`, each delivery carrying the inbound `trace_id` (#11); `just gates` passes on tacplus 2.6.1 (#12; the aws-lc-rs chassis on the ed25519-dalek 3 / der 0.8 / sha2 0.11 RustCrypto line; 20 tests); `cargo audit` reports no vulnerabilities (#10, #9, #5)
- **Released / deployed:** source tags v0.1.0 and v0.1.1 on main, with no image. A tag `vX.Y.Z` publishes `ghcr.io/tacplus-dev/messaging:X.Y.Z` and its line tag `X.Y` (arm64; amd64 behind `PLATFORMS`), with its GitHub release, through `.github/workflows/release.yml` (#2; README, Releasing). Neither old tag rebuilds as it was gated: v0.1.0 has no `tacplus.lock`, and v0.1.1's depends now need tacplus 2.7. The first image is the first tag after #2 lands
- **Known gaps:** records still reach Stratum through the event bus, which the new Stratum no longer ingests (#7)
- **Blocked on:** #7 waits on tacplus-dev/tacplus#207
