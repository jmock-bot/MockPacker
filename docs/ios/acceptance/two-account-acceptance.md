# Two-account acceptance script (MP-IOS-008)

Proves the #19 P0 promise on real devices: a native user can
create/import, invite, join, and coordinate in two accounts, with
role-gated controls and server errors presented honestly.

## Setup

- Two test accounts on the staging backend (never production):
  **Organizer** and **Traveler**, plus a third **Viewer** account if
  available. Fictional names only.
- Two iPhones if possible (one per account); one device with sign-out
  between roles is acceptable but note it — pending-invite behavior
  differs.
- Record: date, tester, devices, iOS versions, build number,
  environment (`preview` proves screens only; `staging` proves the
  flows). Mark each step Pass / Fail / Blocked with a note; file
  defects against #19 and link them here.

## A. Create a trip (Organizer)

1. Group tab → Plan a trip. Step 1 of 5 shows Basics with a progress
   indicator VoiceOver reads as "Step 1 of 5: Basics".
2. Continue with no name → "Give the trip a name." and no advance.
3. Name it, leave dates unset → "Choose the departure and return
   dates." Set return before departure → "The return date must be
   after departure." Set departure in the past → "The departure date
   is in the past."
4. Valid basics → Destination. Continue with no city → "Enter the
   destination city." Fill city/region/country.
5. Travelers: add Traveler (name + test email, role Traveler) and a
   blank row. Activities: toggle two on, one back off. Review shows
   name, destination, dates, traveler and activity counts.
6. Create trip → success state names the trip. The blank traveler row
   did not become a seat (check in step C).

## B. Create from a pasted chat (Organizer, second trip)

1. Group tab → Create from a group chat → "Use the example chat" (or
   paste a fictional chat; never a real one) → Preview trip.
2. Preview guesses are editable: name, city, dates, spotted
   travelers, spotted activities. Correct one guess on purpose.
3. Create → result says the trip was created and how many chat lines
   were imported. Open its chat: imported lines carry the "Imported"
   badge, the system line ("Trip created by importing a group chat")
   is a centered pill, and VoiceOver distinguishes imported from
   authenticated messages.
4. Failure honesty: with the backend unreachable (airplane mode after
   preview), Create fails with an error and no trip is claimed. If
   seeding alone can be forced to fail in staging, the result must
   say the trip was created but history was not imported.

## C. Invite and join

1. Organizer: Group → Invite a traveler (Traveler's seat from A, or a
   new seat). Link screen shows the join URL, Share, Copy, an
   on-device QR code, and the expiry date (~14 days). Confirm no
   network call to a QR image service (airplane-mode QR still renders
   after the link exists).
2. Traveler (signed out): open the link → app keeps the invitation
   pending and asks for sign-in; sign in → join completes and the
   trip is visible. Sign out and back in: no stale invitation.
3. Reuse the same link in a third account → "That invitation was
   already used by someone else." A made-up code → "That code did
   not work." An expired fixture code (staging) → "That invitation
   has expired — ask the organizer for a new one."
4. Traveler (not an organizer) sees no Invite affordance anywhere.
   Forcing the request in staging returns the organizer-only error,
   presented in plain language.

## D. Roles

1. Members list shows role + joined/invited state; counts read
   "N of M joined".
2. Organizer changes Traveler → Viewer. Traveler reopens chat:
   history readable, composer replaced by "Viewers can read the chat
   but can't post."
3. Organizer changes Viewer → Organizer. Traveler now sees Invite and
   member controls, but cannot change or remove the Owner.
4. Organizer removes a non-owner seat; their assigned items become
   shared (web parity) and they lose trip access on next refresh.

## E. Chat coordination

1. Both accounts open chat. Organizer sends; Traveler backgrounds the
   app, Organizer sends again, Traveler foregrounds → the new message
   appears without manual refresh (foreground sync), no duplicates.
2. With >50 messages of fixture history: initial load shows the
   newest page at the bottom; "Load earlier messages" pages backwards
   with no gaps or repeats, and stops at the beginning.
3. Imported history (trip B) and new authenticated messages coexist;
   only authenticated messages from the signed-in account render as
   "mine".
4. Airplane mode send → plain-language error, draft kept, nothing
   shown as sent. Reconnect and resend succeeds once.

## F. Accessibility and states

- Largest Dynamic Type: creation steps, invite link, and chat remain
  usable; nothing truncates the join URL or the error text.
- VoiceOver: step progress, member role/state, imported vs
  authenticated messages, QR code label, send button.
- Empty states: no members beyond owner, empty chat, import with no
  spotted travelers. Loading states do not flash errors.
- Dark mode: bubbles, badges, and error text stay legible.

## Exit criteria

All A–E steps pass on staging with two accounts, F passes on one
device, and no step required a production account, a real chat, or a
shared invitation link in the record. Anything Blocked names the
blocking issue (#14 contracts, #18 UIStyle, #20 shell wiring, #22
data) instead of being silently skipped.
