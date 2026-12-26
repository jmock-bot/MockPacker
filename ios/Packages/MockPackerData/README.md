# MockPackerData

Requires Swift 6.1+, iOS 17+, sibling MockPackerCore and real MockPackerContracts (#33 via #46). Run `swift test --package-path ios/Packages/MockPackerData` at the repository root. Linux needs libsqlite3-dev for #29. Tests use synthetic HTTP and SDK responses, not a hosted project. The harness in #47 exercises the entire stack.

## Composition for Claude and Gemini

Pass nil for Netlify. No hosted provider origin is approved in this revision; only the exact intercepted test project/site pair is accepted. Do not substitute an arbitrary HTTPS host. A missing provider returns manual tracking, unavailable shopping and unknown daily forecasts. After an ambiguous chat send, refetch the newest page and ask the user before a manual retry. In-flight deduplication is not a server receipt.

Inject only approved HTTPS origins, a publishable client key and the exact registered callback into Environment and NativeSession. The Apple initializer uses project-scoped Keychain storage and PKCE. Use one NativeAuth with a provider presenter; call NativeSession.apple with the original nonce, or present googleURL and pass the validated redirect to finish. Cancel presentation on logout. Do not sign in again from the shell when the presenter already exchanged the code.

```swift
import MockPackerContracts
import MockPackerData

func selectFirstTrip(auth: NativeAuth) async throws -> (Trip, [PackingItem])? {
    guard let user = try await auth.restoreSession() else { return nil }
    let gateway = await auth.data()
    let home = try await gateway.activate()
    let list = NativeRepositories(gateway: gateway, scope: home)
    let page = try PageRequest(limit: 100)
    guard let first = try await list.trips(userID: user.id, page: page).first else { return nil }
    let key = TripScope(userID: user.id, tripID: first.id)
    let selected = try await gateway.activate(trip: first.id)
    let repository = NativeRepositories(gateway: gateway, scope: selected)
    let trip = try await repository.trip(in: key)
    let items = try await repository.packingItems(in: key, page: page)
    return (trip, items)
}
```

In the app, use `LiveTripServices` instead of activating trips by hand. It gives each trip its own Gateway, so opening one trip doesn't stop work on another, and it creates trips through `create_trip` (migration 008).

This example shows one page, not an offline seed. Page to exhaustion for complete lists. Keep the selected handle with its screen. Activation invalidates old handles, listeners and caches. Clear rendered state and cancel tasks on switch, sign-out, membership loss or stream termination. Lock the checklist before switching. Call logout(userID:) for the departing user even if no trip was opened, retrying any failed purge. Never log SDK errors, callback codes, signed URLs, invite values or chat.

## Contract inventory

- NativeAuth conforms to AuthClient. Email/password, confirmation, reset, magic link and provider presentation share one session. Only GET retries once after 401. No automatic mutation retry.
- NativeRepositories conforms to TripService, PackingService, PlanningService, ProfileService, ShipmentService, NotificationService and CollaborationService. Account-scoped pagination uses stable ordering. Chat is newest first: pass the returned cursor unchanged, use appendHistory for overlapping older pages. Request a fresh invite via trip_invite_code; the server rotates expired invites. Keep invite codes out of the roster. Only the import RPC receives historical sender labels.
- Online PackingItemPatch distinguishes omitted, set and clear. Reconcile optimistic UI with authoritative reads. Never use this PATCH for offline replay. Shipment writes remain an internal transport operation because ShipmentService only defines reads. A linked bag failure after commit returns shipmentSavedBagPending with the shipment ID: reconcile instead of inserting again.
- TripSyncService batches table invalidations over 150 ms. Recreate the listener on foreground. Use one consumer per Gateway: either route invalidations to your own readers or consume packingUpdates. Rejoin and the 60-second safety refresh invalidate all resources. ID-only deletes never become trusted row payloads. Treat .refreshing as pending and replace the entire list on .snapshot. No live latency guarantee.
- WeatherService and ShoppingService preserve unavailable states, including nil fields, a 16-day provider window, no network call outside that window and no invented carrier statuses. LocalDate is a destination civil label; the provider horizon uses UTC day boundaries. Maximum client trip span is 366 days. Product searches have a 500 ms minimum interval. No client throttle replaces server quotas.
- MediaService checks membership before signed URL reuse. Keep only an in-memory, scope-bound cache of up to 64 links, refreshed after 840 s for a 900 s lifetime. Never use a shared image cache. Upload is Apple ImageIO only: flatten a still, strip metadata, limit both input and output to 15 MiB. No temporary files. Delete storage objects separately from any database row, with server authorization.
- CoreBridge translates typed dates, UUIDs, status enums, nullable weather, themes, outfits, shipments, packing, travelers and imported lines without modifying the original engines. Callers supply trip-day count, international status and generated-item assignments. Core results remain engine values, not separate wire DTOs.
- TripCreation implements AtomicTripCreationService through `LiveTripServices`; without a server it fails closed. Retain the original validated draft and request UUID across interruption. The local receipt stores a payload digest and optional result, not the draft. The mock ledger exercises lost replies; it is not a server. ChecklistStore (#29) uses OfflineChecklistService and the shared DTOs. No CapabilityService probe exists. A server without migration 008 answers missingCapability. Require verified #16 transactions, stable client references, current permissions, retained request ledger and item revisions before enabling either workflow.

## Remaining evidence

Run the two-account steps in the #47 handoff on authorized devices. Keychain, Apple/Google redirects, ImageIO orientation/metadata, scoped storage, Realtime reconnect and actual server policies are not established by portable tests. Do not use production for acceptance.
