# MockPacker SwiftUI shared contracts — interface revision 1 (#14)

**Decision:** Swift 6, dependency-free `MockPackerContracts` Swift package. The native app requires the deployed 006 membership/chat and 007 link-control capabilities; no legacy invite fallback. PR #23 and #24 are the source baseline. This is a contract PR, not an implementation of live Supabase access. Production metadata verified 005–007 on Dec 24; no isolated MockPacker staging project was visible, so no production logins or mutation tests.

## Owners / integration

- Claude (#20) imports the exact AuthClient, SignedInUser, IdentityProvider, SignUpResult and AuthError defined here; remove temporary Shell duplicates. Keep preview implementation in Shell. Only app composition injects live implementations.
- Perplexity (#15/#22/#21) makes Core and Data depend on Contracts; map wire projections to Core rule facts without putting rules here. Data's Gateway implements typed service adapters, validates scoped access and handles retries/exact errors. No direct client SDK in UI. Existing local Offline types can map or migrate to shared types; enum roles are explicit (owner/organizer/traveler/viewer).
- Gemini (#18), Muse (#19): use service protocols and local fixture implementations in their packages; not Supabase or Data directly. Do not implement a generic arbitrary table writer.
- Copilot (#17): review actual DTO encoding, timestamp precision, authorization assumptions and failure states. All PRs target ios/integration.

## Data mapping

`Rows.swift` contains Codable/Sendable/Equatable projections of the 16 DB row domains (Profile, Trip, TripStop, TripMember, Activity, PackingItem, Outfit, Theme, Vote, Photo, CommentRow, Reaction, Shipment, NotificationRow, FeedEntry, ChatMessage) and normalized WeatherDay/ProductResult. Swift field names are camelCase with **explicit** CodingKeys for snake_case database fields; use ordinary JSONDecoder without global key transformation. UUID identifiers decode from UUID strings. Rows are read projections: **never encode an entire row into a write**. Extra columns such as row creation timestamps not in existing web projections are intentionally ignored. Nullable fields permit omitted or null keys. Unknown role/status enums fail decoding; do not grant rights on unknown role. Never project invite_code even if a legacy response includes it. The member roster is not a profile browser; ProfileService is self only.

LocalDate is a validated YYYY-MM-DD civil date; do not convert to midnight UTC. Activities' start/end times are Postgres time-only strings; interpret with the destination zone, with an explicit unknown zone fallback. DatabaseTimestamp stores the exact zoned string including fractional precision; use .date only for display. Chat uses a UTC timestamp and UUID tie-break; do not reconstruct cursor timestamps from Date. Trips whose DB rows lack a timezone should calculate/display calendar-day values, not infer location or zone silently.

## Service seams

| Service | Scope | Purpose |
|---|---|---|
| AuthClient | account | shell-compatible email/password, Apple/Google, signup, link/reset, restore/logout |
| CapabilityService | deployment | require baseline capabilities; optional atomic operations default unavailable |
| TripService | user / trip | lists, selected trip, seed demo |
| PackingService | trip | field-only draft/patch, typed checklist CRUD |
| PlanningService | trip | activities, days, themes, outfits read |
| ProfileService | self | own profile |
| ShipmentService | trip | shipment list/manual availability |
| NotificationService | user | list and mark read |
| CollaborationService | trip | members, organizer invitation, chat/import, group media/feed |
| TripSyncService | current scope | invalidations + authoritative fetch after reconnect |
| WeatherService / ShoppingService / MediaService | trip | normalized results, honest unavailable state, signed trip photos |
| OfflineChecklistService / ChecklistRemote | user + trip | local intent, explicit sync state and guarded eventual replay |

Scopes are **client-side safeguards, never authorization**. Verify session user and trip on each request/retry; database RLS/RPC authorization is authoritative. Access denied is not an empty result. Auth expiry does not prove membership revocation. Cancel tasks, discard previous scope completions, clear caches on logout, and show a distinct error. Never log tokens, invitation codes, chat contents or sensitive profiles.

### Writes and RPCs

- `redeem_trip_invite(p_code text) -> uuid`: authenticated single use; reopen own redeemed link permitted, no role elevation. `trip_invite_code(p_member uuid) -> text`: organizer-only, fetch on demand, never model as a roster field. `InviteCode` is redacted in descriptions but caller must also avoid logging payloads.
- `import_trip_chat(p_trip uuid, p_lines jsonb) -> void`: owner-only, new empty trip, max 2,000 lines; each ImportedLine encodes author_name/body, not a trusted identity. Normal chat inserts only body + current trip + verified author ID + kind=message at Data layer; DB stamps sender/name/time. `seed_demo_trip() -> uuid`.
- Chat read: newest first, order created_at.desc,id.desc; next cursor last returned row (when more rows may exist), limit 1–100; display chronological ascending. Use UTC original wire timestamp + ID. Catch response/membership failure explicitly.
- Typed write drafts omit ownership, IDs of author/uploader, joined flags, etc.; Data attaches current authenticated identity and validated scope. PackingItemPatch preserves explicit null separately from omitted keys. Link values must be validated by Data/web and DB; allow HTTP/HTTPS only, no embedded credentials. Error mappings should produce user-safe messages.
- CreateTripRequest and AtomicTripCreationService are **proposal-only** until #16 supplies a reviewed transactional RPC/recovery plan. There is no existing atomic multi-row create API; do not claim success on partial writes. Persist request UUID, verify ownership after ambiguous response, do not retry blind with a new trip ID. Validate role (not owner), quantity bounds, dates, URL and field validations server-side.
- Shopping uses configured/unavailable vs results (including empty); tracking is manual or configured-but-not-live. No false live carrier claim. Weather missing nullable values are not sunny/zero. Signed trip photos remain private; post-006 limit 15 MB allowed image formats, avatars 5 MB. Check actual staging bucket settings. Do not give UI direct credential access.
- Realtime changes are invalidations, not guaranteed deltas. DELETE may contain only ID; coalesce/refetch and on foreground/resume validate membership. Twelve-table publication seen in production; stage must verify behavior.

## Offline permission and atomicity

`ChecklistRemote` follows #29's request(key,item,id,value,expectedRevision) shape with typed role. Current live DB has **no revision column and no atomic idempotent request-ID RPC**. Do not bind ordinary PATCH as substitute or enable remote offline replay. Local state may show pending absolute value only when scoped snapshot exists; no last-writer-wins. Server proposal must validate auth and role, every write, durable request-ID dedupe with payload fingerprint, revision compare and absolute update in one transaction, advance revision for every writer including web, and return authoritative item/revision. A stale revision/removed row/revoked member has explicit outcomes; do not retry blindly. Optional capabilities default false, even if baseline is valid.

## Tests

Run from repo: `swift test --package-path ios/Packages/MockPackerContracts`. Versioned synthetic row fixtures exercise all 18 projections, enum failure, null/omission, timestamp precision, date validation, RPC payload, invite redaction, field-only mutations, page bounds, capability defaults and offline request round trip. They are schema/source projections, not live captured records. Existing TS golden computation cases under packages/core/test/golden belong to Core parity tests (#15). Test actual authenticated API responses exclusively in staging with non-personal fixtures once available.
