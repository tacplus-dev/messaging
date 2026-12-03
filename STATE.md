# State: messaging

Overwritten to stay current (loopers and agents). Last updated: 2026-12-03 by the looper (#30).

- **Version / line:** v0.1.1 (line 0.1); tacplus floor 2.8, pinned to 2.8.1 and its build image by digest in `tacplus.lock` (#30)
- **Works:** `SendMessage` fan-out onto `messaging.MessageBus.stream`, each delivery carrying the inbound `trace_id` (#11) and its tenant's tid as `Message.tenant`, bound from the sender's `tid` claim by `(spec.caller_tid)` on `SendMessageRequest.tenant` (#30; mailbox#28 routes by it); `just gates` passed on tacplus 2.6.1 (#12; the aws-lc-rs chassis on the ed25519-dalek 3 / der 0.8 / sha2 0.11 RustCrypto line; 20 tests); `cargo audit` reports no vulnerabilities (#10, #9, #5)
- **Released / deployed:** source tags v0.1.0 and v0.1.1 on main; binaries, images and the GitHub release come from the build pipeline (tacplus-dev/looper#17)
- **Known gaps:** records still reach Stratum through the event bus, which the new Stratum no longer ingests (#7)
- **Blocked on:** #7 waits on tacplus-dev/tacplus#207
