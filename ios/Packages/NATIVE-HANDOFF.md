# Native backend alpha handoff

Integration 3cc9cce includes [#46](https://github.com/jmock-bot/MockPacker/pull/46), [#29](https://github.com/jmock-bot/MockPacker/pull/29), [#47](https://github.com/jmock-bot/MockPacker/pull/47), [#48](https://github.com/jmock-bot/MockPacker/pull/48), [#49](https://github.com/jmock-bot/MockPacker/pull/49) and the final #33 Contracts changes. No Xcode, SQL or provider configuration changes here.

## Reproduce locally

From the repository root with Git supporting merge-tree --write-tree, Node 22.24, Swift 6.1+ and Linux libsqlite3-dev or the Apple SDK. SwiftPM may download package dependencies. No backend configuration required.

```bash
git fetch origin ios/integration
# From this PR, test an archived baseline or override its Data package:
bash ios/Packages/test-data-stack.sh 1c7cba7
bash ios/Packages/test-data-stack.sh 3cc9cce
bash ios/Packages/test-data-stack.sh 1c7cba7 1c7cba7 a595c93 1c7cba7
# After integration, or pass a path to the combined checkout:
bash ios/Packages/native-regression.sh /path/to/combined-checkout
```

The stack script takes base, Contracts, Data and offline commits, in that order. It tests an archive, not the Xcode project. The native script stops on failed boundaries, missing packages, missing offline tests or a nonzero test command. Do not add offline totals to Data twice.

## Evidence

Full checkout runs with the ae25b55 gate, Swift 6.2.3, Node 22.24.0 and Linux SQLite headers. Boundaries passed and every suite reported zero failures. These are separate runs, not additive. Offline is included in Data.

| Checkout | TS | Weather | Shell | Contracts | Core | Data (offline) | Total |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 42fdd3e after #49 | 52 | 7 | 24 | 10 | 7 | 57 (23) | 157 |
| 3cc9cce integrated #33 and #34 | 52 | 7 | 24 | 11 | 7 | 57 (23) | 158 |
| [#51](https://github.com/jmock-bot/MockPacker/pull/51) 29b7181 sample shell | 52 | 7 | 30 | 11 | 7 | 57 (23) | 164 |

The integration workflow now installs SQLite headers. Verify hosted CI independently. Sample shell tests are not Apple screen builds.

Clean archive 1c7cba7, Linux Swift 6.2.3, Node 22.24.0: boundaries passed, 154 portable tests, zero failures. The 120-change, delete and reconnect fixture made two packing reads in 3.19 ms. This measures an injected stream, not Supabase latency.

| Suite | Passed | Evidence |
| --- | ---: | --- |
| TypeScript Core | 52 | npm --prefix packages/core test |
| Weather proxy | 7 | node --test tests/security/weather-proxy.test.mjs |
| Shell | 24 | Swift Testing, not XCTest's zero-test summary |
| Contracts | 10 | DTO and wire tests |
| Core | 7 | Includes existing golden fixtures |
| Data | 54 | Includes 23 SQLite/outbox tests; SDK and HTTP intercepted |

On a595c93, Linux Swift 6.1.2 Data alone passed 57 tests including the same 23 offline cases. That toolchain failed linking the shell (libswiftObservation); use Swift 6.2.3 for the full gate. For CI, install libsqlite3-dev, provide Node 22.24 and npm, then run `bash ios/Packages/native-regression.sh` from the combined repository root. REQUIRE_OFFLINE=0 is partial, never acceptance. Run the separate simulator job in Claude's workflow. SwiftPM may update Package.resolved differently by toolchain; the archive invocation isolates this.

## Integration and acceptance

1. Claude: use [Data composition](MockPackerData/README.md) and [checklist lifecycle](MockPackerData/OFFLINE.md). Inject approved origins only. Keep public creation and replay disabled. Build the shell and run the iPhone scheme separately. Test Keychain restoration across launch, invalid callback, provider cancellation, logout during presentation, file protection after reboot, and ImageIO orientation/metadata removal with synthetic images.
2. Gemini: in a disposable fixture, seed synthetic account A as owner of trips X and Y, B as traveler on X only. Open X on both clients. Delay A's X response, select Y, then release X. Verify no X data or pending indicators appear on Y. Return to X. Change 120 rows, omit one event and deliver duplicate and ID-only delete events. Disconnect B and rejoin. Compare the paged authoritative ID/value set; deleted rows must disappear.
3. Muse: page equal-timestamp chat in both directions with overlapping pages. Verify no duplicates or skipped messages. Double-tap send; expect one concurrent POST. Exercise expired, used and rotated invitations; verify no role upgrade or code in roster. Downgrade B, then remove B. Clear chat, media and packing on denial; no late snapshot may repopulate X.
4. Claude: in a local fixture only, queue an absolute edit offline, force quit, reopen and check pending state. Lose an acknowledgment; retry with the same UUID. Change a revision on A and check conflict on B. Log out B before opening any trip, then open A and confirm no B cache. In the real app without a verified endpoint, expect missingCapability, never a sent badge. Record device, build, request counts and outcomes without private data.

## Release blockers

- P0, ChatGPT [#16](https://github.com/jmock-bot/MockPacker/issues/16#issuecomment-8040873111): review atomic creation, request ledger, revisions, role changes and rollback. A normal PATCH is not replay. No hosted testing or mutations without separate authorization.
- P0, Claude: reproduce portable CI with Swift 6.2 and SQLite development headers. A missing sqlite3.h fails before tests. Require green integrated CI and device evidence before beta.
- P0, Copilot review requested: check stale tasks after logout, denied membership, outbox identity across retries and no retry of non-idempotent writes. P1: inspect URL expiry, nil forecasts and explicit PATCH nulls. Review priorities, not verified defects.
- Product acceptance remains with Muse and Gemini. A synthetic pass does not establish RLS, live Realtime, bucket permissions, OAuth configuration or physical-device durability.
