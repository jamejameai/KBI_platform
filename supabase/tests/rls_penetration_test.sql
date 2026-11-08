-- ============================================================================
-- CAMBODIA SUPER APP — AUTOMATED RLS SECURITY PENETRATION TEST
-- File: supabase/tests/rls_penetration_test.sql
-- Description: Tests multi-tenant isolation, cross-customer protection,
-- and driver document privacy.
-- ============================================================================

BEGIN;

-- Setup test users
DO $$
DECLARE
    v_cust_1 UUID := '11111111-aaaa-bbbb-cccc-111111111111';
    v_cust_2 UUID := '22222222-aaaa-bbbb-cccc-222222222222';
    v_merch_owner_1 UUID := '33333333-aaaa-bbbb-cccc-333333333333';
    v_merch_owner_2 UUID := '44444444-aaaa-bbbb-cccc-444444444444';
    v_driver_1 UUID := '55555555-aaaa-bbbb-cccc-555555555555';
    v_driver_2 UUID := '66666666-aaaa-bbbb-cccc-666666666666';
    v_merchant_1 UUID := '77777777-aaaa-bbbb-cccc-777777777777';
    v_merchant_2 UUID := '88888888-aaaa-bbbb-cccc-888888888888';
    v_order_1 UUID := '99999999-aaaa-bbbb-cccc-999999999999';
    v_count INT;
BEGIN
    RAISE NOTICE '=== STARTING RLS PENETRATION TEST ===';

    -- Mock auth.users and profiles
    INSERT INTO profiles (id, phone, full_name, preferred_language) VALUES
    (v_cust_1, '+85512111111', 'Customer One', 'km'),
    (v_cust_2, '+85512222222', 'Customer Two', 'km'),
    (v_merch_owner_1, '+85512333333', 'Merchant One Owner', 'km'),
    (v_merch_owner_2, '+85512444444', 'Merchant Two Owner', 'km'),
    (v_driver_1, '+85512555555', 'Driver One', 'km'),
    (v_driver_2, '+85512666666', 'Driver Two', 'km')
    ON CONFLICT (id) DO NOTHING;

    -- Roles
    INSERT INTO user_roles (user_id, role) VALUES
    (v_cust_1, 'customer'),
    (v_cust_2, 'customer'),
    (v_merch_owner_1, 'merchant_owner'),
    (v_merch_owner_2, 'merchant_owner'),
    (v_driver_1, 'driver'),
    (v_driver_2, 'driver')
    ON CONFLICT (user_id, role) DO NOTHING;

    -- Merchants
    INSERT INTO merchants (id, owner_id, name_km, name_en, phone, status, is_open) VALUES
    (v_merchant_1, v_merch_owner_1, 'ហាង មួយ', 'Shop One', '+85512333333', 'active', true),
    (v_merchant_2, v_merch_owner_2, 'ហាង ពីរ', 'Shop Two', '+85512444444', 'active', true)
    ON CONFLICT (id) DO NOTHING;

    -- Customer Addresses
    INSERT INTO customer_addresses (customer_id, label, recipient_name, recipient_phone, address_line, latitude, longitude) VALUES
    (v_cust_1, 'Home', 'Customer One', '+85512111111', 'Street 310, BKK1', 11.5504, 104.9282),
    (v_cust_2, 'Condo', 'Customer Two', '+85512222222', 'Toul Kork', 11.5724, 104.8987);

    -- Driver Documents
    INSERT INTO drivers (id, vehicle_type, plate_number, status, availability) VALUES
    (v_driver_1, 'motorcycle', '1PP-1111', 'approved', 'online'),
    (v_driver_2, 'motorcycle', '1PP-2222', 'approved', 'online')
    ON CONFLICT (id) DO NOTHING;

    INSERT INTO driver_documents (driver_id, document_type, file_path) VALUES
    (v_driver_1, 'national_id', 'private/driver_1_nid.jpg'),
    (v_driver_2, 'national_id', 'private/driver_2_nid.jpg');

    -- TEST 1: Customer One should only see Customer One's address under RLS
    PERFORM set_config('request.jwt.claim.sub', v_cust_1::text, true);
    SELECT COUNT(*) INTO v_count FROM customer_addresses;
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 1 FAILED: Customer 1 saw % addresses instead of 1', v_count;
    END IF;
    RAISE NOTICE '✅ TEST 1 PASSED: Customer address isolation verified.';

    -- TEST 2: Driver One should only see Driver One's private documents
    PERFORM set_config('request.jwt.claim.sub', v_driver_1::text, true);
    SELECT COUNT(*) INTO v_count FROM driver_documents;
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 2 FAILED: Driver 1 saw % documents instead of 1', v_count;
    END IF;
    RAISE NOTICE '✅ TEST 2 PASSED: Driver document privacy verified.';

    -- TEST 3: Merchant Two should not be able to update Merchant One's store
    PERFORM set_config('request.jwt.claim.sub', v_merch_owner_2::text, true);
    UPDATE merchants SET name_km = 'HACKED' WHERE id = v_merchant_1;
    SELECT name_km INTO v_merchant_1 FROM merchants WHERE id = v_merchant_1;
    IF v_merchant_1 = 'HACKED' THEN
        RAISE EXCEPTION 'TEST 3 FAILED: Merchant 2 was able to update Merchant 1 store!';
    END IF;
    RAISE NOTICE '✅ TEST 3 PASSED: Merchant tenant isolation verified.';

    RAISE NOTICE '=== ALL RLS PENETRATION TESTS PASSED SUCCESSFULLY ===';
END $$;

ROLLBACK;

