#!/usr/bin/env bash
# Run from a combined checkout. No project credentials or hosted services needed.
set -euo pipefail
cd "${1:-$(dirname "$0")/../..}"
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then git rev-parse HEAD; fi
test -f ios/Packages/MockPackerContracts/Sources/MockPackerContracts/Services.swift ||
  { echo 'Missing shared contracts: shell placeholders cannot run this gate.' >&2; exit 1; }
test -f ios/Packages/MockPackerData/Sources/MockPackerData/NativeRepositories.swift ||
  { echo 'Missing typed Data adapters.' >&2; exit 1; }
python3 ios/scripts/check_boundaries.py
if [[ "${REQUIRE_OFFLINE:-1}" != 1 ]]; then echo "PARTIAL RUN: offline coverage not required; not an alpha pass"; fi
swift --version
node --version
npm --prefix packages/core test
node --test tests/security/weather-proxy.test.mjs
swift test --package-path ios/MockPackerApp/Shell -j "${JOBS:-4}"
log=$(mktemp)
trap 'rm -f -- "$log"' EXIT
for name in Contracts Core Data; do
  dir="ios/Packages/MockPacker$name"
  test -f "$dir/Package.swift" || { echo "Missing $dir" >&2; exit 1; }
  echo "Testing $dir"
  swift test --package-path "$dir" -j "${JOBS:-4}" 2>&1 | tee "$log"
done
if [[ "${REQUIRE_OFFLINE:-1}" == 1 ]]; then
  awk '/Test Suite .*ChecklistTests.* passed/ {found=1;next}
       found && /Executed [1-9][0-9]* tests?, with 0 failures/ {print "Offline:", $0; ok=1}
       found {found=0} END {exit !ok}' "$log" ||
    { echo 'No passing offline XCTest suite recorded' >&2; exit 1; }
fi
echo 'Portable checks only. Separate Apple simulator, device and backend acceptance required.'
