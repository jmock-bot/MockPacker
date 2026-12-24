# MockPackerCore

Add this local package to the shell, link MockPackerCore once and import MockPackerCore. Swift 6; Foundation only. No storage, networking, server DTOs or SwiftUI. Adapt #14 records to the public facts initializers; civil dates are YYYY-MM-DD. Use a TravelerFacts projection (String id and role) to retain member identity.

- packing.ts → generatePackingList(trip, activities: activities, weather: forecast). Expand perTraveler items once per traveler and shared items once. No forecast means [].
- packing.ts → recommendOutfit(weather: dayWeather, activities: dayActivities, theme: dayTheme, otherOutfits: others). Filter by traveler/day first.
- readiness.ts → computeReadiness(startDate: start, items: items, shipments: shipments, outfits: outfits, themes: themes, activities: activities, members: members, today: today). Viewer slots count but their progress is hidden.
- chatImport.ts → parseChatImport(text, today: today) and splitChatLines(text). Preserve ambiguous dates for review, not silent correction.
- format.ts → Format.swift. statuses.ts and src/lib/{activities,carriers}.ts → Catalog. Date arithmetic is UTC civil arithmetic, today defaults to local. Supply today explicitly for destination time.

Run swift test --enable-code-coverage from this directory in a repository checkout. Parity reads the four original files in packages/core/test/golden; inputs.json serializes ONLY scenarios.ts inputs so Swift tests need no Node. Check drift with Node 22: node --experimental-strip-types export-inputs.mjs | diff - inputs.json. Never replace expectations with Swift output.

Known limits: formatting targets US English and valid ISO inputs (timestamps with explicit offset); Foundation URL normalization, regex Unicode boundaries and invalid dates can differ from JS. No intentional change to the golden rules. Consolidate with #25 before linking: use only one module; that draft also has a separate input export but lacks chat.
