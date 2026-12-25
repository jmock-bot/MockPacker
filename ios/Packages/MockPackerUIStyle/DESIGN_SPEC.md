# MockPackerUIStyle — Native SwiftUI Design System Spec

Translated from `src/index.css` and `tailwind.config.js` for iOS 17+ / macOS 14+ (`swift-tools-version: 6.0`). Designed for reuse across **Gemini/Antigravity** (`MockPackerTripUI`), **Muse** (#19 collaboration & group flows), and **Claude** (#20 app shell & native auth).

---

## 1. Three-Plane Architecture

| Plane | SwiftUI Primitive | Role & Rules |
| --- | --- | --- |
| **Plane 1 — Canvas** | `MPCanvasBackground` / `.mpCanvasBackground()` | Fixed warm radial-gradient backdrop (`#F7F2E9` + apricot `#FBE6D2` + clay `#F2DED4` light; `#121211` + ember `#231B14` + olive dusk `#1C1B15` dark). Never scrolls, never accepts taps, never uses cool teal accent. |
| **Plane 2 — Content** | `MPCard` / `.mpContentSurface()` | Softly translucent lifted cards (`0.86` light / `0.80` dark, snapping to `1.0` under Reduce Transparency), warm ink-tinted diffuse shadow, 1pt top highlight, optional `quiet: true` hairline section for secondary content, optional 3pt `edgeColor` (identity/status only, never accent). |
| **Plane 3 — Controls & Chrome** | `.mpChromeSurface()`, `MPButtonStyle(.primary)` | Blurred chrome (`.ultraThinMaterial`, opaque under Reduce Transparency) and tighter control shadow reserved for primary buttons and sheets. |

---

## 2. Color Tokens (`MPColors`)

All colors resolve dynamically via `UIColor` / `NSColor` dynamic providers so the package works standalone without requiring host-app `.xcassets`.

| Token | Light | Dark | Rule |
| --- | --- | --- | --- |
| `accent` | `#0B6E6E` | `#4FB0B0` | **Interaction only** ("you can tap this"). Never decorative. |
| `accentHover` / `accentPressed` | `#095A5A` / `#074747` | `#3D9595` / `#2D7878` | Press feedback on primary controls. |
| `accentTint` | `#E6F2F2` | `#16302F` | Selected-state wash. |
| `onAccent` | `#FFFFFF` | `#0F1A1A` | Foreground on `accent`, `danger`, and `success` fills (clears AA+ in both modes). |
| `canvasBase` / `canvasGlowA` / `canvasGlowB` | `#F7F2E9` / `#FBE6D2` / `#F2DED4` | `#121211` / `#231B14` / `#1C1B15` | Warm-only atmospheric stops. |
| `surface` / `surfaceAlt` | `#FFFFFF` / `#F4F2ED` | `#1B1A18` / `#232220` | Cards, inputs, recessed chips. |
| `border` / `borderStrong` / `borderControl` | `#E4E1D9` / `#C6C2B7` / `#8A867C` | `#2F2E2A` / `#3E3D38` / `#706E66` | Hairlines & WCAG 1.4.11 >=3:1 form borders. |
| `ink` / `inkSoft` / `inkFaint` | `#1A1A17` / `#5C5B54` / `#4F4D46` | `#EDEDEA` / `#9B998F` / `#B0AEA4` | Every tier clears >=4.5:1 on every canvas stop & translucent card. |
| `success` / `warning` / `danger` | `#1F6A2F` / `#8F5100` / `#B22E23` | `#6FCF73` / `#E0A33A` / `#E5736B` | Semantic state only; clears AA on 15% self-wash. |

---

## 3. Typography (`MPTextStyle` / `.mpFont(...)`)

Four sizes only, scaled with **Dynamic Type** using semantic SwiftUI fonts:
- `.display`: large title, bold. Reserved for the single dominant countdown/count numeral on a screen.
- `.body`: 17pt regular (scales with `.body`).
- `.label`: semibold (scales with `.subheadline`).
- `.caption`: medium (scales with `.caption`).
Text wraps vertically instead of shrinking or clipping at larger content sizes.

Pass `monospacedDigits: true` for all countdowns, percentages, prices, and quantities.

---

## 4. Accessibility & Motion Guarantees

- **Touch targets:** `MPSpacing.minTouchTarget = 44` enforced on `MPButton`, `MPFilterChip`, `MPSectionHeader` action buttons, and checklist checkboxes.
- **Reduce Transparency:** `MPColors.contentAlpha` and `MPColors.chromeAlpha` snap to `1.0` and `.mpChromeSurface()` drops `.ultraThinMaterial`.
- **Reduce Motion:** `MPMotion` disables button/card press scale (`0.98`) and skeleton pulse animations while keeping quick opacity state transitions.
- **VoiceOver:** `MPReadinessRing` and `MPProgressBar` expose clean percentage values; decorative SF Symbols and `MPCanvasBackground` are `.accessibilityHidden(true)`.

---

## 5. Reusable Primitives for Muse (#19) & Claude (#20)

- **Surfaces:** `MPCanvasBackground`, `MPCard(quiet:edgeColor:padding:)`, `MPCardButtonStyle`, `.mpContentSurface()`, `.mpChromeSurface()`
- **Actions:** `MPButton`, `MPButtonStyle` (`.primary`, `.secondary`, `.tertiary`, `.destructive`, `.success`; `.sm`, `.md`, `.lg`; `isLoading`, `isSuccess`)
- **Badges & Identity:** `MPChip`, `MPFilterChip`, `MPMemberDot`, `MPMemberChip`
- **Progress:** `MPReadinessRing`, `MPProgressBar`
- **Feedback & States:** `MPWarningBanner`, `MPSyncStatusBanner`, `MPSectionHeader`, `MPEmptyStateView`, `MPSkeletonBlock`, `MPSkeletonCard`, `MPSkeletonHomeView`, `MPSkeletonListView`
