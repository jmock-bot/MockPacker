# @mockpacker/core

Trip rules for the web app (`src/`): row types, packing list and outfit rules, the
readiness score, chat import, status labels and date helpers.

- Plain TypeScript with no dependencies. No DOM, React, network, storage, icon
  names or CSS classes; those belong to the web app.
- Relative imports include `.ts`, so Node and Vite run the source directly. There
  is no build step.
- The web app keeps thin re-exports in `src/lib/`, so its imports are unchanged.

## Golden files

`test/golden/` holds inputs and expected results. The results were recorded from
the web app before the code moved here. The iOS app has its own Swift version of
these rules in `apps/ios/MockPackerCore`, tested against the same files.

If a golden test fails, scores or lists changed for existing trips. Edit the
expected result only when that is intended, and change both languages. After
editing `test/scenarios.ts`, run `npm run golden:inputs -w @mockpacker/core`.

Run `npm test` and `npm run typecheck:core` from the repository root.
