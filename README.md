# 🇰🇭 Cambodia Super App — Delivery MVP

> **Production-Minded, Khmer-First Super App Platform for Cambodia**  
> Starting with Food & Everyday Item Delivery in Phnom Penh. Built for two founders with \$0 platform commission and extreme budget efficiency.

---

## Architecture Overview

```
super-app/
├── apps/
│   ├── customer_app/       # Flutter (iOS & Android) — Khmer-first customer ordering
│   ├── driver_app/         # Flutter (iOS & Android) — Large-format driver experience
│   ├── merchant_portal/    # React + TypeScript + Vite + Tailwind — Order inbox & menu
│   └── admin_portal/       # React + TypeScript + Vite + Tailwind — Central dispatch & verification
├── packages/
│   └── core_contracts/     # Shared domain models, state machines & currency utilities
├── supabase/
│   ├── migrations/         # 23 PostgreSQL tables, strict RLS & transactional RPCs
│   ├── seed.sql            # Phnom Penh pilot categories, shops & prices
│   └── config.toml         # Local emulator configuration
├── docs/                   # PRD, API spec, deployment guide, launch checklist, maintenance
├── .env.example
├── pnpm-workspace.yaml
└── README.md
```

---

## Key Business & Technical Rules
1. **$0 Commission Policy**: Merchants pay 0%, drivers pay 0%. Platform does not custody or escrow user funds.
2. **Direct Peer-to-Peer Payments**: Cash on Delivery and Direct Bakong KHQR peer transfer.
3. **Dual Currency Representation**: All prices displayed and recorded in Cambodian Riel (៛ KHR) and US Dollar ($ USD).
4. **Khmer-First Typography**: Kantumruy Pro & Battambang Google Fonts with 1.5 line-height multiplier.
5. **Server-Side Price Snapshotting**: Order items store immutable prices calculated at checkout by PostgreSQL RPC (`create_order_secure`).

---

## Local Development Quickstart

### Prerequisites
- Flutter SDK `3.47+` & Dart SDK `3.13+`
- Node.js `v20+` or `v24+` with `pnpm`
- Supabase CLI

### 1. Database & Backend
```bash
# Start local Supabase container (requires Docker)
supabase start

# Or apply migrations directly to a remote Supabase project
supabase db push
```

### 2. Customer Mobile App (Flutter)
```bash
cd apps/customer_app
flutter pub get
flutter run
```

### 3. Driver Mobile App (Flutter)
```bash
cd apps/driver_app
flutter pub get
flutter run
```

### 4. Merchant Management Portal (React)
```bash
cd apps/merchant_portal
pnpm install
pnpm dev
# Opens at http://localhost:5173
```

### 5. Super Admin Dispatch Portal (React)
```bash
cd apps/admin_portal
pnpm install
pnpm dev
# Opens at http://localhost:5174
```

---

## Automated Test Verification

Run all unit and widget tests:
```bash
# Customer Mobile App tests
cd apps/customer_app && flutter test

# Driver Mobile App tests
cd apps/driver_app && flutter test

# Core Contracts build
cd packages/core_contracts && pnpm build

# Web portals build verification
cd apps/merchant_portal && pnpm build
cd apps/admin_portal && pnpm build
```

---

## Documentation Index
- [Master Architecture & Roadmap](file:///Users/macbook/.gemini/antigravity/brain/d10341a0-e6f0-48cd-a8dd-e1698f68ebfd/cambodia_super_app_architecture_and_roadmap.md)
- [Interactive UI/UX Prototype](file:///Users/macbook/.gemini/antigravity/brain/d10341a0-e6f0-48cd-a8dd-e1698f68ebfd/cambodia_super_app_ui_preview.html)
- [Product Requirements Document (PRD)](file:///Users/macbook/super-app/docs/PRD.md)
- [API & RPC Specification](file:///Users/macbook/super-app/docs/API_AND_RPC_SPEC.md)
- [Deployment Guide](file:///Users/macbook/super-app/docs/DEPLOYMENT.md)
- [Pilot Launch Checklist](file:///Users/macbook/super-app/docs/PILOT_LAUNCH_CHECKLIST.md)
- [Technical Maintenance Guide](file:///Users/macbook/super-app/docs/MAINTENANCE_GUIDE.md)

