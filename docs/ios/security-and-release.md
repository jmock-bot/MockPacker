# MP-IOS-002 security and release assessment (2026-12-24)

## Scope / evidence
Read-only Supabase Management API migration listing, catalog capability query, and security advisor on the connected **MockPacker production** project. No data rows, tokens, real user chat, photos, secrets, writes, Auth sign-ins, schema changes or deployments performed. Production and stage are separate concepts. The connector lists one MockPacker project and no separate MockPacker staging project; the closet development project is unrelated and must not be repurposed. Native app retains staging-only restriction. Location and user information not in this record.

### Verified production deployment, not behavioral certification
| Check | Observed |
|---|---|
| 005_security_hardening | migration history 20261224154611 |
| 006_membership_chat_realtime | 20261224155046 |
| 007 link_checks | 20261224160509 |
| Owner guard, invite expiry, private invite table, organizer invite RPC, import RPC, membership guard, chat sender trigger | present |
| Realtime publication | 12 expected trip-domain tables present |
| Link constraints | packing_items_product_url_web and shipments_tracking_url_web present |
| Trip photos | private, 15 MB, JPEG/PNG/WebP/GIF |
| Avatars | public, 5 MB, same MIME list |
| Packing revision | **absent** |

Do not re-run migrations on production merely because files have 005/006/007 names; management migrations have timestamped identifiers. Main web deployment runtime, CSP in actual browser, auth callback and full RLS/Realtime behavior were not independently tested. PR #12 reported 55/56 local checks with rapid event burst gap; PR #23 reports browser checks with stubbed external providers.

### Advisor results and release triage
- INFO: trip_invites RLS enabled without policies: intentional deny-all table per 006, verified effective SELECT/INSERT/UPDATE/DELETE grants absent for both anon and authenticated. Do not add a permissive policy to silence lint.
- WARN: 10 anonymous-executable and 13 authenticated-executable SECURITY DEFINER functions. Catalog grants verified: trip_invite_code, redeem_trip_invite and import_trip_chat have no anon EXECUTE and do have authenticated EXECUTE; seed_demo_trip has both anon/authenticated EXECUTE. Authenticated invite/import RPCs are deliberate with caller checks. Membership helper functions are used by RLS; audit anonymous execute vs helper policy dependencies before revoking. Trigger-only functions should not be public RPCs; seed_demo_trip must reject unauthenticated callers and unnecessary grants should be revoked in a reviewed stage migration. Never blindly revoke all authenticated execution or disable RLS. Check effective grants with `supabase/tests/ios_preflight.sql`. Review [anon lint](https://supabase.com/docs/guides/database/database-linter?lint=0028_anon_security_definer_function_executable) and [authenticated lint](https://supabase.com/docs/guides/database/database-linter?lint=0029_authenticated_security_definer_function_executable).
- WARN: leaked password protection disabled. Confirm plan/support and enable or document approved mitigation prior to external beta. No Auth settings changed.
- MP-01/02/03/07/08/09: migration artifacts and capability confirmed, stage adversarial testing still needed. MP-04/05: PR #23 and 007 deployed DB constraint verified; confirm browser CSP and compare app URL validator vs DB constraint (credentials/host syntax differ), validate native external link openers; protect old web tabs and rollout order.
- MP-06: external QR service still receives bearer invite URL. Web fix: generate locally; native Muse owns local QR/system sharing. Never expose credentials in URLs to third-party QR providers/analytics.
- MP-10: this PR makes optional weather proxy authenticate via existing gate, limits methods, coordinate bounds, civil dates/range, fixed upstream, and prevents public caching. Web direct Open-Meteo remains unaffected in source; audit deployed callers. Native Data must pass bearer, clamp forecast range and show out-of-horizon as unknown, not zero. Mock tests, not deployed. MP-11: durable per-user/global paid-provider quotas still necessary; per-instance memory not global. Design server-enforced shared quota (atomic limit and aggregate cap, service-only credentials, failure closed, retention), stage before enabling.
- MP-12: feed/comments name/author are client writable; stage audited writer binding analogous to chat; imported historical content must be distinct.
- MP-13: co-traveler full profile fields readable by current policy. Separate group-safe public/member projection from self-only profile; review web profile access before change, privacy by default.
- MP-14: Auth settings, email confirmations, password leak protection and redirect allowlists to verify; app code prevents production stage mix-up.
- MP-15: orphan storage cleanup and retention; account deletion/owned-trip transfer workflow, UGC report/block and privacy disclosure; require privacy/product decisions before deletion automation.

## Offline replay and atomic trip creation: do not bind live yet
Current packing_item writes lack request-ID ledger and version check. The offline module is mock-only. See `docs/ios/atomic-write-contract.md`. None of this proposal changes live schema. Test on a separate project first; coordinate implementation with Perplexity before merging.

## Verification runbook
1. CEO authorizes creation/use of **separate** staging Supabase, environment keys, Netlify staging endpoint, and synthetic users. Never use unrelated ACI Closet project. Confirm environment on app and backend, and no service role/secret client-side.
2. Use repo migrations in order 001–007 in a disposable local/stage environment, review README and Supabase changelog, validate storage policies and explicit table grants for new projects. `psql "$STAGING_DATABASE_URL" -f supabase/tests/ios_preflight.sql` (read-only). Inspect migration history, compare required artifacts, run Supabase Security Advisor on stage. Do not rely on migration name alone. Never paste database URL or secrets into tickets.
3. **Only stage/local:** `psql "$STAGING_DATABASE_URL" -v stage_confirmed=on -f supabase/tests/ios_rls_stage.sql` creates synthetic auth/role rows within a transaction and rolls back. Test viewer read/not write, outsider isolation, invite private access, organizer authorized invite/not direct join/owner takeover, traveler packing, sender stamping, forgery/import denial, invalid links, expired-code rotation, existing-member role preservation, new-user and repeat redemption, owner one-time import and cross-trip isolation. Script is not executed yet because no authorized stage/local DB; do not run against production even if transactional.
4. Add two distinct authenticated test devices and accounts. Invite expired renew/redeem, simultaneous redeem (only one identity), reopen same user, previously joined viewer cannot elevate, revoked membership and expired token distinct; real chat newest-first >200, outsider read and spoof denied. Validate rapid insert/update/delete and reconnect authoritative refresh; lost event detection, user/trip switch and offline outbox no duplicate writes. Realtime DELETE IDs-only. Test signed trip photos allowed to intended members, denied nonmembers/role change; upload allowed MIME/range; signed URL expiry; no shared caches; permission denied flows. Verify web CSP with actual auth redirects, weather/search/provider fallback and dangerous links. Test production changes only after separate CEO authorization and staged proof.
5. Deployment order if a new unapplied baseline: deploy compatible web app first (006 + 007); back up and verify existing row counts; review invalidated organizer invitations/old tabs and 007's normalization/clearing of old invalid links. Apply stage migrations only, confirm RLS policy/advisor state. For rollback prefer tested forward fix; do not reset/drop tables or restore over live data without a reviewed restore/recovery plan. On app issue, disable mobile/staging configuration and keep PWA operational.
6. External beta release gate: independent security review with no unresolved exploitable critical/high findings, auth flows and two-person scenario on physical iPhones, account deletion/report/block/support, exposure and privacy metadata reconciled, Apple signing/TestFlight, actual stage contract tests. No external alpha claiming offline if replay capability unavailable.

## Test evidence
Weather proxy tests run without external dependencies: `node --test tests/security/weather-proxy.test.mjs` using Node 24 type-stripping. This tests injected auth and mocked upstream, not live JWKS/Netlify deployment. Read-only capabilities and selected invite-table/RPC ACL catalog queries were executed via connector; SQL stage fixture tests and real-time, concurrent or storage behavior still unexecuted. No full app build asserted without repository/dependency access.
