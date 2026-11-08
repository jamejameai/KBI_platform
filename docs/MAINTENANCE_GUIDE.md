# Technical Maintenance Guide — Cambodia Super App

A pragmatic runbook for the two founders to operate, monitor, and scale the platform.

---

## 1. Daily Operations & Monitoring
- **Admin Dispatch Board:** Access `apps/admin_portal` daily to verify open delivery jobs and monitor online driver density.
- **Audit Logs:** Check `admin_audit_logs` weekly for unauthorized privilege escalations or system overrides.
- **Support Tickets:** Review `support_tickets` table for unresolved customer or merchant issues.

---

## 2. Managing Exchange Rates & Pricing
When market exchange rates fluctuate, update the rate in `app_settings` via SQL or the Admin Portal:
```sql
UPDATE app_settings 
SET value = '{"rate": 4050}', updated_at = NOW()
WHERE key = 'exchange_rate_usd_khr';
```

---

## 3. Onboarding Pilot Merchants
1. Merchant submits registration on `apps/merchant_portal`.
2. Founder 2 (Ops) contacts merchant, verifies location on Google Maps/OSM, and sets status:
```sql
UPDATE merchants 
SET status = 'active', is_open = true 
WHERE id = '<merchant-uuid>';
```

---

## 4. Onboarding & Verifying Drivers
1. Driver registers on `apps/driver_app` and uploads documents.
2. Founder 2 checks driver document legitimacy in `driver_documents`.
3. Approve driver account:
```sql
UPDATE drivers 
SET status = 'approved', availability = 'online' 
WHERE id = '<driver-uuid>';
```

