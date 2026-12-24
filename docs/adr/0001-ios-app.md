# ADR 0001: iOS app with Expo and a shared rules package

- Status: replaced by [ADR 0002](0002-swiftui-app.md) on December 24, 2026.
- Correction: this record said the project owner had accepted Expo. They had not;
  they wanted SwiftUI. The Expo app stays as a reference prototype, and decision 2
  (shared rules in `packages/core`) still applies to the web app.
- Backlog: MP-IOS-001, 003, 004

## Decision

1. **Expo with React Native**, not SwiftUI and not a web wrapper. The app uses
   native controls and reuses the existing TypeScript rules and Supabase backend.
   The web app stays live.
2. **Shared rules live in `packages/core`.** It has no dependencies and no build
   step. The web app imports it through an npm workspace.
3. **`apps/ios` is not part of that workspace.** It has its own lockfile because
   Expo SDK 58 requires React 19 and the web app is on React 18, and so Netlify
   never installs Expo. The cost is a short `metro.config.js` and a second
   `npm ci`. Revisit this when the web app moves to React 19.
4. **The app has no backend connection yet.** It shows a built-in sample trip.
   The only Supabase project is production, so a client is added together with a
   staging project, never before it.

## Toolchain

Expo SDK 58, React Native 0.88, Node 22.13 or newer, Xcode 26.4 or newer
([Expo SDK 58 requirements](https://docs.expo.dev/versions/v58.0.0/)). CI builds
with Xcode 27.

## Still open

| Item | Placeholder in `apps/ios/app.config.ts` | Notes |
|---|---|---|
| Bundle ID | `com.example.mockpacker.dev` | Cannot be changed after the first App Store release |
| Link scheme | `mockpacker-dev` | Universal Links replace it for invites |
| Minimum iOS | 16.4 | The lowest SDK 58 supports |
| Apple Developer enrollment | none | Needed for TestFlight and the App Store |
| Staging Supabase project | none | Needed before sign-in or real trips |
| App icon | 512px web icon | App Store builds need 1024px |

## Consequences

- A rule changed in `packages/core` changes both apps. The golden tests show when
  that affects existing trips.
- Core code must not use browser or React Native APIs.
