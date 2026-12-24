#!/usr/bin/env bash
# Run from a combined checkout. No project credentials or hosted services needed.
set -euo pipefail
cd "${1:-$(dirname "$0")/../..}"
git rev-parse HEAD
swift --version
node --version

if [[ -f ios/scripts/check_boundaries.py ]]; then
  python3 ios/scripts/check_boundaries.py
fi

(cd packages/core && node --test test/*.test.ts)

# Guard against silently running against an empty placeholder Contracts package.
test -f ios/Packages/MockPackerContracts/Tests/MockPackerContractsTests/ContractsTests.swift ||
  { echo 'Missing real MockPackerContracts test suite (#33/#46)' >&2; exit 1; }

for dir in \
  ios/Packages/MockPackerContracts \
  ios/Packages/MockPackerCore \
  ios/Packages/MockPackerData \
  ios/MockPackerApp/Shell
do
  test -f "$dir/Package.swift" || { echo "Missing $dir" >&2; exit 1; }
  echo "Testing $dir"
  swift test --package-path "$dir" -j "${JOBS:-4}"
done

if [[ -d ios/Packages/MockPackerCollaborationUI/Tests ]]; then
  echo "Testing ios/Packages/MockPackerCollaborationUI"
  swift test --package-path ios/Packages/MockPackerCollaborationUI -j "${JOBS:-4}"
fi

if [[ "${REQUIRE_OFFLINE:-1}" == 1 ]]; then
  test -f ios/Packages/MockPackerData/Tests/MockPackerDataTests/Offline/ChecklistTests.swift ||
    { echo 'Missing #29 offline suite' >&2; exit 1; }
  swift test --package-path ios/Packages/MockPackerData --list-tests | grep -q 'ChecklistTests' ||
    { echo 'Offline ChecklistTests not registered in MockPackerDataTests' >&2; exit 1; }
fi
