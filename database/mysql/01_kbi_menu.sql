-- KBI Digital Menu — MySQL 8.0 schema.
-- Safe to run repeatedly; creates an isolated `kbi_menu` database with full
-- utf8mb4 Khmer Unicode support.

SET NAMES utf8mb4;

CREATE DATABASE IF NOT EXISTS `kbi_menu`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `kbi_menu`;

CREATE TABLE IF NOT EXISTS `owners` (
  `id` CHAR(36) NOT NULL,
  `email` VARCHAR(255) NOT NULL,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_owners_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `auth_codes` (
  `id` BIGINT NOT NULL AUTO_INCREMENT,
  `email` VARCHAR(255) NOT NULL,
  `code_hash` BINARY(32) NOT NULL,
  `expires_at` DATETIME(3) NOT NULL,
  `attempts` INT NOT NULL DEFAULT 0,
  `used` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  KEY `idx_auth_codes_email` (`email`, `created_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `sessions` (
  `token_hash` BINARY(32) NOT NULL,
  `owner_id` CHAR(36) NOT NULL,
  `email` VARCHAR(255) NOT NULL,
  `expires_at` DATETIME(3) NOT NULL,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`token_hash`),
  KEY `idx_sessions_owner` (`owner_id`),
  CONSTRAINT `fk_sessions_owner` FOREIGN KEY (`owner_id`) REFERENCES `owners` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `shops` (
  `id` CHAR(36) NOT NULL,
  `owner_id` CHAR(36) NOT NULL,
  `public_id` VARCHAR(32) NOT NULL,
  `name` VARCHAR(120) NOT NULL DEFAULT '',
  `ordering_open` TINYINT(1) NOT NULL DEFAULT 1,
  `khr_per_usd` INT NOT NULL DEFAULT 4000,
  `webhook_url` VARCHAR(500) NULL,
  `max_qr_orders_per_window` INT NOT NULL DEFAULT 5,
  `max_online_orders_per_window` INT NOT NULL DEFAULT 30,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `updated_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3) ON UPDATE CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_shops_owner` (`owner_id`),
  UNIQUE KEY `uq_shops_public` (`public_id`),
  CONSTRAINT `fk_shops_owner` FOREIGN KEY (`owner_id`) REFERENCES `owners` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `shop_menus` (
  `shop_id` CHAR(36) NOT NULL,
  `menu` JSON NOT NULL,
  `version` INT NOT NULL DEFAULT 1,
  `published_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`shop_id`),
  CONSTRAINT `fk_shop_menus_shop` FOREIGN KEY (`shop_id`) REFERENCES `shops` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `shop_tables` (
  `shop_id` CHAR(36) NOT NULL,
  `id` VARCHAR(64) NOT NULL,
  `name` VARCHAR(60) NOT NULL,
  `active` TINYINT(1) NOT NULL DEFAULT 1,
  `token_hash` BINARY(32) NOT NULL,
  PRIMARY KEY (`shop_id`, `id`),
  UNIQUE KEY `uq_shop_tables_token` (`shop_id`, `token_hash`),
  CONSTRAINT `fk_shop_tables_shop` FOREIGN KEY (`shop_id`) REFERENCES `shops` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `shop_day_counters` (
  `shop_id` CHAR(36) NOT NULL,
  `business_day` DATE NOT NULL,
  `last_number` INT NOT NULL,
  PRIMARY KEY (`shop_id`, `business_day`),
  CONSTRAINT `fk_counters_shop` FOREIGN KEY (`shop_id`) REFERENCES `shops` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `orders` (
  `id` CHAR(36) NOT NULL,
  `shop_id` CHAR(36) NOT NULL,
  `number` INT NOT NULL,
  `business_day` DATE NOT NULL,
  `source` ENUM('tableQr', 'online', 'staff') NOT NULL,
  `fulfillment` ENUM('dineIn', 'takeaway') NOT NULL,
  `table_id` VARCHAR(64) NULL,
  `table_name` VARCHAR(60) NULL,
  `lines` JSON NOT NULL,
  `total_cents` BIGINT NOT NULL,
  `note` VARCHAR(200) NOT NULL DEFAULT '',
  `customer_name` VARCHAR(60) NOT NULL DEFAULT '',
  `customer_phone` VARCHAR(20) NOT NULL DEFAULT '',
  `status` ENUM('newOrder', 'accepted', 'rejected', 'preparing', 'ready', 'served', 'completed', 'cancelled') NOT NULL DEFAULT 'newOrder',
  `payment_status` ENUM('unpaid', 'paid') NOT NULL DEFAULT 'unpaid',
  `payment_method` ENUM('cash', 'khqrCheckedByStaff') NULL,
  `idempotency_key` VARCHAR(64) NOT NULL,
  `tracking_token` CHAR(32) NOT NULL,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  `updated_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_orders_tracking` (`tracking_token`),
  UNIQUE KEY `uq_orders_shop_idem` (`shop_id`, `idempotency_key`),
  UNIQUE KEY `uq_orders_shop_day_num` (`shop_id`, `business_day`, `number`),
  KEY `idx_orders_shop_created` (`shop_id`, `created_at`),
  KEY `idx_orders_shop_updated` (`shop_id`, `updated_at`),
  KEY `idx_orders_table_recent` (`shop_id`, `table_id`, `created_at`),
  CONSTRAINT `fk_orders_shop` FOREIGN KEY (`shop_id`) REFERENCES `shops` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `order_events` (
  `id` BIGINT NOT NULL AUTO_INCREMENT,
  `order_id` CHAR(36) NOT NULL,
  `shop_id` CHAR(36) NOT NULL,
  `status` VARCHAR(32) NOT NULL,
  `actor` CHAR(36) NULL,
  `at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`id`),
  KEY `idx_order_events_order` (`order_id`, `id`),
  CONSTRAINT `fk_events_order` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_events_shop` FOREIGN KEY (`shop_id`) REFERENCES `shops` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Content-addressed (SHA-256) menu product images uploaded by shop owners.
CREATE TABLE IF NOT EXISTS `shop_images` (
  `id` CHAR(64) NOT NULL,
  `shop_id` CHAR(36) NOT NULL,
  `mime` VARCHAR(64) NOT NULL,
  `data` LONGBLOB NOT NULL,
  `created_at` DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (`shop_id`, `id`),
  KEY `idx_shop_images_id` (`id`),
  CONSTRAINT `fk_images_shop` FOREIGN KEY (`shop_id`) REFERENCES `shops` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
