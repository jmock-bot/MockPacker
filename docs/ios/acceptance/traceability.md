# Traceability and beta criteria (MP-IOS-008)

Each #19 requirement, where it lives, and how it is evidenced.
"Unit" = `MockPackerCollaborationUITests`; "Script" = the two-account
acceptance script; "Mac" = needs Xcode/simulator or device validation
that Linux cannot provide.

## P0

| Requirement | Screen / code | Evidence |
|---|---|---|
| Five-step trip creation | `TripCreationView` + `TripCreationModel`; web validation wording/order | Unit (validation, submit, blank travelers); Script A; Mac (rendering) |
| Editable pasted-chat import preview + creation results | `ChatImportView` + `ChatImportModel`; partial-result state | Unit (preview, seeded, seed-failure, 2,000-line cap); Script B |
| Invite link request/share/redeem, organizer-only | `InviteShareView`, `RedeemInviteView`, `InviteModel`; server enforces, UI hides | Unit (link, redeem once, expired, unknown); Script C |
| Member role states | `MembersView` + `GroupModel`; owner protected | Unit (viewer/organizer gating); Script D |
| Native group chat, latest-first pagination, foreground sync | `ChatView` + `ChatModel` cursor paging, scene-phase refresh | Unit (paging, merge, viewer); Script E; Mac (scroll behavior) |
| Historical imported vs authenticated distinguished | `ChatMessageOrigin`, "Imported" badge + VoiceOver label | Unit (origin mapping); Script B/E/F |
| Native sharing/clipboard, link fallback, no third-party QR | `ShareLink`, pasteboard copy, CoreImage QR on-device | Script C (airplane-mode QR); Mac |
| Expired / used / unauthorized invitations | `CollaborationError` wording matches migration 006 | Unit; Script C |
| Pending invite after authentication | `RedeemInviteModel` in-memory pending; shell owns link routing (#20) | Unit (pending flow); Script C |
| Protocol + mock adapters, no data/app edits | `Services.swift`, `MockServices.swift`; package has no Supabase/Data dependency | Boundary check (#20's script) once merged; package README |
| Two-account acceptance + traceability + beta criteria | This folder | Script A–F |

## P1 (deferred until P0 is evidenced)

Themes/palette/votes, photos/gallery/comments/reactions, coordination
board, notifications/settings entry: not started, per the issue.
Native Share Extension: deferred until product decision and #20
project setup; pasted import ships first.

## Dependencies that can block evidence

- **#14 ChatGPT contracts** — provisional protocols/types in this
  package move to MockPackerContracts; until then the live adapter
  cannot be wired against a frozen contract.
- **#18 Gemini UIStyle** — screens use plain system styling with a
  provisional accent constant; visual parity review waits for tokens.
- **#20 Claude shell** — Group tab entry, pending-invite presentation,
  and universal-link routing plug in there; this package exposes the
  entry views and does not edit the app target.
- **#22 Perplexity data** — live Supabase/Netlify adapters implement
  these protocols; realtime chat delivery is theirs, foreground sync
  is the P0 floor here.
- **Staging backend + test accounts** — script steps C–E need them;
  `preview` environment proves screens only.

## Beta feedback criteria

Ready for internal beta when: the two-account script passes end to
end on staging; no P0 step needs the website as a workaround; invite
links never appear in logs, screenshots, or third-party requests;
role gating holds when forced server-side, not just hidden in UI;
and every failure state a tester can reach says what happened and
what to do next in plain language. Feedback is triaged against #19:
data-loss, access-control, and invite-leak reports block beta;
wording and layout reports batch into the next P0 polish pass.
