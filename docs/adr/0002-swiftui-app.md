# ADR 0002: Native iOS app in SwiftUI

- Status: platform accepted by the project owner on December 24, 2026. Items under "Still open" are not decided.
- Replaces: [ADR 0001](0001-ios-app.md)
- Issues: #13 (plan), #20 (this work)

## Decision

1. **SwiftUI with Swift concurrency**, Swift 6, iOS 17 or later. The minimum is
   provisional until the owner's test devices are known.
2. **One small app and six packages in this repository.** Packages let several
   people work at once without editing the same files, and the compiler enforces
   what each may use.
3. **The app target puts everything together.** `AppComposition.swift` is the only
   place that chooses implementations. Feature packages receive services through
   protocols and never create them.
4. **The Xcode project is checked in** and is the one source of truth. Folders are
   synchronized, so adding a source file does not change the project. Only the
   integration owner edits it.
5. **The web app's TypeScript rules stay.** The Swift rules are tested against the
   same golden files in `packages/core/test/golden`.
6. **The Expo app in `apps/ios` stays as a reference prototype.** It gets no new features.

7. **The bundle ID is `com.mockpacker.app`.** The owner has the matching domain.
   It is permanent after the first App Store release.

## Packages

| Package (`ios/Packages/`) | Holds | May use | Owner |
|---|---|---|---|
| `MockPackerContracts` | Shared data types, service protocols | nothing | ChatGPT (#14) |
| `MockPackerCore` | Trip rules; no storage, network or UI | Contracts | Perplexity (#15) |
| `MockPackerData` | Supabase, functions, realtime, Keychain, offline | Contracts, Core, Supabase SDK | Perplexity (#21, #22) |
| `MockPackerUIStyle` | Colors, type, reusable controls | nothing | Gemini (#18) |
| `MockPackerTripUI` | Home, trips, packing, days | Contracts, Core, UIStyle | Gemini (#18) |
| `MockPackerCollaborationUI` | Trip creation, invitations, group, chat | Contracts, Core, UIStyle | Muse (#19) |

The app target, `ios/MockPackerApp`, belongs to Claude (#20). Its own `Shell`
package holds configuration, session, link and navigation logic so that they can
be tested without a simulator.

UI packages never use Data or Supabase. `ios/scripts/check_boundaries.py` checks
this table in CI.

## Navigation

Five tabs: Home, Trips, Packing, Days, Group. Each has its own navigation stack,
and the feature package owns the screens inside it. The app owns the selected tab,
the signed-in state and links. Signing in with a different account starts all
screens fresh.

## Environments

| `MP_ENVIRONMENT` | Backend |
|---|---|
| `preview` (default) | None. Sample account, with a banner that says so |
| `local` | A throwaway Supabase on the developer's own computer (`supabase/config.toml`). Debug builds only |
| `staging` | A staging Supabase project, once one exists |

There is no production option. The app refuses the website's Supabase project even
if someone enters it as staging. Adding production is a reviewed code change that
needs the owner's approval. Settings come from `Config/Base.xcconfig` and an
uncommitted `Local.xcconfig`. A build that is set up wrong says so instead of
falling back to the sample account.

## Sign-in

- Supabase user IDs stay the account identity, so web and iOS show the same trips.
- The app uses the `AuthClient` protocol from Contracts for email and password,
  email links, password reset, Apple and Google. `MockPackerData` provides the
  live version.
- The live version must use PKCE and keep the session in the Keychain. Both are
  requirements on #22; nothing here checks them yet.
- The app acts only on `/join/<code>` links from the MockPacker websites and on
  `join`, `auth/callback` and `auth/reset` in its own URL scheme.
- An email link never switches the account of someone who is already signed in.
- An invitation opened while signed out is kept in memory until sign-in, and
  cleared on sign-out. Invitation codes are hidden when printed or logged.

## Merge order

Contracts, Core, Data and the app shell come first, then UIStyle and the feature
screens. Everything merges into `ios/integration` by reviewed pull
request, and from there to `main`.

## Still open

| Item | Now | Needed for |
|---|---|---|
| Apple Developer Program | not enrolled, as far as this repository shows | TestFlight, Sign in with Apple, website links that open the app |
| Staging Supabase project | none | Any real sign-in or trip data |
| Test iPhones and their iOS versions | unknown | Confirming iOS 17 as the minimum |
| Offline storage: SwiftData or SQLite | not chosen | #21. SwiftData can't be tested on Linux |
