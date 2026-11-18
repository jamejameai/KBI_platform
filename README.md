# ANGKOR Business

**Digital Business Intelligence — an AI assistant for small businesses in Cambodia.**
Khmer-first, offline-first Flutter app (iOS + Android) that helps a shop owner
control their business without accounting knowledge.

> "ថ្ងៃនេះលក់បាន 250 ដុល្លារ ចំណាយ 80 ដុល្លារ។" → recorded as a $250 sale and an $80 expense; the dashboard updates.
> "ខែនេះខ្ញុំចំណេញប៉ុន្មាន?" → answered from the owner's real records.

## Features (v1)

| Area | What it does |
|---|---|
| Record (voice / text) | Speak or type in Khmer or English. Understands លក់ / ចំណាយ / ទិញ, $, ដុល្លារ, រៀល, ៛, ពាន់, ម៉ឺន, Khmer digits. Always shows "We understood…" for confirmation before saving. |
| Record (form) | Sale / expense, $ or ៛, date, note, receipt photo (camera or gallery). |
| Profit & loss | Today, this month, last-7-days chart. Profit = sales − expenses (cash basis). |
| AI Assistant | Answers about profit, sales, expenses, best sellers, stock, debts, suppliers and gives advice — calculated only from your records, never invented. Replies in the language you ask in. |
| Stock | Products, low-stock alerts, Sell (lowers stock + records sale), Restock (adds stock + optional expense). |
| Debts | Customers who buy on credit, history, payments (cannot exceed the debt), optional "count as sale". |
| Suppliers | Contacts with one-tap call. |
| Daily report | Shareable to Telegram (or copied). |
| AI recommendations | Low stock, debts, high expenses, loss, profit trend, best seller. |
| Plans | Proposed pricing: Free / $3 / $5 / $10 — beta, everything unlocked, no payments. |

All data is saved on the phone (SharedPreferences key `angkor_business_v1`).
Money is stored as integer US cents; riel is converted once, at the rate set in
More → Exchange rate (default 4,000៛ = $1).

## Run

```bash
flutter pub get
flutter run                 # on a connected phone or simulator
flutter test                # unit + widget tests
flutter analyze
# Optional: render all screens (Khmer + English) to build/screenshots/
flutter test test/screenshots_test.dart --dart-define=SCREENSHOTS=true
```

## Docker Development (Backend + Python AI Studio)

When opening Docker for developing the app, the entire local development stack —
including the **Python AI Studio (`kbi-ai`)** for Stock product photo cleanup,
the **KBI API & Web Menu (`kbi-api`)**, **MySQL (`angkor-mysql`)**, and **phpMyAdmin (`angkor-pma`)** —
runs automatically:

```bash
# Start all development services with one command:
./start.sh
# or:
docker compose up -d --build
```

Services exposed:
- **Python AI Studio:** `http://localhost:8765` (Health: `http://localhost:8765/health`)
- **KBI API & Web Menu:** `http://localhost:4000` (Health: `http://localhost:4000/health`)
- **phpMyAdmin:** `http://localhost:8082` (User: `angkor`, Pass: `angkor_dev_pass`)
- **MySQL Database:** `localhost:3308` (Database: `kbi_menu`)

To run the Flutter app against the local Docker backend & AI Studio:
```bash
# Simulator / same Mac:
flutter run --dart-define=KBI_API_URL=http://localhost:4000
# Real phone on the same Wi-Fi: use the Mac's LAN address (NOT localhost), e.g.
flutter run --dart-define=KBI_API_URL=http://192.168.1.51:4000 \
            --dart-define=KBI_MENU_WEB_URL=http://192.168.1.51:4000
```

Sign-in (More → Menu & orders → Settings → Online ordering): the Docker stack
runs with `KBI_DEV_OTP=1`, so tapping **Send code** fills the 6-digit code in for
you. Set `KBI_DEV_OTP=0` on any public server; the code then only appears in
`docker logs kbi-api`.

## Code map

```
lib/
  main.dart, app.dart          entry: splash → onboarding → tabs
  app_scope.dart               store + strings available to every screen
  core/theme/angkor_theme.dart original ANGKOR colors & typography
  core/i18n/strings.dart       all Khmer / English text
  core/money.dart              integer money maths & formatting
  core/services/               voice input, receipt photos
  core/widgets/common.dart     logo, cards, fields, tiles
  data/models.dart, store.dart data + offline persistence
  logic/record_parser.dart     Khmer/English sentence → sales/expenses
  logic/insights.dart          P&L, best sellers, low stock, recommendations
  logic/assistant.dart         question answering from records
  features/                    home, records, record, assistant, stock, debts, more
```

## Notes / next upgrades

- **Voice:** uses the phone's speech recognition. Khmer (km-KH) works on most
  Android phones with Google speech; where Khmer is missing the app says so and
  falls back to English (the Khmer keyboard microphone also works).
- **Receipts:** photos are stored as proof; amounts are typed. Automatic receipt
  reading (OCR) is a planned upgrade.
- **Assistant:** rule-based and offline today, so answers are always exact. It is
  structured so a cloud LLM can be added later using the same computed facts.
- The previous delivery super-app is archived at `../super-app-backup-2026-11-17/`.
