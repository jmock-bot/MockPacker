# MockPackerData

Swift 6.1, iOS 17+. Use swift test from this directory. Tests inject sessions and HTTP responses; no project, tokens, or network services are needed after package resolution.

## Integration for #14 and #20

1. Inject Environment with separate approved HTTPS origins (no path) and an sb_publishable_ client key. No production default. NativeSession uses Supabase Swift with Keychain on Apple platforms, auto-refresh and PKCE. Supply the exact registered callback, present googleURL via the shell, pass only that callback to finish. Use an Apple ID token and original nonce for apple, or emailLink for existing users. Observe sign-out in the shell; invalidate the Gateway and lock the offline store before logout or account changes.
2. Make one Gateway(session:) per session. Use activate() for home, activate(trip:) on selection. Keep the returned scope with that screen. Discard screen state on change. verifyMembership before showing cached data online. Scope validation brackets each HTTP request, not an authorization substitute. Roles and cross-record relationships must be enforced by RLS.
3. Resource indexes the PostgREST tables; days derive from trip dates. Pass #14 Decodable row types to rows and chat; page ordinary rows by offset, chat newest-first with the last raw UTC created_at and UUID. Do not round timestamps. Notifications are account-wide. Read errors throw. Use small Encodable projections for insert/update, never database rows. Chat, imports, invitations and demo seeding have dedicated methods. Persist a fresh trip UUID before createTrip. After ambiguous failure use ownsTrip to recover, never create a second ID. Child seeding is not atomic; wait for #16 before automated retries.
4. Start changes on selection and recreate on foreground. Re-fetch the emitted resources and replace local rows (including deletes); recheck role on members. Subscription/rejoin refreshes all 12 tables in 006; bursts coalesce in 150 ms windows. On failure discard unauthorized data and reconnect explicitly. Realtime alone cannot guarantee prompt membership removal. Recheck permissions on foreground and before sending pending edits.
5. Netlify calls use /api/* with bearer only. Treat absent dates and nil weather fields as unknown. Expiry is 30 minutes per scope. Carrier credentials do not imply live tracking. Keep signed URLs ephemeral. Photo upload flattens the first frame to a JPEG still (4096 px maximum dimension) without copying source metadata. Only trip-photos, not avatars.

## Acceptance still required

- #14: bind public methods to shared protocols and write projections. No competing app DTO definitions here. Generic operations are a transport layer, not permission to enable every UI write.
- #16: confirm 006/007, RPC exposure, RLS, stage bucket policy (005 MIME list, 006 15 MiB), server idempotency and multi-row creation. A missing RPC returns missingCapability; no insecure fallback. Stage with two test users: denied reads/writes, revoked membership, simultaneous chat timestamps and reconnect after deletes.
- #20: verify Keychain, email/Google redirects, Apple sign-in, token expiry/logout, ImageIO orientation/metadata removal and private photo download on device. Never log sessions, raw provider errors, signed URLs or chat. No live acceptance is implied by portable tests.
