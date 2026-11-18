# KBI Digital Menu — Online Ordering Backend & Web Menu

Offline-first QR and web ordering for the KBI Digital Menu, backed by Supabase
(PostgreSQL + RLS + RPCs + Auth + Realtime) and a dependency-free static web
menu (`../web_menu/`).

## Architecture & Security Model

- **Offline-first by default:** When the Flutter app is built without
  `SUPABASE_URL` and `SUPABASE_ANON_KEY` (`--dart-define`), Supabase is never
  initialised, no network requests are made, and no sign-in UI appears in
  Menu → Settings.
- **Server-side pricing:** Customers submit only item IDs, option choice IDs,
  quantities, and notes. `place_order` (and `place_staff_order`) computes all
  prices on the server from `shop_menus`. Client totals are ignored.
- **Table QR tokens:** Secret 128-bit tokens are stored as SHA-256 hashes in
  `public.shop_tables.token_hash`. QR orders are rate-limited per table (default
  5 orders per 10 minutes) and deduplicated per shop via `idempotency_key`.
- **Row-Level Security:** Enabled on every table (`shops`, `shop_menus`,
  `shop_tables`, `shop_day_counters`, `orders`, `order_events`). The `anon` role
  has zero table access and can only call `get_public_menu`, `place_order`, and
  `get_order_status`.

---

## 1. Local Development Setup

> **Note:** If another Supabase project on this machine uses the default `543xx`
> ports, this project is configured in `supabase/config.toml` to use `554xx`
> (`55421` API, `55422` DB, `55424` Mailpit). Do not stop other projects'
> containers.

Start the local stack (skipping unused services):

```bash
supabase start -x studio,imgproxy,edge-runtime,logflare,vector,supavisor,storage-api,postgres-meta
```

Reset the database and run the pgTAP test suite (87 tests):

```bash
supabase db reset && supabase test db
```

Load the local demo shop (`demo-cafe-01` with tables `DemoTable1DemoTable1_1`
and `DemoTable2DemoTable2_2`):

```bash
docker exec -i supabase_db_kbi psql -U postgres < supabase/dev/demo_shop.sql
```

Generate the gitignored `web_menu/config.js` from `supabase status -o env`
(`API_URL` and `ANON_KEY` / `PUBLISHABLE_KEY`), then serve the static customer
web menu (using port `8787` if `8080` is occupied):

```bash
cat <<'EOF' > web_menu/config.js
window.KBI_CONFIG = {
  supabaseUrl: 'http://127.0.0.1:55421',
  anonKey: '<ANON_KEY_FROM_supabase_status>',
};
EOF

node web_menu/serve.mjs 8787
```

Open the demo table link in a browser:

```text
http://127.0.0.1:8787/m/demo-cafe-01?t=DemoTable1DemoTable1_1
```

Run the Flutter app against the local backend (iOS Simulator can reach
`127.0.0.1`; email OTP sign-in codes appear in Mailpit at
`http://127.0.0.1:55424`):

```bash
flutter run \
  --dart-define=SUPABASE_URL=http://127.0.0.1:55421 \
  --dart-define=SUPABASE_ANON_KEY=<ANON_KEY> \
  --dart-define=KBI_MENU_WEB_URL=http://127.0.0.1:8787
```

Run the optional Flutter ↔ local Supabase integration test:

```bash
SUPABASE_URL=http://127.0.0.1:55421 \
SUPABASE_ANON_KEY=<ANON_KEY> \
flutter test test/menu/supabase_integration_test.dart
```

---

## 2. Deploying to Production Supabase

1. Create a fresh Supabase project and enable **Email OTP** sign-in in
   Authentication settings (6-digit codes, no deep-link redirect required).
2. Link this repo to the new project and push the migration:

   ```bash
   supabase link --project-ref <PROJECT_REF>
   supabase db push
   ```

   Never run `supabase/dev/demo_shop.sql` against a production database.
3. Never put `SERVICE_ROLE_KEY` or `.env` files in the app or `web_menu/`. Only
   the public `SUPABASE_URL` and `SUPABASE_ANON_KEY` (or publishable key) are
   used by clients.

---

## 3. Hosting `web_menu/` (Cloudflare Pages or Netlify)

`web_menu/` is plain static HTML/CSS/JS with no build step:

- `web_menu/_redirects` rewrites `/m/*` and `/o/*` to `/index.html` with status
  `200` on both Cloudflare Pages and Netlify.
- `web_menu/config.js` is gitignored. Copy `web_menu/config.example.js` to
  `web_menu/config.js` (or generate it in the deploy command) with your
  production `supabaseUrl` and `anonKey`:

  ```js
  window.KBI_CONFIG = {
    supabaseUrl: 'https://YOUR-PROJECT.supabase.co',
    anonKey: 'YOUR-ANON-OR-PUBLISHABLE-KEY',
  };
  ```

- Recommended security headers (already enforced locally by `serve.mjs` and
  `<meta http-equiv="Content-Security-Policy">` in `index.html`):
  `X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`,
  `Referrer-Policy: no-referrer`.

---

## 4. Building the Flutter App for Online Ordering

Pass the production `--dart-define` flags at build time:

```bash
flutter build ios --release \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY \
  --dart-define=KBI_MENU_WEB_URL=https://menu.your-domain.com

flutter build apk --release \
  --dart-define=SUPABASE_URL=https://YOUR-PROJECT.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY \
  --dart-define=KBI_MENU_WEB_URL=https://menu.your-domain.com
```

Omitting these `--dart-define` flags produces a strictly offline build.

---

## 5. Known Limitations

- **Photos stay on the phone:** `publishMenuJson()` strips local `photoFile`
  names; the hosted web menu currently has no item images (requires Supabase
  Storage bucket + image upload).
- **No background push notifications:** New orders trigger sound + vibration
  while the app is open (realtime + 20s polling). Alerts while the app is closed
  require FCM / APNs credentials and a push webhook/edge function.
- **KHQR payments are manual:** Digital/KHQR payments are always marked
  `khqrCheckedByStaff` after staff visually confirm the transfer in their
  banking app; there is no automatic bank webhook confirmation.
- **Scope not yet built:** Multiple menus per shop, printable QR PDF cards,
  POS refunds, and multi-staff role permissions.
