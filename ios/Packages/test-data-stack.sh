#!/usr/bin/env bash
# Local, read-only review of unmerged packages. Does not update refs or the checkout.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$(git rev-parse --show-toplevel)"
base=$(git rev-parse --verify "${1:-origin/ios/integration}^{commit}")
contracts=$(git rev-parse --verify "${2:-$base}^{commit}")
adapters=$(git rev-parse --verify "${3:-$base}^{commit}")
offline=$(git rev-parse --verify "${4:-$base}^{commit}")
printf 'integration %s\ncontracts %s\nadapters %s\noffline %s\n' "$base" "$contracts" "$adapters" "$offline"
tree=$(git merge-tree --write-tree "$adapters" "$offline") || {
  printf '%s\n' "$tree" >&2
  exit 1
}
temp=$(mktemp -d)
trap 'rm -rf -- "$temp"' EXIT
git archive "$base" packages/core ios/Packages/MockPackerCore ios/scripts ios/MockPackerApp/Shell tests/security/weather-proxy.test.mjs netlify/functions/_weatherProxy.ts | tar -x -C "$temp"
git archive "$contracts" ios/Packages/MockPackerContracts | tar -x -C "$temp"
git archive "$tree" ios/Packages/MockPackerData | tar -x -C "$temp"
REQUIRE_OFFLINE=1 bash "$here/native-regression.sh" "$temp"
