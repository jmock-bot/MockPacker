# Offline checklist handoff (#21)

Proposal for ADR 0002: SQLite via the OS library. Only the Data package links it; Linux needs libsqlite3-dev. Use swift test on Swift 6.1+. SQLite provides crash-safe transactions and allows real database tests without Apple runtimes. No changes to migrations or backend deployment.

## Shell lifecycle

After a failed purge this store rejects opens until logout(userID:) succeeds. The shell must retain the departing account ID across a process restart until cleanup succeeds. A timed-out edit followed by Undo remains pending on an unchanged revision, even if the checkbox looks correct. Never resend the superseded value. A later incompatible revision becomes a visible conflict requiring user action. Without a ledger lookup an unchanged revision cannot prove final disposition.

- Create one ChecklistStore in an application-support directory scoped to the configured project. Use open(trip:session:) for the locally saved SDK identity. Do not infer membership from that identity. If state is nil, require an authorized online snapshot before edits. Do not share one cache directory across backend projects.
- Use the shared OfflineChecklistService. Display snapshot.refreshedAt, displayedPacked, pending, failed and nextRetry separately. A committed local intent is not an acknowledged remote edit. Show the authoritative checkbox and the failure when conflicted; require a fresh explicit decision. Deleted rows may still have failures keyed by ID.
- Public synchronize(key:) returns missingCapability until the reviewed RPC exists. The internal remote overload is only for fixtures. Once available, run bounded batches (100 eligible items) on foreground/reconnect or at nextRetry. Never spin after errors. Use logout(userID:) even before open on cold launch, with the departing SDK user ID, and retry any failed SQLite purge.
- Lock before switching accounts. Lock removes access but keeps the account ID for cleanup. On sign-out call logout before opening another account, even if already locked. Retry failed purges while locked. On verified membership loss call revoke even if no sync is running. Clear view models and cancel old tasks. An offline device cannot learn of revocation until it reconnects.
- The database contains only user/trip keys, role, freshness, item identity/name/category/quantity/packed/revision, and outbox metadata. No credentials, profiles, photos, chat, invitations or destructive operations. Complete file protection and backup exclusion are iOS-specific; verify on hardware. Never replace unreadable data with an empty store.

## Server contract needed from #14 / #16

No current 001–007 API guarantees request-ID persistence or a monotonically increasing packing revision. Do not wire an ordinary PATCH as a substitute. The remote seam is intentionally mock-only until the contract is approved.

1. Fetch the full authoritative checklist, joined role and monotonically increasing per-item revision under the authenticated account. Enforce membership and item permissions at write time too. Report confirmed membership loss as OfflineError.revoked, not an empty list. An expired token or outage is not proof of revocation.
2. Atomically apply an absolute packed value with a request UUID, authenticated user, trip, item and expected revision. Deduplicate by identity and request ID, reject reuse with a different payload, and return the accepted item and newer revision. Advance revisions on all writers including web. Never implement as a toggle.
3. On stale revision preserve server state, on changed role stop automatic replay, on missing item report removal. A matching authoritative value reconciles an ambiguous response without sending again. Reject unauthorized operations. No automatic last-writer-wins.
4. Snapshot and pending intent commit together. A retry keeps its original ID, value and base revision. Before first send, edits coalesce. During a send a new desired value is retained separately. After acknowledgment, a changed intent gets a new UUID. Retry delays: 2, 4, 8, 16, 32 seconds; six failed sends stop automatic retries. A failure to read remote state is not counted as a send.
5. Test with two authorized staging accounts/devices and recheck after role removal. On iPhone test airplane mode, force quit, unlock after reboot, foreground reconnect and logout; Linux SIGKILL is not device acceptance.
