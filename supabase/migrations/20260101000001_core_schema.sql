-- ============================================================================
-- CAMBODIA SUPER APP — DELIVERY MVP: CORE DATABASE SCHEMA
-- Migration: 20260101000001_core_schema.sql
-- Description: Core tables, enums, constraints, indexes and audit triggers.
-- Currency: Dual KHR (៛) & USD ($), strictly snapshotted for order items.
-- ============================================================================

-- Enable required PostgreSQL extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ----------------------------------------------------------------------------
-- 1. ENUMS
-- ----------------------------------------------------------------------------
CREATE TYPE app_role AS ENUM (
    'customer',
    'driver',
    'merchant_staff',
    'merchant_owner',
    'super_admin'
);

CREATE TYPE merchant_status AS ENUM (
    'pending_verification',
    'active',
    'suspended',
    'closed'
);

CREATE TYPE driver_status AS ENUM (
    'pending_verification',
    'approved',
    'suspended',
    'rejected'
);

CREATE TYPE driver_availability AS ENUM (
    'offline',
    'online',
    'busy'
);

CREATE TYPE order_status AS ENUM (
    'draft',
    'pending_merchant',
    'accepted_by_merchant',
    'preparing',
    'ready_for_pickup',
    'driver_assigned',
    'driver_at_merchant',
    'picked_up',
    'out_for_delivery',
    'arrived_at_customer',
    'delivered',
    'completed',
    'rejected_by_merchant',
    'cancelled_by_customer',
    'cancelled_by_admin'
);

CREATE TYPE delivery_status AS ENUM (
    'unassigned',
    'offer_sent',
    'driver_accepted',
    'at_pickup',
    'picked_up',
    'arrived_destination',
    'delivered',
    'failed',
    'cancelled'
);

CREATE TYPE currency_code AS ENUM (
    'KHR',
    'USD'
);

CREATE TYPE payment_method AS ENUM (
    'cash_on_delivery',
    'direct_khqr_bakong'
);

CREATE TYPE driver_document_type AS ENUM (
    'national_id',
    'driver_license',
    'vehicle_registration',
    'background_check'
);

CREATE TYPE support_ticket_status AS ENUM (
    'open',
    'investigating',
    'resolved',
    'closed'
);

-- ----------------------------------------------------------------------------
-- 2. CORE USER & IDENTITY TABLES
-- ----------------------------------------------------------------------------

-- User Profiles (extends auth.users safely)
CREATE TABLE profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    phone VARCHAR(32) UNIQUE NOT NULL,
    full_name VARCHAR(128) NOT NULL,
    avatar_url TEXT,
    preferred_language VARCHAR(5) DEFAULT 'km' CHECK (preferred_language IN ('km', 'en')),
    is_phone_verified BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Explicit Role-Based Access Control
CREATE TABLE user_roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    role app_role NOT NULL,
    granted_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    granted_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
    UNIQUE (user_id, role)
);

-- Customer Saved Addresses
CREATE TABLE customer_addresses (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    customer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    label VARCHAR(64) NOT NULL, -- e.g. 'Home', 'Office', 'Condo'
    recipient_name VARCHAR(128) NOT NULL,
    recipient_phone VARCHAR(32) NOT NULL,
    address_line TEXT NOT NULL,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    delivery_instructions TEXT,
    is_default BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- ----------------------------------------------------------------------------
-- 3. MERCHANT & CATALOG DOMAIN
-- ----------------------------------------------------------------------------

-- Merchants / Stores
CREATE TABLE merchants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    owner_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
    name_km VARCHAR(255) NOT NULL,
    name_en VARCHAR(255) NOT NULL,
    description_km TEXT,
    description_en TEXT,
    phone VARCHAR(32) NOT NULL,
    email VARCHAR(255),
    logo_url TEXT,
    banner_url TEXT,
    status merchant_status DEFAULT 'pending_verification' NOT NULL,
    is_open BOOLEAN DEFAULT FALSE NOT NULL,
    preparation_time_minutes INT DEFAULT 20 NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Merchant Staff / Members
CREATE TABLE merchant_members (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    role app_role DEFAULT 'merchant_staff' NOT NULL CHECK (role IN ('merchant_owner', 'merchant_staff')),
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    UNIQUE (merchant_id, user_id)
);

-- Merchant Physical Locations (Geographical coordinates)
CREATE TABLE merchant_locations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE CASCADE,
    address_line_km TEXT NOT NULL,
    address_line_en TEXT NOT NULL,
    city VARCHAR(64) DEFAULT 'Phnom Penh' NOT NULL,
    district VARCHAR(64),
    commune VARCHAR(64),
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    is_primary BOOLEAN DEFAULT TRUE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Merchant Operating Hours (0 = Sunday, 1 = Monday, ..., 6 = Saturday)
CREATE TABLE merchant_hours (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE CASCADE,
    day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 0 AND 6),
    open_time TIME NOT NULL,
    close_time TIME NOT NULL,
    is_closed BOOLEAN DEFAULT FALSE NOT NULL,
    UNIQUE (merchant_id, day_of_week)
);

-- Product Categories
CREATE TABLE categories (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name_km VARCHAR(128) NOT NULL,
    name_en VARCHAR(128) NOT NULL,
    slug VARCHAR(128) UNIQUE NOT NULL,
    icon_url TEXT,
    display_order INT DEFAULT 0 NOT NULL,
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Products Catalog
CREATE TABLE products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE CASCADE,
    category_id UUID REFERENCES categories(id) ON DELETE SET NULL,
    name_km VARCHAR(255) NOT NULL,
    name_en VARCHAR(255) NOT NULL,
    description_km TEXT,
    description_en TEXT,
    price_khr BIGINT NOT NULL CHECK (price_khr >= 0),
    price_usd NUMERIC(10, 2) NOT NULL CHECK (price_usd >= 0),
    is_available BOOLEAN DEFAULT TRUE NOT NULL,
    display_order INT DEFAULT 0 NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Product Images Gallery
CREATE TABLE product_images (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE CASCADE,
    image_url TEXT NOT NULL,
    display_order INT DEFAULT 0 NOT NULL,
    is_primary BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- ----------------------------------------------------------------------------
-- 4. DELIVERY DOMAIN & DRIVERS
-- ----------------------------------------------------------------------------

-- Delivery Zones & Pricing Rules
CREATE TABLE delivery_zones (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name_km VARCHAR(128) NOT NULL,
    name_en VARCHAR(128) NOT NULL,
    center_latitude DOUBLE PRECISION NOT NULL,
    center_longitude DOUBLE PRECISION NOT NULL,
    radius_km DOUBLE PRECISION NOT NULL,
    base_fee_khr BIGINT DEFAULT 3000 NOT NULL,
    base_fee_usd NUMERIC(10, 2) DEFAULT 0.75 NOT NULL,
    fee_per_km_khr BIGINT DEFAULT 1000 NOT NULL,
    fee_per_km_usd NUMERIC(10, 2) DEFAULT 0.25 NOT NULL,
    is_active BOOLEAN DEFAULT TRUE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Registered Drivers
CREATE TABLE drivers (
    id UUID PRIMARY KEY REFERENCES profiles(id) ON DELETE CASCADE,
    vehicle_type VARCHAR(32) DEFAULT 'motorcycle' NOT NULL, -- motorcycle, tuktuk
    plate_number VARCHAR(32) NOT NULL,
    status driver_status DEFAULT 'pending_verification' NOT NULL,
    availability driver_availability DEFAULT 'offline' NOT NULL,
    current_latitude DOUBLE PRECISION,
    current_longitude DOUBLE PRECISION,
    last_location_updated_at TIMESTAMPTZ,
    rating_average NUMERIC(3, 2) DEFAULT 5.0 NOT NULL,
    total_deliveries INT DEFAULT 0 NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Driver Private Verification Documents
CREATE TABLE driver_documents (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    driver_id UUID NOT NULL REFERENCES drivers(id) ON DELETE CASCADE,
    document_type driver_document_type NOT NULL,
    file_path TEXT NOT NULL, -- Private Supabase Storage path
    verified_at TIMESTAMPTZ,
    verified_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
    rejection_reason TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- ----------------------------------------------------------------------------
-- 5. ORDER PROCESSING & DISPATCH DOMAIN
-- ----------------------------------------------------------------------------

-- Master Orders Table
CREATE TABLE orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_number VARCHAR(32) UNIQUE NOT NULL, -- e.g. 'ORD-20261108-XXXX'
    customer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE RESTRICT,
    delivery_zone_id UUID REFERENCES delivery_zones(id) ON DELETE SET NULL,
    
    -- Status
    order_status order_status DEFAULT 'pending_merchant' NOT NULL,
    payment_method payment_method DEFAULT 'cash_on_delivery' NOT NULL,
    settlement_currency currency_code DEFAULT 'KHR' NOT NULL,

    -- Financial Breakdown (Server-calculated, immutable snapshots)
    items_subtotal_khr BIGINT NOT NULL CHECK (items_subtotal_khr >= 0),
    items_subtotal_usd NUMERIC(10, 2) NOT NULL CHECK (items_subtotal_usd >= 0),
    delivery_fee_khr BIGINT NOT NULL CHECK (delivery_fee_khr >= 0),
    delivery_fee_usd NUMERIC(10, 2) NOT NULL CHECK (delivery_fee_usd >= 0),
    total_amount_khr BIGINT NOT NULL CHECK (total_amount_khr >= 0),
    total_amount_usd NUMERIC(10, 2) NOT NULL CHECK (total_amount_usd >= 0),
    platform_fee_khr BIGINT DEFAULT 0 NOT NULL, -- Strictly 0%
    platform_fee_usd NUMERIC(10, 2) DEFAULT 0.00 NOT NULL, -- Strictly 0%

    -- Delivery Address Snapshot (Preserved even if customer changes profile later)
    recipient_name VARCHAR(128) NOT NULL,
    recipient_phone VARCHAR(32) NOT NULL,
    delivery_address_line TEXT NOT NULL,
    delivery_latitude DOUBLE PRECISION NOT NULL,
    delivery_longitude DOUBLE PRECISION NOT NULL,
    delivery_instructions TEXT,
    
    -- Merchant Notes & Special Requests
    customer_notes TEXT,
    rejection_reason TEXT,
    
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Immutable Order Items (Exact price snapshot at order time)
CREATE TABLE order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES products(id) ON DELETE RESTRICT,
    product_name_km VARCHAR(255) NOT NULL,
    product_name_en VARCHAR(255) NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    unit_price_khr BIGINT NOT NULL CHECK (unit_price_khr >= 0),
    unit_price_usd NUMERIC(10, 2) NOT NULL CHECK (unit_price_usd >= 0),
    total_price_khr BIGINT NOT NULL CHECK (total_price_khr >= 0),
    total_price_usd NUMERIC(10, 2) NOT NULL CHECK (total_price_usd >= 0),
    special_instructions TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Delivery Dispatch Jobs
CREATE TABLE delivery_jobs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID UNIQUE NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    driver_id UUID REFERENCES drivers(id) ON DELETE SET NULL,
    delivery_status delivery_status DEFAULT 'unassigned' NOT NULL,
    pickup_latitude DOUBLE PRECISION NOT NULL,
    pickup_longitude DOUBLE PRECISION NOT NULL,
    pickup_address TEXT NOT NULL,
    dropoff_latitude DOUBLE PRECISION NOT NULL,
    dropoff_longitude DOUBLE PRECISION NOT NULL,
    dropoff_address TEXT NOT NULL,
    estimated_distance_km DOUBLE PRECISION,
    driver_fee_khr BIGINT NOT NULL CHECK (driver_fee_khr >= 0),
    driver_fee_usd NUMERIC(10, 2) NOT NULL CHECK (driver_fee_usd >= 0),
    dispatched_at TIMESTAMPTZ,
    accepted_at TIMESTAMPTZ,
    picked_up_at TIMESTAMPTZ,
    delivered_at TIMESTAMPTZ,
    cancellation_reason TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- ----------------------------------------------------------------------------
-- 6. AUDIT TRAILS & HISTORICAL EVENT LOGS
-- ----------------------------------------------------------------------------

-- Order Lifecycle History
CREATE TABLE order_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    previous_status order_status,
    new_status order_status NOT NULL,
    changed_by UUID REFERENCES profiles(id) ON DELETE SET NULL,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Delivery Lifecycle History
CREATE TABLE delivery_status_history (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    delivery_job_id UUID NOT NULL REFERENCES delivery_jobs(id) ON DELETE CASCADE,
    previous_status delivery_status,
    new_status delivery_status NOT NULL,
    driver_id UUID REFERENCES drivers(id) ON DELETE SET NULL,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Notifications (In-App alerts for Customer, Merchant, Driver, Admin)
CREATE TABLE notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipient_id UUID NOT NULL REFERENCES profiles(id) ON DELETE CASCADE,
    title_km VARCHAR(255) NOT NULL,
    title_en VARCHAR(255) NOT NULL,
    body_km TEXT NOT NULL,
    body_en TEXT NOT NULL,
    payload JSONB,
    is_read BOOLEAN DEFAULT FALSE NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Customer Reviews & Ratings
CREATE TABLE reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID UNIQUE NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
    customer_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
    merchant_id UUID NOT NULL REFERENCES merchants(id) ON DELETE RESTRICT,
    driver_id UUID REFERENCES drivers(id) ON DELETE SET NULL,
    merchant_rating SMALLINT NOT NULL CHECK (merchant_rating BETWEEN 1 AND 5),
    merchant_comment TEXT,
    driver_rating SMALLINT CHECK (driver_rating BETWEEN 1 AND 5),
    driver_comment TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Customer Support Tickets
CREATE TABLE support_tickets (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    ticket_number VARCHAR(32) UNIQUE NOT NULL,
    user_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
    order_id UUID REFERENCES orders(id) ON DELETE SET NULL,
    subject VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    status support_ticket_status DEFAULT 'open' NOT NULL,
    assigned_admin_id UUID REFERENCES profiles(id) ON DELETE SET NULL,
    resolution_notes TEXT,
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Super Admin Audit Logs
CREATE TABLE admin_audit_logs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    admin_id UUID NOT NULL REFERENCES profiles(id) ON DELETE RESTRICT,
    action VARCHAR(128) NOT NULL, -- e.g. 'VERIFY_MERCHANT', 'DISPATCH_OVERRIDE'
    target_entity VARCHAR(64) NOT NULL,
    target_id UUID NOT NULL,
    previous_state JSONB,
    new_state JSONB,
    ip_address VARCHAR(45),
    created_at TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

-- Application Settings & Configs
CREATE TABLE app_settings (
    key VARCHAR(64) PRIMARY KEY,
    value JSONB NOT NULL,
    description TEXT,
    updated_at TIMESTAMPTZ DEFAULT NOW() NOT NULL,
    updated_by UUID REFERENCES profiles(id) ON DELETE SET NULL
);

-- ----------------------------------------------------------------------------
-- 7. PERFORMANCE INDEXES
-- ----------------------------------------------------------------------------
CREATE INDEX idx_user_roles_user_id ON user_roles(user_id);
CREATE INDEX idx_customer_addresses_customer_id ON customer_addresses(customer_id);
CREATE INDEX idx_merchants_status_open ON merchants(status, is_open);
CREATE INDEX idx_merchant_members_user_merchant ON merchant_members(user_id, merchant_id);
CREATE INDEX idx_merchant_locations_coords ON merchant_locations(latitude, longitude);
CREATE INDEX idx_products_merchant_available ON products(merchant_id, is_available);
CREATE INDEX idx_products_category ON products(category_id);
CREATE INDEX idx_drivers_status_avail ON drivers(status, availability);
CREATE INDEX idx_orders_customer ON orders(customer_id, created_at DESC);
CREATE INDEX idx_orders_merchant ON orders(merchant_id, order_status);
CREATE INDEX idx_orders_order_number ON orders(order_number);
CREATE INDEX idx_order_items_order_id ON order_items(order_id);
CREATE INDEX idx_delivery_jobs_order_id ON delivery_jobs(order_id);
CREATE INDEX idx_delivery_jobs_driver_id ON delivery_jobs(driver_id, delivery_status);
CREATE INDEX idx_order_status_history_order ON order_status_history(order_id);
CREATE INDEX idx_delivery_status_history_job ON delivery_status_history(delivery_job_id);
CREATE INDEX idx_notifications_recipient ON notifications(recipient_id, is_read, created_at DESC);
CREATE INDEX idx_support_tickets_status ON support_tickets(status);
CREATE INDEX idx_admin_audit_logs_target ON admin_audit_logs(target_entity, target_id);

-- ----------------------------------------------------------------------------
-- 8. AUTOMATIC UPDATED_AT TRIGGER FUNCTION
-- ----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION trigger_set_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER set_profiles_timestamp BEFORE UPDATE ON profiles FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_customer_addresses_timestamp BEFORE UPDATE ON customer_addresses FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_merchants_timestamp BEFORE UPDATE ON merchants FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_merchant_locations_timestamp BEFORE UPDATE ON merchant_locations FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_products_timestamp BEFORE UPDATE ON products FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_drivers_timestamp BEFORE UPDATE ON drivers FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_orders_timestamp BEFORE UPDATE ON orders FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_delivery_jobs_timestamp BEFORE UPDATE ON delivery_jobs FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();
CREATE TRIGGER set_support_tickets_timestamp BEFORE UPDATE ON support_tickets FOR EACH ROW EXECUTE FUNCTION trigger_set_timestamp();

