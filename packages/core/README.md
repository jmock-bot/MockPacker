# @mockpacker/core

Rules shared by the web app (`src/`) and the iOS app (`apps/ios/`): row types,
packing list and outfit rules, the readiness score, chat import, status labels
and date helpers.

- Plain TypeScript with no dependencies. No DOM, React, network, storage, icon
  names or CSS classes; those belong to each app.
- Relative imports include `.ts`, so Node, Vite and Metro all run the source
  directly. There is no build step.
- The web app keeps thin re-exports in `src/lib/`, so its imports are unchanged.
- `test/golden/*.json` was recorded from the web app before the code moved here.
  If a golden test fails, scores or lists changed for existing trips. Edit the
  file only when that change is intended.

Run `npm test` and `npm run typecheck:core` from the repository root.
