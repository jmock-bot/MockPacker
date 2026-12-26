# MockPacker

MockPacker turns a group chat into a trip plan. Travelers can plan activities,
coordinate outfits, track what still needs packing and see how ready the group
is for departure.

| Choose a client | Start here | Where changes go |
| --- | --- | --- |
| Native iOS (SwiftUI) | [Run in Xcode](#run-in-xcode) | Sample data in memory. Changes disappear on sign-out or app restart. |
| Web (React, TypeScript and Vite) | [Run locally](#run-the-web-app-locally) | The Supabase project you configure. Netlify Functions handle provider requests. |

## Run in Xcode

Use a Mac with Xcode 26 or later and an iPhone simulator running iOS 17 or
later. The preview needs no Supabase account, API keys, database migrations or
Node.js installation.

For a fresh checkout of the latest integrated iOS work:

```bash
git clone --branch ios/integration https://github.com/jmock-bot/MockPacker.git
cd MockPacker
open ios/MockPackerApp/MockPackerApp.xcodeproj
```

If you already have the repository, open the project from its root. Both
`main` and `ios/integration` contain the app. Use `ios/integration` for native
changes that may not yet be on `main`. The Expo prototype in `apps/ios/` is
not the Xcode app.

1. Wait for Xcode to resolve Swift packages. Select the **MockPackerApp** scheme and an iPhone simulator.
2. Press **Command + R**. Sign in with a made-up email and password. Do not use real credentials.
3. Open a sample trip, check off a packing item, then return to the dashboard. You can also create a trip, import sample chat text, try an invitation or send a group message.

**Preview limits:** Real accounts, offline sync, Days, Bag, Shipments, trip
deletion, role changes and member removal are not available in the sample app.
Keep `MP_ENVIRONMENT` set to `preview`. The [app configuration](ios/MockPackerApp/App/AppComposition.swift)
does not connect the [Data package](ios/Packages/MockPackerData/README.md) to a live server.

See the [iOS guide](ios/README.md) for device signing, invitation links and
simulator tests. For package ownership and dependency rules, see the
[SwiftUI architecture decision](docs/adr/0002-swiftui-app.md).

### Run the portable regression suite

From the repository root, run `bash ios/Packages/native-regression.sh` with
Swift 6.2, Python 3, Node.js 22.24 and npm. Linux also needs SQLite development
headers (`libsqlite3-dev` on Ubuntu). The script checks package boundaries,
TypeScript rules, the weather proxy, the Swift shell, Contracts, Core and Data,
including SQLite tests. It does not run SwiftUI screens or contact a hosted
backend. See the [test matrix and device checklist](ios/Packages/NATIVE-HANDOFF.md).

## Run the web app locally

Use Node.js 22 and npm. If you do not have a development project, follow
[Supabase setup](#1-supabase-setup) first. The web app uses the project you
configure, so use a separate development project for test data.

```bash
npm ci
cp -n .env.example .env
```

Set `VITE_SUPABASE_URL` and `VITE_SUPABASE_PUBLISHABLE_KEY` in your local
`.env`. Never put server secrets in a `VITE_` variable or commit your `.env`.

- `npx netlify dev` runs the frontend and functions together.
- `npm run dev` runs the frontend only. Product search needs the functions.
- `npm run typecheck`, `npm test` and `npm run build` check types, run the shared rules tests and build the web app, respectively.

## Web features

The web app is an installable PWA built with React, TypeScript, Vite and
Tailwind CSS. The table describes the web app, not the iOS preview.

| Area | What it does |
| --- | --- |
| **Trip creation** | 5-step wizard: basics (dates, transport, lodging, trip type), destination, travelers, activity picker (25+ activity types with dress code / setting / intensity / equipment), review → generates the packing list. Or skip the wizard and **import a trip from a group chat**: paste the conversation and MockPacker heuristically picks out dates, a destination, travelers (from "Name: message" senders), and mentioned activities — shown as an editable preview before the trip (and its packing list + chat history) is created |
| **Chat** | Per-trip group chat (`chat_messages`, realtime), reachable from the Home banner, the Trips list, and its own tab. Imported trips arrive with the pasted conversation already seeded in |
| **Packing engine** | Rule-based generator in `packages/core/src/packing.ts`: trip length, laundry availability, weather forecast, transport (flight → TSA liquids, boarding passes; car → snacks, chargers), lodging (camping gear, rental laundry), international travel (passport, adapters), activities (beach, ski, golf, hiking, formal, business…), trip type (family → kids' items), last-minute flags |
| **Packing checklist** | Grouped by 20 categories, filter by traveler/status, per-traveler progress, quantities, required/optional, duplicate, move category, reassign, notes, product link, price |
| **The Bag** | Trip inventory (not a checkout cart): Need → Considering → Own → Ordered → Shipped → Delivered, plus Packed. Purchases happen at the retailer via product links |
| **Daily plans** | A page per trip day: forecast (temp range, rain %, wind), activities with dress codes, group theme, per-traveler **What to Wear** recommendation (weather + activities + dress code + theme + duplicate-outfit avoidance), outfit options with photos, votes, and a "wear this" pick |
| **Group** | Invite by email / shareable link / QR; roles (Owner / Organizer / Traveler / Viewer) enforced by RLS; themed days with palettes + voting + approval; coordination board showing everyone's outfit side by side; private photo gallery with comments + reactions; live activity feed; realtime sync via Supabase channels |
| **Shopping** | Server-side product search (SerpAPI Google Shopping — never scrapes Google), filters (price, brand, size, color, store, category), compare tray, save to Bag with traveler/day/activity assignment |
| **Shipments** | Carrier + tracking + retailer + order number + ETA; status pipeline (Order placed → … → Delivered, plus Delayed/Exception/Returned); deep links to USPS/UPS/FedEx/DHL/Amazon tracking; **Delivery Risk** panel (arriving after/near departure, delayed, ordered-without-tracking, not-yet-ordered); linked Bag items follow shipment status |
| **Readiness** | Weighted score with breakdown (Packing, Shopping, Shipping, Documents, Outfits, Activity prep), per-traveler progress, and actionable alerts on the Home dashboard |
| **Auth & profiles** | Supabase Auth: email/password, magic link, **Google**, **Apple**; profile with photo, home location, sizes, fit, gender-neutral preference, colors, style/travel prefs, accessibility + care notes |
| **PWA** | Installable (Android/desktop native prompt, iOS instructions), offline app shell, scroll restoration, safe-area support, maroon backpack icon |
| **Demo** | One tap loads a seeded 4-traveler, 5-day beach trip: formal dinner, approved all-white theme day, packing progress, saved products, one delivered + one delayed shipment, outfit photos, comments, feed |

---

## 1. Supabase setup

1. Create a project at [supabase.com](https://supabase.com).
2. In **SQL Editor**, run the migrations in order:
   1. [`supabase/migrations/001_schema.sql`](supabase/migrations/001_schema.sql) — tables, enums, triggers, RLS, storage buckets
   2. [`supabase/migrations/002_demo.sql`](supabase/migrations/002_demo.sql) — the `seed_demo_trip()` function behind the "Load a demo trip" button
   3. [`supabase/migrations/003_trips_select_policy.sql`](supabase/migrations/003_trips_select_policy.sql) — only needed for databases migrated before the trips select-policy fix landed in 001 (fixes "new row violates row-level security policy for table trips" when creating a trip)
   4. [`supabase/migrations/004_chat.sql`](supabase/migrations/004_chat.sql) — `chat_messages` table + RLS for per-trip group chat
   5. [`supabase/migrations/005_security_hardening.sql`](supabase/migrations/005_security_hardening.sql) — ownership and role protection, invite expiry, upload limits
   6. [`supabase/migrations/006_membership_chat_realtime.sql`](supabase/migrations/006_membership_chat_realtime.sql) — private invite codes, membership and chat rules, live sync
   7. [`supabase/migrations/007_link_checks.sql`](supabase/migrations/007_link_checks.sql) — product and tracking links must be web addresses
   8. [`supabase/migrations/008_create_trip.sql`](supabase/migrations/008_create_trip.sql) — creates a trip in one step, for the iOS app only; the website does not need it

   **Updating an existing project:** deploy the web app first, then run
   whichever of 005, 006 and 007 you haven't run yet, in order. All three keep
   existing data, except that 007 clears saved links that aren't web addresses.
   If you re-run an earlier file later, run 005 and then 006 again afterwards.

   If the run finishes with a NOTICE about `storage.objects` policies, your
   project's SQL role can't create storage policies directly. Create them in
   **Dashboard → Storage → Policies** instead, mirroring the expressions at the
   bottom of `001_schema.sql`: `trip-photos` (select/insert/delete allowed when
   `public.is_trip_member((split_part(name, '/', 1))::uuid)` — use
   `can_contribute` for insert/delete) and `avatars` (public read; users write
   only under their own `auth.uid()` folder).

   **Troubleshooting:** If a table is missing or a trip insert fails, confirm
   the project and migration history before retrying. Check the first SQL
   error and inspect the policies without changing data:

   ```sql
   select schemaname, tablename, policyname
   from pg_policies
   where schemaname = 'public' and tablename = 'trips';
   ```

   Do not reset a shared database or rerun the initial schema as a general
   repair. Review any recovery plan with the project owner first.

3. **Authentication → Providers**: enable **Email**, **Google**, and **Apple**
   (see [OAuth setup](#oauth-setup-google--apple) below for the redirect URLs —
   this is the step people get wrong).
4. **Authentication → URL Configuration**: set the **Site URL** and **Redirect
   URLs** allow-list (again, see [OAuth setup](#oauth-setup-google--apple)).
5. Copy the **Project URL** and your **API keys** from **Project Settings →
   API Keys**. MockPacker uses Supabase's new key format:
   - **publishable key** (`sb_publishable_…`) — the browser key, replaces the
     old anon key. Safe to expose; RLS protects the data.
   - **secret key** (`sb_secret_…`) — server-side only, replaces the old
     service-role key. Bypasses RLS. Only used by the Netlify Functions, and
     only for the legacy token-verification fallback (see below).

   The legacy **anon** and **service_role** keys still work as a fallback, so
   you can migrate on your own schedule.

### OAuth setup (Google & Apple)

The single most common OAuth mistake is pointing Google/Apple at your app URL.
They don't redirect to your app — **they redirect to Supabase, and Supabase
redirects to your app.** So there are two separate allow-lists:

**A · Provider console** (Google Cloud Console → Credentials → your OAuth
client; or the Apple Services ID). Set the **Authorized redirect URI** to
**Supabase's** callback — never your app:

```
https://<YOUR_PROJECT_REF>.supabase.co/auth/v1/callback
```

Don't hand-type it: **Supabase → Authentication → Providers → Google** shows the
exact **"Callback URL (for OAuth)"** to copy. In Google, also add your app
origins under **Authorized JavaScript origins** (e.g.
`https://your-site.netlify.app` and `http://localhost:8888`).

**B · Supabase → Authentication → URL Configuration** — where Supabase is
allowed to send the user *after* login:

- **Site URL:** your canonical app URL, e.g. `https://your-site.netlify.app`
- **Redirect URLs** (glob allow-list — the app returns to routes like `/join/…`):
  - `https://your-site.netlify.app/**`
  - `https://deploy-preview-*--your-site.netlify.app/**` (Netlify PR previews)
  - `http://localhost:8888/**` (`netlify dev`) or `http://localhost:5173/**` (`vite`)

**C · App env** — leave `VITE_AUTH_REDIRECT_URL` **blank**. The client
(`src/context/AuthContext.tsx`) falls back to `window.location.origin`, so login
returns to whatever origin the user is on — localhost, preview, or production —
automatically. Only set it to force one origin, and if so it's your **app** URL,
**never** the `…supabase.co` URL (that would strand users on the Supabase
domain after login).

> Quick failure map: `redirect_uri_mismatch` from Google → the callback in **A**
> is wrong or missing. "requested path is invalid" from Supabase → the origin
> isn't in the **B** allow-list.

### Security model (RLS)

- Every trip-scoped table is protected by Row Level Security: only **members
  of that trip** can read it, and write access is role-gated
  (`owner`/`organizer` for itinerary + members; any non-viewer for their own
  packing items, outfits, photos, comments, votes, shipments).
- Invitations are placeholder member rows with a random code; `redeem_trip_invite()`
  (security definer) atomically claims the row for the signed-in user.
- **Photos are private**: they live in the `trip-photos` bucket under
  `<trip_id>/…`, storage policies only allow that trip's members, and the app
  displays them through short-lived signed URLs. Avatars are public.
- **Function auth**: the Netlify Functions authenticate the caller with
  [`@supabase/server`](https://www.npmjs.com/package/@supabase/server), which
  verifies the user's JWT locally against the project's JWKS — no round-trip to
  the auth server and no secret key needed. The shared helper lives in
  `netlify/functions/_supabaseAuth.ts`. A secret / service-role key is used
  only for the legacy fallback that covers projects still issuing HS256 tokens.

---

## 2. Netlify deployment

[`netlify.toml`](netlify.toml) configures build, functions, SPA fallback, and
the `/api/*` alias.

### Environment variables (Site settings → Environment variables)

| Variable | Scope | Value |
| --- | --- | --- |
| `VITE_SUPABASE_URL` | Builds + Functions | Supabase project URL |
| `VITE_SUPABASE_PUBLISHABLE_KEY` | Builds | Publishable key `sb_publishable_…` (browser key, safe to expose). Falls back to `VITE_SUPABASE_ANON_KEY` |
| `VITE_AUTH_REDIRECT_URL` | Builds | Optional; defaults to the current origin |
| `SUPABASE_URL` | Functions | Optional — Functions fall back to `VITE_SUPABASE_URL` |
| `SUPABASE_JWKS_URL` | Functions | Optional — derived from the project URL (`…/auth/v1/.well-known/jwks.json`) when unset |
| `SUPABASE_SECRET_KEY` | **Functions only** | Secret key `sb_secret_…`. **Never referenced by frontend code.** Optional — only the legacy HS256 fallback needs it. Falls back to `SUPABASE_SERVICE_ROLE_KEY` |
| `SERPAPI_KEY` | Functions | Optional — enables product search |
| `SEARCH_COUNTRY` | Functions | Optional — ISO country for results (default `us`) |
| `UPS_CLIENT_ID` / `UPS_CLIENT_SECRET`, `FEDEX_API_KEY` / `FEDEX_SECRET_KEY`, `USPS_USER_ID`, `DHL_API_KEY` | Functions | Optional carrier configuration checks only. Credentials do not enable live tracking. |

A template lives in [`.env.example`](.env.example). **Without the optional
keys the app still runs** — search shows a clear "not connected yet" state,
shipping falls back to manual statuses + carrier deep links, and weather uses
keyless Open-Meteo directly.

### Netlify Functions

| Endpoint | Purpose |
| --- | --- |
| `POST /api/product-search` | Server-side product search (SerpAPI Google Shopping). Auth-required, rate-limited |
| `POST /api/track-shipment` | Carrier-API integration point (UPS/FedEx/USPS/DHL). Reports `configured:false` until credentials are set |
| `GET /api/weather` | Authenticated weather proxy. The web app normally calls Open-Meteo directly. |

---

## 3. Project structure

```
netlify/functions/     product-search, track-shipment, weather;
                       _supabaseAuth (shared @supabase/server token check)
public/                manifest.webmanifest, sw.js (offline shell), icons
supabase/migrations/   001 schema+RLS+storage · 002 demo seed function ·
                       003 trips select-policy fix · 004 chat_messages+RLS ·
                       005 security hardening · 006 membership/invites/chat+live sync · 007 link checks
build/                 securityHeaders (generates the Content-Security-Policy)
packages/core/         TypeScript packing, outfit, readiness and chat import rules
                       plus golden fixtures for Swift parity
ios/MockPackerApp/     Xcode project, SwiftUI shell and UI tests
ios/Packages/          Swift engines, contracts, data services, UI and test scripts
apps/ios/              Expo prototype, kept for reference
src/
  lib/                 packing (list engine + what-to-wear), readiness (score),
                       weather (Open-Meteo), activities (catalog), statuses,
                       carriers, searchApi, chatImport (heuristic parser for
                       the group-chat import flow), format, supabase, types
  context/             AuthContext (email/OAuth/magic-link + profile),
                       TripContext (trips, members, items, outfits, themes,
                       photos, comments, shipments, feed, chat messages,
                       realtime sync), ToastContext
  components/          ui (buttons/cards/modals/readiness ring), Layout,
                       shared (avatars, weather badge, photo + comment thread),
                       ItemFormModal, ImportChatModal (create a trip from a
                       pasted group chat), InstallPrompt, ScrollRestoration
  pages/               Login, Home (readiness dashboard), Chat, Trips, NewTrip
                       (wizard), Packing, Days (+ day detail with outfits),
                       Group (members/themes/board/photos), Bag, Search,
                       Shipments, Profile, Join
```

---

## 4. Web data and provider limits

- Shipment status is manual. The [tracking function](netlify/functions/track-shipment.ts)
  checks provider configuration but does not fetch carrier events. Use the
  carrier links to check live delivery status.
- Prices and availability come from the search provider and can change at the
  retailer — the UI timestamps and labels them, and links out for purchase.
  MockPacker **does not process payments**.
- Weather beyond ~16 days shows "forecast not available yet" instead of
  guessing.
- Demo content is clearly labeled and isolated to a deletable demo trip.
