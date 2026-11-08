-- ============================================================================
-- CAMBODIA SUPER APP — DELIVERY MVP: PILOT SEED DATA
-- File: supabase/seed.sql
-- Real Phnom Penh pilot data with dual Khmer & English names, KHR & USD pricing.
-- ============================================================================

-- 1. App Settings
INSERT INTO app_settings (key, value, description) VALUES
('exchange_rate_usd_khr', '{"rate": 4000}', 'Fixed exchange rate for display estimation'),
('platform_commission', '{"percentage": 0.0, "fixed_fee": 0}', 'Zero-commission pilot policy'),
('delivery_pricing', '{"base_fee_khr": 3000, "base_fee_usd": 0.75, "per_km_khr": 1000, "per_km_usd": 0.25}', 'Standard motorcycle delivery fee in Phnom Penh')
ON CONFLICT (key) DO NOTHING;

-- 2. Delivery Zones (Phnom Penh)
INSERT INTO delivery_zones (id, name_km, name_en, center_latitude, center_longitude, radius_km, base_fee_khr, base_fee_usd, fee_per_km_khr, fee_per_km_usd) VALUES
('d1111111-1111-1111-1111-111111111111', 'តំបន់បឹងកេងកង និងចម្ការមន', 'BKK1 & Chamkarmon Zone', 11.5504, 104.9282, 5.0, 3000, 0.75, 1000, 0.25),
('d2222222-2222-2222-2222-222222222222', 'តំបន់ទួលគោក', 'Toul Kork Zone', 11.5724, 104.8987, 5.0, 3000, 0.75, 1000, 0.25),
('d3333333-3333-3333-3333-333333333333', 'តំបន់ដូនពេញ និងមាត់ទន្លេ', 'Daun Penh & Riverside Zone', 11.5684, 104.9312, 4.0, 3000, 0.75, 1000, 0.25)
ON CONFLICT (id) DO NOTHING;

-- 3. Categories
INSERT INTO categories (id, name_km, name_en, slug, icon_url, display_order) VALUES
('c1111111-1111-1111-1111-111111111111', 'អាហារ និងគុយទាវ', 'Food & Noodles', 'food', 'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=120', 1),
('c2222222-2222-2222-2222-222222222222', 'កាហ្វេ និងភេសជ្ជៈ', 'Coffee & Drinks', 'coffee-drinks', 'https://images.unsplash.com/photo-1509042239860-f550ce710b93?w=120', 2),
('c3333333-3333-3333-3333-333333333333', 'ផ្សារទំនិញ និងបន្លែបង្ការ', 'Mart & Fresh Groceries', 'mart-groceries', 'https://images.unsplash.com/photo-1542838132-92c53300491e?w=120', 3),
('c4444444-4444-4444-4444-444444444444', 'ឱសថស្ថាន និងសុខភាព', 'Pharmacy & Health', 'pharmacy', 'https://images.unsplash.com/photo-1584308666744-24d5c474f2ae?w=120', 4)
ON CONFLICT (id) DO NOTHING;

-- Note: In production Supabase, merchants and drivers link to profiles created via auth.users.
-- The seed data below provides mock records for development and testing.

