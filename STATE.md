# State: messaging

Overwritten to stay current (loopers and agents). Last updated: 2026-12-01 by the looper (#25).

- **Version / line:** v0.1.1 (line 0.1); tacplus floor 2.7, pinned to 2.7.2 and its build image by digest in `tacplus.lock` (#25)
- **Works:** `SendMessage` fan-out onto `messaging.MessageBus.stream`, each delivery carrying the inbound `trace_id` (#11); `just gates` passes on tacplus 2.7.2 (#25; generated YAML through serde-saphyr; 20 tests); osv-scanner on `Cargo.lock` finds only what the 2.6.1 lock also had: chrono (unmaintained, via rmcp), curve25519-dalek (#26), quinn-udp (#19), rmcp (#15)
- **Released / deployed:** source tags v0.1.0 and v0.1.1 on main; binaries, images and the GitHub release come from the build pipeline (tacplus-dev/looper#17)
- **Known gaps:** records still reach Stratum through the event bus, which the new Stratum no longer ingests (#7)
- **Blocked on:** #7 waits on tacplus-dev/tacplus#207
