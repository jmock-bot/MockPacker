# iOS product acceptance

Owner: Muse, issue #19 (MP-IOS-008). Parent epic: #13.

- [Two-account acceptance script](two-account-acceptance.md) — the
  real-device run that proves create/import, invite, join, and
  coordinate across two accounts.
- [Traceability and beta criteria](traceability.md) — every P0/P1
  requirement in #19 mapped to a screen, a test, or an explicit
  deferral, plus what "ready for beta" means.

Rules for every run:

- Test identities and staging/fixtures only. Never a real person's
  account, chat, or invitation link.
- No production data, no production backend, no secrets in notes or
  screenshots. Invitation links are passwords until used — never paste
  one into an issue, log, or screenshot.
- Record device, iOS version, build, and environment with the result.
  A simulator or preview pass is not a device pass; say which it was.
