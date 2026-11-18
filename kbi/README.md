# KBI — Khmer Business Intelligence (web platform)

One multi-tenant platform for Cambodian businesses, with four connected experiences on one backend and one database:

| Experience | Routes | Who |
|---|---|---|
| **A. Public website** | `/`, `/features`, `/solutions`, `/pricing`, `/about`, `/contact`, `/demo`, `/download`, `/login`, `/register` | Visitors |
| **B. Business portal** | `/app/*` — dashboard, POS, orders, kitchen, products, inventory, digital menu, tables, customers, debt book, expenses, cash drawer, reports, assistant, team, settings, appointments | Owners & staff |
| **C. Platform admin** | `/admin/*` — overview, businesses, users, plans, website content, inbox, app releases, AI, audit log | KBI staff |
| **D. Public menu & ordering** | `/m/{slug}`, `/m/{slug}/table/{token}`, `/store/{slug}`, `/o/{tracking}` | Customers (no account, no app) |

**Stack:** Laravel 13 · Livewire 3.8 · Alpine.js (bundled with Livewire) · Tailwind CSS 4 · Blade components · Lucide icons (vendored SVG) · MySQL 8 (SQLite for tests/dev) · Laravel Reverb (optional realtime) · queues · bacon/bacon-qr-code.

> **Why Laravel 13, not 11:** every Laravel 11 release carries unpatched security advisories (including a high-severity CRLF injection in the `email` rule and signed-URL path confusion), and 11.x no longer receives security fixes. The project owner chose Laravel 13 + Livewire 3. The architecture is otherwise exactly as specified.

---

## Quick start (development)

Requirements: PHP 8.3+ (with `pdo_sqlite`/`pdo_mysql`, `gd`, `intl`, `mbstring`, `zip`), Composer 2, Node 20+.

```bash
cd kbi
composer install
cp .env.example .env            # then for local dev set: APP_ENV=local, APP_DEBUG=true,
                                #   DB_CONNECTION=sqlite, CACHE_STORE=database, QUEUE_CONNECTION=database,
                                #   BROADCAST_CONNECTION=log, SESSION_SECURE_COOKIE=false, APP_URL=http://127.0.0.1:8000
php artisan key:generate
touch database/database.sqlite
php artisan migrate --seed      # reference data + the demo café (never in production)
php artisan storage:link
php artisan kbi:create-admin you@example.com   # platform admin; password is prompted or generated once
npm install && npm run build
php artisan serve               # http://127.0.0.1:8000  (APP_URL must match, or uploaded images won't load)
php artisan queue:work          # second terminal: notifications, broadcasts
```

Demo logins (development only; the password is `KBI_DEMO_PASSWORD`, defaulting to `demo-password-123`):

| Account | Role |
|---|---|
| `owner@demo.kbi.test` | Owner — **ហាងកាហ្វេ និងចាប់ហួយ សុខា** (Sokha Coffee & Chap Huoy), 2 branches, 3 weeks of history |
| `cashier@demo.kbi.test` | Cashier |
| `kitchen@demo.kbi.test` | Kitchen |
| `owner@mart.kbi.test` | Owner of a *different* business (Vicheka Mini Mart) — use it to check isolation |

Public menu: `/m/sokha-cafe` · Online store: `/store/sokha-cafe` · Table QR codes: *Tables → Print QR codes*.

## Tests

```bash
php artisan test        # 96 tests, 490 assertions — in-memory SQLite
# Same suite against MySQL 8:
DB_CONNECTION=mysql DB_HOST=… DB_DATABASE=kbi_test DB_USERNAME=… DB_PASSWORD=… APP_ENV=testing vendor/bin/phpunit
```

Both runs passed (96/96) on 2026-11-18 (SQLite, and MySQL 8.0.46).

| Suite | Covers |
|---|---|
| `Unit/MoneyTest` | Integer money, USD cents vs whole riel, conversion and rounding, Khmer digits, rate normalisation |
| `TenantIsolationTest` | Scenario 7: cross-business HTTP access (404), session tampering, global scope, cross-tenant writes blocked, Livewire actions with foreign ids, realtime channel auth, AI data isolation |
| `AuthorizationTest` | Role and module restrictions, direct Livewire action calls, discounts, permission overrides, branch restriction, per-request permission re-checks, admin/business boundary, owner-granted support access, suspended business |
| `OrderEngineTest` | Server-side pricing (browser prices ignored), modifier min/max, availability, idempotency, per-business order numbers, status transitions and history, stock deduction and reversal, negative-stock policy, online orders, foreign tables, unpublished menus, historical price snapshots |
| `FinanceTest` | Scenario 5: profit maths, **debt repayments never counted as revenue**, manual debts, riel payments with recorded rate, change vs revenue, pending KHQR/bank verification with unique references, immutable payments, refunds (full/partial, restock, COGS), riel expenses and voiding, cash drawer reconciliation, daily series, multi-branch comparison, missing-cost flag |
| `PublicMenuTest` | Scenarios 3–4: public and table menus, rotated or invalid QR tokens, unpublished preview, suspended shops, guest checkout to tracker, validation returned to cart, rate limiting, menu language |
| `AuthTest` | Scenario 1: registration to workspace and trial, validation, login/logout/throttle, suspended users, password reset (no enumeration), invitations (hashed token, branch assignment, single use, wrong account), plan team limits, owner role protected, language preference |
| `AiTest` | Scenario 6: offline Khmer answers from real data, "not recorded" instead of invented numbers, provider tool-calling with only own-business data, provider failure fallback, unknown tools refused, monthly quota, demo sees only sample data, demo rate limit |
| `AdminTest` | Scenario 8: plans configured in the database, support-role restrictions, suspend/reactivate with audit, plan assignment and invoice payment, CMS to public site, inquiries and honeypot, APK validation, activation and download count, `kbi:create-admin` with no default password |
| `CatalogAndPlanTest` | Scenario 2: products with variants, photo (re-encoded WebP) and opening stock, SKU uniqueness per business, archive vs delete, CSV export/import, weighted-average cost, branch transfers, append-only movements, plan limits, expired trial keeps data and exports |
| `PagesTest` | Every public page (EN and KM), every portal and admin screen and tab, receipt, QR SVG, CSV report, service-business modules, security headers |

---

## Architecture

```
app/
  Enums/OrderStatus.php            allowed transitions
  Events/, Listeners/              OrderPlaced/StatusChanged (broadcast after commit) → Telegram + in-app
  Http/Middleware/                 SetLocale, EnsureBusinessMember (tenant), EnsureBusinessPermission,
                                   EnsureCapability, EnsurePlatformAdmin, EnsureUserActive, SecurityHeaders
  Livewire/Site|Identity|Portal|Menu|Admin
  Models/                          TenantModel base (BelongsToBusiness global scope + write guard)
  Services/                        OrderService (single order engine), InventoryService, PaymentService,
                                   RefundService, DebtService, ExpenseService, CashSessionService,
                                   ReportService, ProductService, EntitlementService, SubscriptionService,
                                   InvitationService, BusinessRegistrar, LedgerService, AuditLogger,
                                   TelegramNotifier, ImageOptimizer
  Services/Ai/                     AssistantService, OpenAiCompatibleProvider, Tools (whitelist),
                                   LiveBusinessData, DemoBusinessData, OfflineResponder
  Support/                         Money, CurrentBusiness, Permissions, helpers
config/kbi.php                     currencies, roles → permissions, capabilities, entitlement keys
resources/css/app.css              design tokens (@theme) and component classes
```

**Data integrity rules** (enforced in code and covered by tests):
- **Money:** all amounts are stored as integer minor units (USD cents, whole riel) and converted with integer maths. Every payment, expense, purchase and order records the exchange rate it used.
- **Append-only history:** stock movements, the cash ledger, payments (amounts), refunds, debt payments, order status history and audit logs are never edited in place. Expenses are voided, never deleted.
- **Order lines snapshot names, prices, modifiers and costs**, so later edits never rewrite history.
- **Concurrency and duplicates:** orders use row locks for numbering and an idempotency key backed by a unique index. Stock levels are updated under a lock alongside a movement record.
- **Revenue recognition:** revenue is recognised when an order completes. Debt collections are cash inflow only, and purchases reach profit through COGS rather than as expenses.

**Tenant isolation** works at four layers:
1. Middleware verifies membership and binds the tenant, including on every Livewire update (persistent middleware).
2. A global scope filters every business-owned model, and writes for another business throw.
3. Each component re-checks its declared permission on every request; actions re-check permission and branch.
4. Public pages query by explicit `business_id`.

Platform admins see merchant *counts* only. Financial summaries require owner-granted, time-limited support access, and every view is audited.

**Design system:** Minimal / Swiss direction (from the UI/UX Pro Max design-system pass) on the KBI palette:
- **Colours:** `#171A18` ink, `#858C87` gray, `#F3F5F3` mist, `#A9D2B4` / `#DCEBDD` greens, plus a derived `#5F6661` for accessible secondary text (about 6:1 contrast on white).
- **Fonts:** Plus Jakarta Sans and Kantumruy Pro, self-hosted as unicode-range woff2.
- **Colour carries meaning only:** green means money in, red means loss, orange means low stock.
- **Motion:** CSS and Alpine only, with no animation library; `prefers-reduced-motion` is respected.

See [`docs/OPERATIONS.md`](docs/OPERATIONS.md) for deployment, backups and the security checklist, and [`docs/INTEGRATIONS.md`](docs/INTEGRATIONS.md) for AI, payments, Telegram, mail, storage and realtime.

---

## Implementation report

**Built and working (verified by tests and in the browser):**
- **All four experiences.** The browser walkthrough covered desktop and a 390px phone for the homepage, login, dashboard (EN and KM), kitchen display, and the QR table menu through order and tracker.
- **One order engine** for POS, QR table and online orders.
- **Inventory:** branches, purchases, transfers and adjustments.
- **Money:** expenses with private receipts, debt book with Khmer/English reminders, cash drawer, and reports with CSV export.
- **Business setup:** digital menu with modifier groups, table QR codes (rotatable) with print sheet, team invitations with roles, branch scoping and per-member permission overrides.
- **Platform:** subscriptions and entitlements, platform admin with plans, CMS, inbox, APK releases, AI settings and audit.
- **AI:** business assistant and public demo.
- **Language and seed data:** Khmer/English throughout the customer and core owner flows; demo data generated through the real services.

**Integrations that need credentials:** see `docs/INTEGRATIONS.md`.

| Integration | Status |
|---|---|
| Groq / AI | Ready; needs `GROQ_API_KEY` and `GROQ_MODEL`. Until then, built-in offline analysis answers from real data. |
| Telegram | Ready per business (bot token and chat id in Settings). |
| Mail | Needs SMTP for invitations and password resets. |
| Reverb | Optional; polling covers it when it isn't running. |
| KHQR / Bakong and ABA PayWay | Configuration screens and *pending → manually verified* payment flow are built. Automatic provider verification (webhooks/API) is **not** implemented and needs authorised merchant credentials and the provider's spec. |

**Known limitations (honest list):**
1. **No automatic digital-payment confirmation.** There is no PayWay or Bakong webhook. KHQR/PayWay payments stay *pending* until staff verify them with a bank reference, and KBI does not generate dynamic KHQR codes.
2. **Exports are CSV only** (UTF-8 BOM, which opens in Excel); there is no native `.xlsx`.
3. **One photo per product**; there is no `product_images` gallery.
4. **Purchases are recorded on receipt**; there is no draft purchase-order approval flow.
5. **Appointments are basic** (book, complete, no-show, cancel). There is no online self-booking or clash detection.
6. **Khmer coverage is partial.** About 500 UI strings are translated (customer menu and tracker, navigation, dashboard, POS, orders, kitchen, inventory, debts, expenses, reports, auth, homepage). The platform-admin portal is English-only, and any untranslated string falls back to English.
7. **Platform subscription payments are recorded manually** by an admin (with a reference); there is no online billing.
8. **The Reverb websocket path isn't covered by automated tests.** The events and channel authorisation are tested, and the polling fallback was checked in the browser.
9. **The Groq integration was tested against mocked HTTP responses**, not the live API; verify the model from Admin → AI after configuring.
10. **No Lighthouse or automated accessibility audit was run.** The UI follows the checklist (labels, focus rings, 44px targets, contrast, reduced motion, live regions), but only a subset of screens was reviewed visually.
