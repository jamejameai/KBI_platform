# Pilot Launch Checklist — Cambodia Super App

Before launching the delivery pilot in Phnom Penh (BKK1 & Chamkarmon cluster), verify all checklist items below:

## 1. Legal & Commercial Compliance
- [ ] Confirmed $0 commission policy: merchants pay 0% fees, drivers pay 0% fees.
- [ ] Cash-on-delivery & direct Bakong KHQR peer transfer verified (platform does not hold funds).
- [ ] Merchant terms of service and driver safety guidelines finalized.

## 2. Infrastructure & Security
- [ ] All 23 tables have Row Level Security (RLS) enabled.
- [ ] Verified that a merchant cannot view another merchant's private orders or financial totals.
- [ ] Verified that driver verification documents (National ID, License) are private and readable only by the driver and admin.
- [ ] Service role key and private secrets are **not** present in client web or mobile bundles.
- [ ] Database backups configured in Supabase.

## 3. Localization & Usability
- [ ] Tested Khmer font rendering (Kantumruy Pro and Battambang) on physical Android and iOS devices.
- [ ] Verified line-height (1.5 multiplier) prevents vertical vowel clipping.
- [ ] Tested instant switching between Khmer and English.
- [ ] Tested Driver App outdoors under bright sunlight (verified high-contrast large buttons).

## 4. End-to-End Workflow Verification
- [ ] Customer places order -> Merchant receives audible alert within 2 seconds.
- [ ] Merchant accepts order -> Admin dispatch queue receives job.
- [ ] Driver accepts job -> Receives pickup shop address and customer drop-off location.
- [ ] Driver confirms pickup -> Customer receives real-time progress update.
- [ ] Driver completes delivery -> Cash collection amount accurately verified.
- [ ] Event history recorded in `order_status_history` and `delivery_status_history`.

