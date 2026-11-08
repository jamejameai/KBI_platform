-- ============================================================================
-- CAMBODIA SUPER APP — DELIVERY MVP: TRUSTED ORDER & DISPATCH FUNCTIONS
-- Migration: 20260101000003_secure_order_functions.sql
-- Description: Server-side order validation, price snapshotting, atomic transitions.
-- Never trusts client-calculated totals. Strictly enforces $0 platform commission.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. SECURE ORDER CREATION FUNCTION
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION create_order_secure(
    p_merchant_id UUID,
    p_delivery_address JSONB,
    p_items JSONB,
    p_customer_notes TEXT DEFAULT NULL,
    p_payment_method payment_method DEFAULT 'cash_on_delivery',
    p_currency currency_code DEFAULT 'KHR'
)
RETURNS JSONB AS $$
DECLARE
    v_customer_id UUID;
    v_merchant RECORD;
    v_order_id UUID;
    v_order_number VARCHAR(32);
    v_delivery_zone_id UUID;
    v_items_subtotal_khr BIGINT := 0;
    v_items_subtotal_usd NUMERIC(10, 2) := 0.00;
    v_delivery_fee_khr BIGINT := 3000; -- Base 3,000 KHR (~$0.75)
    v_delivery_fee_usd NUMERIC(10, 2) := 0.75;
    v_total_amount_khr BIGINT;
    v_total_amount_usd NUMERIC(10, 2);
    v_item JSONB;
    v_product RECORD;
    v_qty INT;
    v_item_total_khr BIGINT;
    v_item_total_usd NUMERIC(10, 2);
    v_pickup_loc RECORD;
    v_recipient_name VARCHAR(128);
    v_recipient_phone VARCHAR(32);
    v_addr_line TEXT;
    v_dest_lat DOUBLE PRECISION;
    v_dest_lng DOUBLE PRECISION;
    v_instructions TEXT;
BEGIN
    -- Verify authenticated user
    v_customer_id := auth.uid();
    IF v_customer_id IS NULL THEN
        RAISE EXCEPTION 'Authentication required to create an order.';
    END IF;

    -- Verify merchant existence and status
    SELECT id, name_km, name_en, status, is_open
    INTO v_merchant
    FROM merchants
    WHERE id = p_merchant_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Merchant not found.';
    END IF;

    IF v_merchant.status != 'active' THEN
        RAISE EXCEPTION 'Merchant is not active.';
    END IF;

    IF NOT v_merchant.is_open THEN
        RAISE EXCEPTION 'Merchant is currently closed.';
    END IF;

    -- Extract delivery address fields
    v_recipient_name := COALESCE(p_delivery_address->>'recipient_name', 'Customer');
    v_recipient_phone := COALESCE(p_delivery_address->>'recipient_phone', '');
    v_addr_line := COALESCE(p_delivery_address->>'address_line', '');
    v_dest_lat := (p_delivery_address->>'latitude')::DOUBLE PRECISION;
    v_dest_lng := (p_delivery_address->>'longitude')::DOUBLE PRECISION;
    v_instructions := p_delivery_address->>'delivery_instructions';

    IF v_recipient_phone = '' OR v_addr_line = '' OR v_dest_lat IS NULL OR v_dest_lng IS NULL THEN
        RAISE EXCEPTION 'Invalid delivery address details.';
    END IF;

    IF jsonb_array_length(p_items) = 0 THEN
        RAISE EXCEPTION 'Order cart cannot be empty.';
    END IF;

    -- Get merchant primary pickup location
    SELECT latitude, longitude, address_line_km
    INTO v_pickup_loc
    FROM merchant_locations
    WHERE merchant_id = p_merchant_id AND is_primary = true
    LIMIT 1;

    -- Fallback location if not found
    IF NOT FOUND THEN
        SELECT latitude, longitude, address_line_km
        INTO v_pickup_loc
        FROM merchant_locations
        WHERE merchant_id = p_merchant_id
        LIMIT 1;
    END IF;

    -- Generate Unique Order Number: ORD-YYYYMMDD-XXXX
    v_order_number := 'ORD-' || TO_CHAR(NOW(), 'YYYYMMDD') || '-' || LPAD(FLOOR(RANDOM() * 10000)::TEXT, 4, '0');

    -- Insert Draft Order
    INSERT INTO orders (
        order_number,
        customer_id,
        merchant_id,
        order_status,
        payment_method,
        settlement_currency,
        items_subtotal_khr,
        items_subtotal_usd,
        delivery_fee_khr,
        delivery_fee_usd,
        total_amount_khr,
        total_amount_usd,
        platform_fee_khr,
        platform_fee_usd,
        recipient_name,
        recipient_phone,
        delivery_address_line,
        delivery_latitude,
        delivery_longitude,
        delivery_instructions,
        customer_notes
    ) VALUES (
        v_order_number,
        v_customer_id,
        p_merchant_id,
        'pending_merchant',
        p_payment_method,
        p_currency,
        0, 0, 0, 0, 0, 0, 0, 0,
        v_recipient_name,
        v_recipient_phone,
        v_addr_line,
        v_dest_lat,
        v_dest_lng,
        v_instructions,
        p_customer_notes
    ) RETURNING id INTO v_order_id;

    -- Snapshot Catalog Items & calculate subtotals server-side
    FOR v_item IN SELECT * FROM jsonb_array_elements(p_items)
    LOOP
        v_qty := (v_item->>'quantity')::INT;
        IF v_qty <= 0 THEN
            RAISE EXCEPTION 'Invalid product quantity.';
        END IF;

        SELECT id, name_km, name_en, price_khr, price_usd, is_available
        INTO v_product
        FROM products
        WHERE id = (v_item->>'product_id')::UUID AND merchant_id = p_merchant_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Product % is not available in this shop.', (v_item->>'product_id');
        END IF;

        IF NOT v_product.is_available THEN
            RAISE EXCEPTION 'Product "%" is currently sold out.', v_product.name_km;
        END IF;

        v_item_total_khr := v_product.price_khr * v_qty;
        v_item_total_usd := v_product.price_usd * v_qty;

        v_items_subtotal_khr := v_items_subtotal_khr + v_item_total_khr;
        v_items_subtotal_usd := v_items_subtotal_usd + v_item_total_usd;

        INSERT INTO order_items (
            order_id,
            product_id,
            product_name_km,
            product_name_en,
            quantity,
            unit_price_khr,
            unit_price_usd,
            total_price_khr,
            total_price_usd,
            special_instructions
        ) VALUES (
            v_order_id,
            v_product.id,
            v_product.name_km,
            v_product.name_en,
            v_qty,
            v_product.price_khr,
            v_product.price_usd,
            v_item_total_khr,
            v_item_total_usd,
            v_item->>'special_instructions'
        );
    END LOOP;

    -- Calculate Totals (Platform fee is strictly 0%)
    v_total_amount_khr := v_items_subtotal_khr + v_delivery_fee_khr;
    v_total_amount_usd := v_items_subtotal_usd + v_delivery_fee_usd;

    -- Update Order with verified totals
    UPDATE orders
    SET items_subtotal_khr = v_items_subtotal_khr,
        items_subtotal_usd = v_items_subtotal_usd,
        delivery_fee_khr = v_delivery_fee_khr,
        delivery_fee_usd = v_delivery_fee_usd,
        total_amount_khr = v_total_amount_khr,
        total_amount_usd = v_total_amount_usd,
        platform_fee_khr = 0,
        platform_fee_usd = 0.00
    WHERE id = v_order_id;

    -- Create Delivery Job record
    INSERT INTO delivery_jobs (
        order_id,
        delivery_status,
        pickup_latitude,
        pickup_longitude,
        pickup_address,
        dropoff_latitude,
        dropoff_longitude,
        dropoff_address,
        driver_fee_khr,
        driver_fee_usd
    ) VALUES (
        v_order_id,
        'unassigned',
        COALESCE(v_pickup_loc.latitude, 11.5564),
        COALESCE(v_pickup_loc.longitude, 104.9282),
        COALESCE(v_pickup_loc.address_line_km, 'Phnom Penh'),
        v_dest_lat,
        v_dest_lng,
        v_addr_line,
        v_delivery_fee_khr,
        v_delivery_fee_usd
    );

    -- Log to Order Status History
    INSERT INTO order_status_history (
        order_id,
        previous_status,
        new_status,
        changed_by,
        notes
    ) VALUES (
        v_order_id,
        NULL,
        'pending_merchant',
        v_customer_id,
        'Order submitted by customer'
    );

    -- Send notification to merchant owner
    INSERT INTO notifications (
        recipient_id,
        title_km,
        title_en,
        body_km,
        body_en,
        payload
    )
    SELECT
        m.owner_id,
        'ការកុម្ម៉ង់ថ្មី #' || v_order_number,
        'New Order #' || v_order_number,
        'អ្នកមានការកុម្ម៉ង់ថ្មីចំនួន ' || v_total_amount_khr || ' ៛ ($' || v_total_amount_usd || ')។ សូមពិនិត្យនិងទទួលយក។',
        'You have received a new order for $' || v_total_amount_usd || '. Please accept or reject.',
        jsonb_build_object('order_id', v_order_id, 'order_number', v_order_number)
    FROM merchants m
    WHERE m.id = p_merchant_id;

    RETURN jsonb_build_object(
        'success', true,
        'order_id', v_order_id,
        'order_number', v_order_number,
        'items_subtotal_khr', v_items_subtotal_khr,
        'items_subtotal_usd', v_items_subtotal_usd,
        'delivery_fee_khr', v_delivery_fee_khr,
        'delivery_fee_usd', v_delivery_fee_usd,
        'total_amount_khr', v_total_amount_khr,
        'total_amount_usd', v_total_amount_usd
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ----------------------------------------------------------------------------
-- 2. MERCHANT RESPOND ORDER (ACCEPT / REJECT)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION merchant_respond_order(
    p_order_id UUID,
    p_action VARCHAR, -- 'accept' or 'reject'
    p_rejection_reason TEXT DEFAULT NULL
)
RETURNS JSONB AS $$
DECLARE
    v_user_id UUID := auth.uid();
    v_order RECORD;
    v_new_status order_status;
BEGIN
    SELECT * INTO v_order FROM orders WHERE id = p_order_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Order not found.';
    END IF;

    -- Verify caller is merchant member or super admin
    IF NOT (auth_is_merchant_member(v_order.merchant_id) OR auth_is_super_admin()) THEN
        RAISE EXCEPTION 'Unauthorized: only merchant staff or admins can update this order.';
    END IF;

    IF v_order.order_status != 'pending_merchant' THEN
        RAISE EXCEPTION 'Order is no longer in pending status (Current: %).', v_order.order_status;
    END IF;

    IF p_action = 'accept' THEN
        v_new_status := 'preparing';
        UPDATE orders
        SET order_status = v_new_status
        WHERE id = p_order_id;

        -- Update delivery job to ready for dispatch
        UPDATE delivery_jobs
        SET delivery_status = 'offer_sent',
            dispatched_at = NOW()
        WHERE order_id = p_order_id;

    ELSIF p_action = 'reject' THEN
        v_new_status := 'rejected_by_merchant';
        UPDATE orders
        SET order_status = v_new_status,
            rejection_reason = p_rejection_reason
        WHERE id = p_order_id;

        UPDATE delivery_jobs
        SET delivery_status = 'cancelled',
            cancellation_reason = p_rejection_reason
        WHERE order_id = p_order_id;
    ELSE
        RAISE EXCEPTION 'Invalid action: must be "accept" or "reject".';
    END IF;

    -- Log status history
    INSERT INTO order_status_history (
        order_id,
        previous_status,
        new_status,
        changed_by,
        notes
    ) VALUES (
        p_order_id,
        v_order.order_status,
        v_new_status,
        v_user_id,
        COALESCE(p_rejection_reason, 'Merchant ' || p_action || 'ed order')
    );

    -- Notify Customer
    INSERT INTO notifications (
        recipient_id,
        title_km,
        title_en,
        body_km,
        body_en,
        payload
    ) VALUES (
        v_order.customer_id,
        CASE WHEN p_action = 'accept' THEN 'ហាងបានយល់ព្រមទទួលការកុម្ម៉ង់' ELSE 'ហាងបានបដិសេធការកុម្ម៉ង់' END,
        CASE WHEN p_action = 'accept' THEN 'Order Accepted' ELSE 'Order Rejected' END,
        CASE WHEN p_action = 'accept' THEN 'ហាងកំពុងរៀបចំទំនិញរបស់អ្នក' ELSE 'សូមអភ័យទោស ហាងមិនអាចទទួលការកុម្ម៉ង់នេះបានទេ: ' || COALESCE(p_rejection_reason, '') END,
        CASE WHEN p_action = 'accept' THEN 'Your order is now being prepared.' ELSE 'Your order was rejected: ' || COALESCE(p_rejection_reason, '') END,
        jsonb_build_object('order_id', p_order_id, 'status', v_new_status)
    );

    RETURN jsonb_build_object('success', true, 'order_id', p_order_id, 'new_status', v_new_status);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ----------------------------------------------------------------------------
-- 3. DRIVER ACCEPT DELIVERY JOB (RACE-CONDITION SAFE)
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION driver_accept_job(p_job_id UUID)
RETURNS JSONB AS $$
DECLARE
    v_driver_id UUID := auth.uid();
    v_job RECORD;
    v_driver RECORD;
BEGIN
    -- Verify caller is registered, approved, and online driver
    SELECT * INTO v_driver FROM drivers WHERE id = v_driver_id;
    IF NOT FOUND OR v_driver.status != 'approved' THEN
        RAISE EXCEPTION 'Only approved drivers can accept delivery jobs.';
    END IF;

    -- Atomic Lock row to prevent dual claims
    SELECT * INTO v_job
    FROM delivery_jobs
    WHERE id = p_job_id
    FOR UPDATE SKIP LOCKED;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Job is no longer available or already claimed.';
    END IF;

    IF v_job.delivery_status != 'offer_sent' AND v_job.delivery_status != 'unassigned' THEN
        RAISE EXCEPTION 'Job cannot be accepted in current status (%).', v_job.delivery_status;
    END IF;

    -- Assign to driver
    UPDATE delivery_jobs
    SET driver_id = v_driver_id,
        delivery_status = 'driver_accepted',
        accepted_at = NOW()
    WHERE id = p_job_id;

    -- Update Order status
    UPDATE orders
    SET order_status = 'driver_assigned'
    WHERE id = v_job.order_id;

    -- Record Status History
    INSERT INTO delivery_status_history (
        delivery_job_id,
        previous_status,
        new_status,
        driver_id,
        notes
    ) VALUES (
        p_job_id,
        v_job.delivery_status,
        'driver_accepted',
        v_driver_id,
        'Driver accepted delivery job'
    );

    INSERT INTO order_status_history (
        order_id,
        previous_status,
        new_status,
        changed_by,
        notes
    ) VALUES (
        v_job.order_id,
        'preparing',
        'driver_assigned',
        v_driver_id,
        'Driver assigned to deliver order'
    );

    RETURN jsonb_build_object('success', true, 'job_id', p_job_id, 'status', 'driver_accepted');
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- ----------------------------------------------------------------------------
-- 4. DRIVER UPDATE DELIVERY PROGRESS
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION driver_update_progress(
    p_job_id UUID,
    p_step VARCHAR, -- 'at_pickup', 'picked_up', 'arrived_destination', 'delivered'
    p_latitude DOUBLE PRECISION DEFAULT NULL,
    p_longitude DOUBLE PRECISION DEFAULT NULL
)
RETURNS JSONB AS $$
DECLARE
    v_driver_id UUID := auth.uid();
    v_job RECORD;
    v_new_deliv_status delivery_status;
    v_new_order_status order_status;
BEGIN
    SELECT * INTO v_job FROM delivery_jobs WHERE id = p_job_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Delivery job not found.';
    END IF;

    IF v_job.driver_id != v_driver_id AND NOT auth_is_super_admin() THEN
        RAISE EXCEPTION 'Unauthorized: you are not the assigned driver for this job.';
    END IF;

    IF p_step = 'at_pickup' THEN
        v_new_deliv_status := 'at_pickup';
        v_new_order_status := 'driver_at_merchant';
    ELSIF p_step = 'picked_up' THEN
        v_new_deliv_status := 'picked_up';
        v_new_order_status := 'picked_up';
        UPDATE delivery_jobs SET picked_up_at = NOW() WHERE id = p_job_id;
    ELSIF p_step = 'arrived_destination' THEN
        v_new_deliv_status := 'arrived_destination';
        v_new_order_status := 'arrived_at_customer';
    ELSIF p_step = 'delivered' THEN
        v_new_deliv_status := 'delivered';
        v_new_order_status := 'delivered';
        UPDATE delivery_jobs SET delivered_at = NOW() WHERE id = p_job_id;
        -- Increment driver completed deliveries counter
        UPDATE drivers SET total_deliveries = total_deliveries + 1 WHERE id = v_driver_id;
    ELSE
        RAISE EXCEPTION 'Invalid delivery step (%).', p_step;
    END IF;

    UPDATE delivery_jobs
    SET delivery_status = v_new_deliv_status
    WHERE id = p_job_id;

    UPDATE orders
    SET order_status = v_new_order_status
    WHERE id = v_job.order_id;

    -- Record Status Histories
    INSERT INTO delivery_status_history (
        delivery_job_id,
        previous_status,
        new_status,
        driver_id,
        latitude,
        longitude,
        notes
    ) VALUES (
        p_job_id,
        v_job.delivery_status,
        v_new_deliv_status,
        v_driver_id,
        p_latitude,
        p_longitude,
        'Driver transitioned step to ' || p_step
    );

    INSERT INTO order_status_history (
        order_id,
        previous_status,
        new_status,
        changed_by,
        notes
    ) VALUES (
        v_job.order_id,
        (SELECT order_status FROM orders WHERE id = v_job.order_id),
        v_new_order_status,
        v_driver_id,
        'Delivery step updated to ' || p_step
    );

    RETURN jsonb_build_object(
        'success', true,
        'job_id', p_job_id,
        'delivery_status', v_new_deliv_status,
        'order_status', v_new_order_status
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

