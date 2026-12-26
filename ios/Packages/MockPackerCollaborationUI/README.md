# MockPackerCollaborationUI

Owner: Muse, issue #19 (MP-IOS-008) — group-to-trip collaboration flows
and product acceptance. Parent epic: #13.

## What's here (P0)

- **Trip creation** — the web app's five steps (Basics, Destination,
  Travelers, Activities, Review) with the same validation rules and
  wording as `src/pages/NewTripPage.tsx`.
- **Pasted-chat import** — paste, editable preview of the parser's
  guesses, create, and a result that distinguishes "trip created and
  chat imported" from "trip created, chat import failed". Imported
  lines keep the newest 2,000, matching `import_trip_chat`.
- **Invitations** — organizer-only link request (new seat or existing
  open seat), native share sheet, copy with link fallback, and a QR
  code generated on-device. The web app's third-party QR image service
  is deliberately not used: it would hand the invitation link to
  another company. Redeem handles expired, already-used, and
  unrecognized codes, plus a code opened while signed out (kept in
  memory only, cleared on discard/sign-out by the shell).
- **Members** — role labels and joined/invited state, organizer-only
  role changes and removal, owner protected. The server enforces all
  of this; the UI only hides what would fail.
- **Group chat** — latest-first paging with a cursor, foreground sync
  on return to the app, viewer read-only state, and imported history
  visibly distinguished from authenticated messages (badge +
  VoiceOver wording), with system milestones as centered pills.

P1 group features (themes/votes, photos, coordination board,
notifications entry) are intentionally not started; they follow P0
per the issue. The native Share Extension is deferred; pasted import
ships first.

## Boundaries

- Screens take services as protocols (`Services.swift`); nothing here
  imports Supabase or MockPackerData, and no view creates a service.
- Trip creation pickers save `Catalog.TRANSPORTS` and `Catalog.LODGING_TYPES`
  (`car`, `family/friends`), matching the packing rules. Group-tab sheets keep
  their models in `@State` and default the date pickers to today.
- The protocols and value types are provisional: they mirror
  `packages/core/src/types.ts` and migrations 001/004/006, and move to
  MockPackerContracts when #14 lands. `Package.swift` therefore has
  no dependencies yet — Contracts (#14) and UIStyle (#18) do not exist
  on `ios/integration` at the 53d9028 baseline, and this package must
  not create another owner's directory. After those merge, add the
  ADR-allowed dependencies (Contracts, Core, UIStyle), delete the
  provisional types, and adopt UIStyle tokens in place of the local
  accent constant in `Views.swift`.
- `HeuristicChatImportParser` mirrors `packages/core/src/chatImport.ts`
  rule for rule. When MockPackerCore (#15) ports that file, inject the
  Core parser through `ChatImportParsing` and delete the local copy.
- Invitation codes are never logged or printed (`InviteCode`
  description is redacted) and never leave the device except through
  the organizer's chosen share action.
- The app target (#20) owns tabs, navigation stacks, universal-link
  routing, and entitlements. Entry points for it:
  `CollaborationGroupView` (Group tab), `RedeemInviteView` (pending
  invite), `TripCreationView`, `ChatImportView`.

## Check it

```bash
swift test --package-path ios/Packages/MockPackerCollaborationUI
```

The models, parser, and mocks are Foundation-only, so tests run
without a simulator. The SwiftUI screens and previews need Xcode on a
Mac (or the simulator CI job from #20 once the shell merges); no
device behavior is claimed from Linux.
