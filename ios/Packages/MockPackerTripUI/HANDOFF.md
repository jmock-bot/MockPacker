# MockPackerTripUI — P0 Integration & macOS Handoff

Tracks **Issue #18 (`MP-IOS-007`)** on branch `ios/gemini-trip-ui` (parent epic #13).

## Scope Delivered (P0)

### 1. `ios/Packages/MockPackerUIStyle/`
- Complete SwiftUI translation of `src/index.css` & `tailwind.config.js` (Light + Dark, Dynamic Type, Reduce Transparency, Reduce Motion, VoiceOver).
- Reusable across `MockPackerTripUI`, Muse's collaboration screens (#19), and Claude's auth/shell (#20).

### 2. `ios/Packages/MockPackerTripUI/`
- **`TripsListView`**: Active trip switcher, trip count hero, Demo badge, Load Demo Trip CTA, Join by invite code (`redeemInvite`), destructive Delete confirmation dialog, chat-import & plan-a-trip navigation hooks, offline/pending/failed sync banner, empty/loading/error states.
- **`TripHomeView`**: Plane 2a countdown hero (local calendar day math matching PR #24's timezone fix), Plane 2b `MPReadinessRing` + 6-category breakdown, alerts, prioritized recommended actions, per-traveler packing progress, compact weather snapshot (with honest unavailable state), quiet Deliveries & Activity Feed sections, demo & sync banners, no-trips onboarding & loading/error states.
- **`PackingListView`**: Packing count hero & overall progress bar, per-traveler progress filter strip, status filter pills (`All`, `To pack`, `Packed`, `To buy`), native `.searchable`, last-minute callout card, 20-category grouped checklist matching `packages/core/src/statuses.ts`, optimistic pack toggles with visible per-item `Pending sync` / `Sync failed` badges + Retry, native action `Menu` for Edit / Status / Quantity / Duplicate / Remove, Viewer read-only enforcement.
- **`PackingItemEditorSheet`**: Native `Form` sheet for adding and editing packing items, enforcing `http`/`https` product URL validation (PR #23 `MP-04` / migration 007).
- **`TripUIFixtures` & `#Preview` coverage**: Populated 4-traveler beach trip, Dark mode, Accessibility XXXL (`dynamicTypeSize = .accessibility3`), Offline + pending/failed rows, Viewer read-only, Empty checklist, No-trips onboarding, Loading skeletons, and Failure states.

---

## Dependency Injection Seam (Wiring to `MockPackerContracts` #14 & `MockPackerData` #22/#21)

`MockPackerTripUI` has **zero Supabase imports**, **zero secrets**, and **no web views**.

When `MockPackerContracts` (#14) and `MockPackerData` (#22) land on `ios/integration`, Claude's composition root (`ios/MockPackerApp/`, #20) connects the real backend by conforming a lightweight adapter to `TripDataProviding`:

```swift
// Example adapter in ios/MockPackerApp/Adapters/LiveTripDataProvider.swift
struct LiveTripDataProvider: TripDataProviding {
    // Inject Perplexity's repository / offline queue + MockPackerCore readiness engine
    // Map MockPackerContracts DTOs -> TripSummary, TripDetailSnapshot, PackingItemModel
    // Throw TripDataError with wording for the person. Other errors show a general message.
}
```

And handle `TripRouteDestination` callbacks to switch tabs or present Claude/Muse flows:
- `.newTrip` → Trip creation wizard
- `.importFromChat` → Muse's group-chat import sheet (#19)
- `.group` → Muse's Group hub (#19)
- `.days`, `.dayDetail(date:)`, `.bag`, `.shipments` → P1 screens (follow-up PR)

---

## Known Environment Limitations (Linux Sandbox)

Per Issue #18, this work was authored in the Antigravity Linux environment where **Swift / Xcode / iOS Simulator are not installed**. None of the Swift files in this PR have been compiled or executed on macOS/iOS yet.

### macOS Verification Checklist for Claude (#20) / Copilot (#17)
1. **Package compilation (macOS / iOS Simulator):**
   ```bash
   cd ios/Packages/MockPackerUIStyle && swift build
   cd ../MockPackerTripUI && swift build
   ```
   Or build via `xcodebuild -scheme MockPacker -destination 'platform=iOS Simulator,name=iPhone 16'` once wired into `ios/MockPackerApp/`.
2. **Xcode Previews & Accessibility Audit:**
   - Open `MockPackerUIStylePreviews.swift`, `TripsListView.swift`, `TripHomeView.swift`, `PackingListView.swift`, `PackingItemEditorSheet.swift`, and `TripUIPreviewCatalog.swift`.
   - Verify Light, Dark, Reduce Transparency, Reduce Motion, and `.accessibility3` previews.
   - Run Xcode Accessibility Inspector / `performAccessibilityAudit()` on Home, Packing, and Trips.
3. **Readiness:** comes from `MockPackerCore`, whose golden tests cover it.

## Not supported yet
- **Offline checkmarks:** refused with a message until the saved queue (#21) is connected.
- **Field-only edits:** changing a quantity or status sends the whole item, so it can overwrite someone else's edit to another field.

---

## Follow-Up P1 Scope (Separate PR after P0 Sign-off)
- Daily Plans + Day Detail (weather, activities, What to Wear, outfit options & voting display)
- The Bag + Shop screen (honest unavailable state / Add by URL / safe `SFSafariViewController` links — replacing the web `SERPAPI_KEY` developer banner)
- Shipments + Delivery Risk panel (manual tracking + safe carrier deep links; no fake live tracking claims)
- Profile screen (sizes, fit, style, accessibility & care notes)
