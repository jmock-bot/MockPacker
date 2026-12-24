#!/usr/bin/env bash
# Run from a combined checkout. No project credentials or hosted services needed.
set -euo pipefail
cd "${1:-$(dirname "$0")/../..}"
git rev-parse HEAD
swift --version
node --version
(cd packages/core && node --test test/*.test.ts)
for name in Contracts Core Data; do
  dir="ios/Packages/MockPacker$name"
  test -f "$dir/Package.swift" || { echo "Missing $dir" >&2; exit 1; }
  echo "Testing $dir"
  swift test --package-path "$dir" -j "${JOBS:-4}"
done
if [[ "${REQUIRE_OFFLINE:-1}" == 1 ]]; then
  test -f ios/Packages/MockPackerData/Tests/MockPackerDataTests/Offline/ChecklistTests.swift ||
    { echo 'Missing #29 offline suite' >&2; exit 1; }
fi
