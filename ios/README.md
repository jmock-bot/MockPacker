# MockPacker for iOS

Native SwiftUI app. Architecture, package owners and open decisions are in
[ADR 0002](../docs/adr/0002-swiftui-app.md).

Right now it has sign-in screens, tabs and link handling with a sample account.
Trip screens and real accounts arrive with the feature and data packages.

## Run it

Needs a Mac with Xcode 26 or later.

1. Open `ios/MockPackerApp/MockPackerApp.xcodeproj`.
2. Choose an iPhone simulator and press Run. Any email and password work.

On your own iPhone, copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig`
and follow the notes in it. A free Apple ID works for this; the install lasts 7 days.
Don't sign with the real bundle ID, `com.mockpacker.app`, from a free account. Never commit signing files or team IDs: this repository is public.

## Check it

```bash
python3 ios/scripts/check_boundaries.py
swift test --package-path ios/MockPackerApp/Shell

cd ios/MockPackerApp
xcodebuild test -project MockPackerApp.xcodeproj -scheme MockPackerApp \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

The first two also run on Linux.

## Add your package's work

- Work in your own folder under `ios/Packages/` and open a pull request into
  `ios/integration`. The placeholder source file is yours to replace.
- To use a package you're allowed to use, add it to your `Package.swift`, for example
  `.package(path: "../MockPackerCore")`.
- Screens take their services as protocol values, so previews and tests can pass samples.
- Leave the Xcode project alone. If you need a change there, or a new place to plug
  in a screen (`FeatureScreen` in `App/MainTabs.swift`), ask in issue #20.
- Don't read or write session tokens outside `MockPackerData`, and never log them.

## Undo

Nothing here affects the website or the database. To back out, revert the merge
commit on `ios/integration`.
