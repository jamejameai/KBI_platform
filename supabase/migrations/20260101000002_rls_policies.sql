-- ============================================================================
-- CAMBODIA SUPER APP — DELIVERY MVP: ROW LEVEL SECURITY (RLS) POLICIES
-- Migration: 20260101000002_rls_policies.sql
-- Description: Strict isolation by role (Customer, Merchant, Driver, Admin).
-- Ensures complete multi-tenant security and protects private driver docs.
-- ============================================================================

-- Enable RLS on all exposed tables
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE customer_addresses ENABLE ROW LEVEL SECURITY;
ALTER TABLE merchants ENABLE ROW LEVEL SECURITY;
ALTER TABLE merchant_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE merchant_locations ENABLE ROW LEVEL SECURITY;
ALTER TABLE merchant_hours ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE products ENABLE ROW LEVEL SECURITY;
ALTER TABLE product_images ENABLE ROW LEVEL SECURITY;
ALTER TABLE delivery_zones ENABLE ROW LEVEL SECURITY;
ALTER TABLE drivers ENABLE ROW LEVEL SECURITY;
ALTER TABLE driver_documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE delivery_jobs ENABLE ROW LEVEL SECURITY;
ALTER TABLE order_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE delivery_status_history ENABLE ROW LEVEL SECURITY;
ALTER TABLE notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE support_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE admin_audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE app_settings ENABLE ROW LEVEL SECURITY;

-- ----------------------------------------------------------------------------
-- SECURITY DEFINER HELPER FUNCTIONS
-- ----------------------------------------------------------------------------

-- Check if current user has a specific role
CREATE OR REPLACE FUNCTION auth_has_role(p_role app_role)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM user_roles
        WHERE user_id = auth.uid() AND role = p_role
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

-- Check if current user is a super admin
CREATE OR REPLACE FUNCTION auth_is_super_admin()
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM user_roles
        WHERE user_id = auth.uid() AND role = 'super_admin'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

-- Check if current user is owner or staff of a merchant
CREATE OR REPLACE FUNCTION auth_is_merchant_member(p_merchant_id UUID)
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM merchant_members
        WHERE merchant_id = p_merchant_id AND user_id = auth.uid()
    ) OR EXISTS (
        SELECT 1 FROM merchants
        WHERE id = p_merchant_id AND owner_id = auth.uid()
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER STABLE;

-- ----------------------------------------------------------------------------
-- 1. PROFILES POLICIES
-- ----------------------------------------------------------------------------
CREATE POLICY "Profiles are viewable by owner or super admin"
    ON profiles FOR SELECT
    USING (auth.uid() = id OR auth_is_super_admin());

CREATE POLICY "Users can update their own profile"
    ON profiles FOR UPDATE
    USING (auth.uid() = id);

-- Trigger to automatically create profile on auth.users signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, phone, full_name, preferred_language)
    VALUES (
        NEW.id,
        COALESCE(NEW.phone, NEW.raw_user_meta_data->>'phone', 'user_' || SUBSTRING(NEW.id::text, 1, 8)),
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'Cambodia User'),
        COALESCE(NEW.raw_user_meta_data->>'preferred_language', 'km')
    );
    -- Default role: customer
    INSERT INTO public.user_roles (user_id, role)
    VALUES (NEW.id, 'customer');
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

CREATE OR REPLACE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ----------------------------------------------------------------------------
-- 2. USER ROLES POLICIES
-- ----------------------------------------------------------------------------
CREATE POLICY "Users can view their own roles"
    ON user_roles FOR SELECT
    USING (user_id = auth.uid() OR auth_is_super_admin());

CREATE POLICY "Super admins can manage roles"
    ON user_roles FOR ALL
    USING (auth_is_super_admin());

-- ----------------------------------------------------------------------------
-- 3. CUSTOMER ADDRESSES POLICIES
-- ----------------------------------------------------------------------------
CREATE POLICY "Customers can manage their own addresses"
    ON customer_addresses FOR ALL
    USING (customer_id = auth.uid() OR auth_is_super_admin());

-- ----------------------------------------------------------------------------
-- 4. MERCHANTS & CATALOG POLICIES
-- ----------------------------------------------------------------------------

-- Public can view active merchants; members can view their own; admins view all
CREATE POLICY "Active merchants viewable by public"
    ON merchants FOR SELECT
    USING (status = 'active' OR auth_is_merchant_member(id) OR auth_is_super_admin());

CREATE POLICY "Merchant owners can update their store"
    ON merchants FOR UPDATE
    USING (owner_id = auth.uid() OR auth_is_super_admin());

CREATE POLICY "Super admins can manage merchants"
    ON merchants FOR ALL
    USING (auth_is_super_admin());

-- Merchant Members
CREATE POLICY "Members viewable by store staff or admin"
    ON merchant_members FOR SELECT
    USING (auth_is_merchant_member(merchant_id) OR auth_is_super_admin());

CREATE POLICY "Merchant owner can manage members"
    ON merchant_members FOR ALL
    USING (EXISTS (SELECT 1 FROM merchants WHERE id = merchant_id AND owner_id = auth.uid()) OR auth_is_super_admin());

-- Merchant Locations & Hours
CREATE POLICY "Merchant locations viewable by all"
    ON merchant_locations FOR SELECT
    USING (true);

CREATE POLICY "Merchant locations manageable by store members or admin"
    ON merchant_locations FOR ALL
    USING (auth_is_merchant_member(merchant_id) OR auth_is_super_admin());

CREATE POLICY "Merchant hours viewable by all"
    ON merchant_hours FOR SELECT
    USING (true);

CREATE POLICY "Merchant hours manageable by store members or admin"
    ON merchant_hours FOR ALL
    USING (auth_is_merchant_member(merchant_id) OR auth_is_super_admin());

-- Categories
CREATE POLICY "Categories viewable by all"
    ON categories FOR SELECT
    USING (is_active = true OR auth_is_super_admin());

CREATE POLICY "Categories manageable by admin"
    ON categories FOR ALL
    USING (auth_is_super_admin());

-- Products
CREATE POLICY "Products viewable by customers or members"
    ON products FOR SELECT
    USING (is_available = true OR auth_is_merchant_member(merchant_id) OR auth_is_super_admin());

CREATE POLICY "Products manageable by merchant members or admin"
    ON products FOR ALL
    USING (auth_is_merchant_member(merchant_id) OR auth_is_super_admin());

-- Product Images
CREATE POLICY "Product images viewable by all"
    ON product_images FOR SELECT
    USING (true);

CREATE POLICY "Product images manageable by merchant members"
    ON product_images FOR ALL
    USING (EXISTS (
        SELECT 1 FROM products p
        WHERE p.id = product_id AND (auth_is_merchant_member(p.merchant_id) OR auth_is_super_admin())
    ));

-- ----------------------------------------------------------------------------
-- 5. DRIVERS & VERIFICATION DOCUMENTS
-- ----------------------------------------------------------------------------
CREATE POLICY "Drivers viewable by self, assigned order participants, or admin"
    ON drivers FOR SELECT
    USING (
        id = auth.uid() OR
        auth_is_super_admin() OR
        EXISTS (
            SELECT 1 FROM delivery_jobs dj
            JOIN orders o ON o.id = dj.order_id
            WHERE dj.driver_id = drivers.id AND (o.customer_id = auth.uid() OR auth_is_merchant_member(o.merchant_id))
        )
    );

CREATE POLICY "Drivers can update their own status/location"
    ON drivers FOR UPDATE
    USING (id = auth.uid() OR auth_is_super_admin());

-- Driver Documents: Strictly Private!
CREATE POLICY "Driver documents viewable only by the driver or admin"
    ON driver_documents FOR SELECT
    USING (driver_id = auth.uid() OR auth_is_super_admin());

CREATE POLICY "Driver can insert own documents"
    ON driver_documents FOR INSERT
    WITH CHECK (driver_id = auth.uid());

CREATE POLICY "Super admin can update/verify driver documents"
    ON driver_documents FOR UPDATE
    USING (auth_is_super_admin());

-- Delivery Zones
CREATE POLICY "Delivery zones viewable by all"
    ON delivery_zones FOR SELECT
    USING (is_active = true OR auth_is_super_admin());

CREATE POLICY "Delivery zones manageable by admin"
    ON delivery_zones FOR ALL
    USING (auth_is_super_admin());

-- ----------------------------------------------------------------------------
-- 6. ORDERS & ORDER ITEMS POLICIES
-- ----------------------------------------------------------------------------
CREATE POLICY "Orders viewable by participant customer, merchant, driver or admin"
    ON orders FOR SELECT
    USING (
        customer_id = auth.uid() OR
        auth_is_merchant_member(merchant_id) OR
        auth_is_super_admin() OR
        EXISTS (
            SELECT 1 FROM delivery_jobs dj
            WHERE dj.order_id = orders.id AND dj.driver_id = auth.uid()
        )
    );

CREATE POLICY "Order items viewable by order participants"
    ON order_items FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM orders o
            WHERE o.id = order_items.order_id AND (
                o.customer_id = auth.uid() OR
                auth_is_merchant_member(o.merchant_id) OR
                auth_is_super_admin() OR
                EXISTS (SELECT 1 FROM delivery_jobs dj WHERE dj.order_id = o.id AND dj.driver_id = auth.uid())
            )
        )
    );

-- Delivery Jobs Policies
CREATE POLICY "Delivery jobs viewable by order participants, available drivers, or admin"
    ON delivery_jobs FOR SELECT
    USING (
        driver_id = auth.uid() OR
        auth_is_super_admin() OR
        EXISTS (
            SELECT 1 FROM orders o
            WHERE o.id = delivery_jobs.order_id AND (o.customer_id = auth.uid() OR auth_is_merchant_member(o.merchant_id))
        ) OR
        -- Approved online drivers can see open broadcast jobs needing drivers
        (delivery_status = 'offer_sent' AND EXISTS (
            SELECT 1 FROM drivers d WHERE d.id = auth.uid() AND d.status = 'approved' AND d.availability = 'online'
        ))
    );

-- Status History Policies
CREATE POLICY "Order history viewable by order participants"
    ON order_status_history FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM orders o
            WHERE o.id = order_status_history.order_id AND (
                o.customer_id = auth.uid() OR
                auth_is_merchant_member(o.merchant_id) OR
                auth_is_super_admin() OR
                EXISTS (SELECT 1 FROM delivery_jobs dj WHERE dj.order_id = o.id AND dj.driver_id = auth.uid())
            )
        )
    );

CREATE POLICY "Delivery history viewable by order participants"
    ON delivery_status_history FOR SELECT
    USING (
        EXISTS (
            SELECT 1 FROM delivery_jobs dj
            JOIN orders o ON o.id = dj.order_id
            WHERE dj.id = delivery_status_history.delivery_job_id AND (
                o.customer_id = auth.uid() OR
                auth_is_merchant_member(o.merchant_id) OR
                auth_is_super_admin() OR
                dj.driver_id = auth.uid()
            )
        )
    );

-- ----------------------------------------------------------------------------
-- 7. NOTIFICATIONS, REVIEWS, SUPPORT & AUDIT
-- ----------------------------------------------------------------------------
CREATE POLICY "Notifications viewable and updatable by recipient"
    ON notifications FOR ALL
    USING (recipient_id = auth.uid());

CREATE POLICY "Reviews viewable by all"
    ON reviews FOR SELECT
    USING (true);

CREATE POLICY "Customers can create reviews for their completed orders"
    ON reviews FOR INSERT
    WITH CHECK (
        customer_id = auth.uid() AND
        EXISTS (
            SELECT 1 FROM orders o
            WHERE o.id = order_id AND o.customer_id = auth.uid() AND o.order_status = 'completed'
        )
    );

CREATE POLICY "Support tickets viewable by author or admin"
    ON support_tickets FOR SELECT
    USING (user_id = auth.uid() OR auth_is_super_admin());

CREATE POLICY "Users can create support tickets"
    ON support_tickets FOR INSERT
    WITH CHECK (user_id = auth.uid());

CREATE POLICY "Admins can manage support tickets"
    ON support_tickets FOR UPDATE
    USING (auth_is_super_admin());

CREATE POLICY "Admin audit logs viewable only by super admin"
    ON admin_audit_logs FOR SELECT
    USING (auth_is_super_admin());

CREATE POLICY "App settings viewable by all, manageable by admin"
    ON app_settings FOR SELECT
    USING (true);

CREATE POLICY "App settings manageable only by super admin"
    ON app_settings FOR ALL
    USING (auth_is_super_admin());

