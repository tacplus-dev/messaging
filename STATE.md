# State: messaging

Overwritten to stay current (loopers and agents). Last updated: 2026-12-02 by the looper (#18).

- **Version / line:** v0.1.1 (line 0.1); tacplus floor 2.8, pinned to 2.8.0 and its build image by digest in `tacplus.lock` (#18; `proto/dependencies.yaml`'s rust pins are tacplus v2.8.0's)
- **Works:** `SendMessage` fan-out onto `messaging.MessageBus.stream`, each delivery carrying the inbound `trace_id` (#11); `just gates` passes on tacplus 2.8.0 (#18; 20 tests); every generated crate declares `license = "Apache-2.0"` and `publish = false` (tacplus-dev/tacplus#368), so cargo-deny reports none unlicensed
- **Released / deployed:** source tags v0.1.0 and v0.1.1 on main; binaries, images and the GitHub release come from the build pipeline (tacplus-dev/looper#17)
- **Known gaps:** records still reach Stratum through the event bus, which the new Stratum no longer ingests (#7); cargo-deny's advisories, all on the generated chassis's dependencies and already on main before #18: rmcp RUSTSEC-2026-0457/0461/0462 (#15), curve25519-dalek RUSTSEC-2026-0620, chrono unmaintained (RUSTSEC-2026-0543), pin-project-lite 0.2.17 yanked
- **Blocked on:** #7 waits on tacplus-dev/tacplus#207
