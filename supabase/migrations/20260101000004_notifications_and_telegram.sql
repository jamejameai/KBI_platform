-- ============================================================================
-- CAMBODIA SUPER APP — DELIVERY MVP: TELEGRAM ALERTS & NOTIFICATION SERVICE
-- Migration: 20260101000004_notifications_and_telegram.sql
-- Description: Extensible notification triggers and free Telegram alerts for the 2 founders.
-- ============================================================================

-- Function to format Telegram notification message for new orders
CREATE OR REPLACE FUNCTION format_telegram_order_message(
    p_order_number VARCHAR,
    p_merchant_name VARCHAR,
    p_items_count INT,
    p_total_khr BIGINT,
    p_total_usd NUMERIC,
    p_recipient_name VARCHAR,
    p_recipient_phone VARCHAR
)
RETURNS TEXT AS $$
BEGIN
    RETURN '🛵 *NEW ORDER PLACED — CAMBODIA SUPER APP*' || E'\n' ||
           '───────────────────────' || E'\n' ||
           '📦 *Order:* `' || p_order_number || '`' || E'\n' ||
           '🏪 *Merchant:* ' || p_merchant_name || E'\n' ||
           '👤 *Customer:* ' || p_recipient_name || ' (' || p_recipient_phone || ')' || E'\n' ||
           '🍜 *Items:* ' || p_items_count || ' item(s)' || E'\n' ||
           '💵 *Total:* ' || p_total_khr || ' ៛ ($' || p_total_usd || ')' || E'\n' ||
           '🛡️ *Platform Fee:* $0.00 (0%)' || E'\n' ||
           '───────────────────────' || E'\n' ||
           '⚡ *Action:* Awaiting merchant confirmation & driver dispatch.';
END;
$$ LANGUAGE plpgsql IMMUTABLE;

-- Trigger to create admin notifications on order creation
CREATE OR REPLACE FUNCTION trigger_notify_order_created()
RETURNS TRIGGER AS $$
DECLARE
    v_merchant RECORD;
    v_items_count INT;
    v_admin RECORD;
    v_msg TEXT;
BEGIN
    SELECT name_km, name_en INTO v_merchant FROM merchants WHERE id = NEW.merchant_id;
    SELECT COUNT(*) INTO v_items_count FROM order_items WHERE order_id = NEW.id;

    v_msg := format_telegram_order_message(
        NEW.order_number,
        COALESCE(v_merchant.name_km, 'Shop'),
        COALESCE(v_items_count, 1),
        NEW.total_amount_khr,
        NEW.total_amount_usd,
        NEW.recipient_name,
        NEW.recipient_phone
    );

    -- Insert in-app notifications for super admins (the 2 founders)
    FOR v_admin IN 
        SELECT ur.user_id 
        FROM user_roles ur 
        WHERE ur.role = 'super_admin'
    LOOP
        INSERT INTO notifications (
            recipient_id,
            title_km,
            title_en,
            body_km,
            body_en,
            payload
        ) VALUES (
            v_admin.user_id,
            'ការកុម្ម៉ង់ថ្មី #' || NEW.order_number,
            'New Order #' || NEW.order_number,
            'ការកុម្ម៉ង់ថ្មីតម្លៃ ' || NEW.total_amount_khr || ' ៛ ($' || NEW.total_amount_usd || ') នៅហាង ' || v_merchant.name_km,
            'New order for $' || NEW.total_amount_usd || ' at ' || v_merchant.name_en,
            jsonb_build_object(
                'order_id', NEW.id,
                'order_number', NEW.order_number,
                'telegram_text', v_msg
            )
        );
    END LOOP;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_order_created_notify_admins
    AFTER INSERT ON orders
    FOR EACH ROW EXECUTE FUNCTION trigger_notify_order_created();

