# MockPacker for iOS

Native SwiftUI app. Architecture, package owners and open decisions are in
[ADR 0002](../docs/adr/0002-swiftui-app.md).

It runs on a sample account with made-up trips. Everything you change is gone when the
app closes or you sign out, and nothing reaches the website or its database.

**Works:** sign-in screens, trips, planning a trip, importing a chat, the packing list, the
dashboard, the group, invitations and chat.

**Not yet:** real accounts, offline use, Days, Bag, Shipments, deleting a trip, changing a
role, and removing a member.

## Run it

Needs a Mac with Xcode 26 or later.

1. Open `ios/MockPackerApp/MockPackerApp.xcodeproj`.
2. Wait for Xcode to finish downloading packages. The first time takes a few minutes.
3. Choose an iPhone simulator and press Run. Any email and password work.

To try an invitation, sign in, then run
`xcrun simctl openurl booted mockpacker-dev://join/0123456789abcdef0123456789abcdef`.

On your own iPhone, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`
and follow the notes in it. A free Apple ID works for this; the install lasts 7 days.
Don't sign with the real bundle ID, `com.mockpacker.app`, from a free account. Never commit signing files or team IDs: this repository is public.
`DEVELOPMENT_TEAM` stays empty in `Config/Base.xcconfig` so automatic signing can pick the local team.

Debug builds keep the display name `MockPacker Dev`, version `0.1.0 (1)`, and URL scheme `mockpacker-dev`.
Release / TestFlight builds use `MockPacker Preview`, `0.2.0 (1)`, and `mockpacker` (`Config/Release.xcconfig`).
The privacy manifest is `Config/PrivacyInfo.xcprivacy`.
`ITSAppUsesNonExemptEncryption` is set to `NO` for HTTPS and Apple cryptography; the owner must confirm that answer before TestFlight.

## Check it

```bash
python3 ios/scripts/check_boundaries.py
swift test --package-path ios/MockPackerApp/Shell

cd ios/MockPackerApp
xcodebuild test -project MockPackerApp.xcodeproj -scheme MockPackerApp \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

The first two also run on Linux. iPhone simulator tests, CollaborationUI package tests,
and the accessibility audit run on GitHub Actions macOS runners.

## Add your package's work

- Work in your own folder under `ios/Packages/` and open a pull request into
  `ios/integration`. The placeholder source file is yours to replace.
- To use a package you're allowed to use, add it to your `Package.swift`, for example
  `.package(path: "../MockPackerCore")`.
- Screens take their services as protocol values, so previews and tests can pass samples.
- Leave the Xcode project alone. If you need a change there, or a new place to plug
  in a screen (`App/MainTabs.swift`), ask in issue #20.
- Don't read or write session tokens outside `MockPackerData`, and never log them.

## TestFlight (owner)

These steps stay with the Apple Developer account holder:

1. Enroll the paid Apple Developer team and set `DEVELOPMENT_TEAM` only in uncommitted `Local.xcconfig`. Release archives pin `com.mockpacker.app` and `preview` even if `Local.xcconfig` has a personal bundle ID.
2. Register the App ID `com.mockpacker.app`. The `mockpacker` URL scheme lives in `Info.plist`; Apple does not reserve custom schemes.
3. Confirm the encryption answer (`ITSAppUsesNonExemptEncryption`).
4. In Xcode, archive a Release build and upload it to App Store Connect.
5. Internal testers must be App Store Connect users. External testers need [Beta App Review for the first build](https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/).
6. Fill in App Store Connect privacy answers from `PrivacyInfo.xcprivacy`. The current preview build does not collect account data; update the manifest before a staging or production backend ships.
7. Bump `CURRENT_PROJECT_VERSION` for each new TestFlight upload.

## Undo

Nothing here affects the website or the database. To back out, revert the merge
commit on `ios/integration`.
