# MockPacker for iOS

SwiftUI app with a sample trip: readiness, packing checklist and daily plans. It
has no sign-in and connects to no server. Do not point it at the production
Supabase project. The reasons and open decisions are in
[ADR 0001](../../docs/adr/0001-ios-app.md).

## Run it

Needs a Mac with Xcode 26. Nothing else to install.

1. Open `apps/ios/MockPacker.xcodeproj`.
2. Pick an iPhone simulator at the top of the window and press Run (⌘R).

On your own iPhone:

1. In the project settings, open **Build Settings** and change
   `MOCKPACKER_BUNDLE_ID` to an ID you own.
2. Under **Signing & Capabilities**, choose your team. A free Apple ID works for
   your own phone, but the install stops opening after 7 days.
3. Connect the phone, select it at the top of the window and press Run.

TestFlight and the App Store need Apple Developer Program membership. Don't
commit your team ID; this repository is public.

## Test it

- `swift test` in `MockPackerCore` checks the rules. It also runs on Linux.
- ⌘U in Xcode runs the UI tests, including Apple's accessibility audit.

## Layout

- `MockPacker/` the app: `Screens/`, `Data/` (sample trip and in-memory store), shared controls and colors
- `MockPackerCore/` trip rules and models, with no UI
- `MockPackerUITests/` runs the app and saves screenshots
