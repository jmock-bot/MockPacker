# MockPacker Expo prototype

> **Reference only.** The iOS app is the native SwiftUI app in [`ios/`](../../ios/README.md).
> See [ADR 0002](../../docs/adr/0002-swiftui-app.md).

Expo SDK 58 app with a sample trip: readiness, packing checklist and daily plans.
It has no sign-in and connects to no server. Do not point it at the production
Supabase project. The reasons and open decisions are in
[ADR 0001](../../docs/adr/0001-ios-app.md).

## Run it

Needs Node 22.13+. This folder has its own dependencies:

```bash
cd apps/ios
npm ci
npm run ios                 # iPhone simulator; needs a Mac with Xcode 26.4+
npm run ios -- --device     # your iPhone, connected to the Mac
```

For a real iPhone, first change `BUNDLE_ID` in `app.config.ts` to one you own.
Xcode can sign with a free Apple ID for your own phone (the install expires after
7 days). TestFlight and the App Store need Apple Developer Program membership.

The generated `ios/` folder is not committed. Change `app.config.ts` instead.

## Check it

```bash
npm run typecheck
npm run doctor
npm run bundle
```

`.github/workflows/ios-simulator.yml` compiles the app, starts it on a simulator
and saves screenshots. It runs only when started by hand.

## Layout

- `src/app/` screens; the folders are the routes
- `src/components/ui.tsx`, `src/theme.ts` shared controls and the web app's colors
- `src/data/` the sample trip and its in-memory store
- Trip rules belong in [`packages/core`](../../packages/core), not here
