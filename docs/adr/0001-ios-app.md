# ADR 0001: iOS app in SwiftUI

- Status: platform chosen by the project owner on December 24, 2026. Items under "Still open" are not decided.
- Backlog: MP-IOS-001, 003, 004

## Decision

1. **SwiftUI**, not Expo/React Native and not a web wrapper. The app uses Apple's
   own controls and tools, with no JavaScript runtime. An Expo version was merged
   the same day by mistake and is replaced by this one.
2. **The trip rules exist twice.** The web app uses the TypeScript in
   `packages/core`; the iOS app uses the Swift in `apps/ios/MockPackerCore`. Both
   are tested against the same expected results in `packages/core/test/golden`, so
   CI fails if they disagree on a covered case.
3. **Calendar dates have their own type** (`CalendarDay`), so a trip day cannot
   shift with the phone's time zone.
4. **The app has no backend connection yet.** It shows a built-in sample trip.
   The only Supabase project is production, so a client is added together with a
   staging project, never before it.
5. **The Xcode project is committed.** It reads files from folders, so adding a
   Swift file does not change the project file. There are no third-party packages.

## Consequences

- Changing a rule means changing it in both languages. Update the golden files
  first, then make both test suites pass.
- Pasted-chat import is not in Swift yet. It comes with trip creation.
- A later Android app could not reuse the iOS screens.

## Still open

| Item | Placeholder | Notes |
|---|---|---|
| Bundle ID | `com.example.mockpacker.dev` | `MOCKPACKER_BUNDLE_ID` in the project settings. Cannot be changed after the first App Store release |
| Minimum iOS | 17.0 | The lowest version with the SwiftUI features used here |
| Apple Developer enrollment | none | Needed for TestFlight and the App Store |
| Staging Supabase project | none | Needed before sign-in or real trips |
| App icon | web icon enlarged from 512px | App Store builds need a real 1024px version |
