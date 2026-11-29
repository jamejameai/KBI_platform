<?php

/*
| KBI domain configuration. Values that the platform admin edits at runtime
| (plans, prices, entitlements, CMS) live in the database, not here.
*/

return [

    'currencies' => [
        // decimals = minor-unit exponent. KHR is handled in whole riel.
        'USD' => ['decimals' => 2, 'symbol' => '$', 'symbol_after' => false],
        'KHR' => ['decimals' => 0, 'symbol' => '៛', 'symbol_after' => true],
    ],

    // Used only when a business has never set a rate. Owners are prompted to
    // set their own; every transaction records the rate actually applied.
    'fallback_khr_per_usd' => env('KBI_FALLBACK_KHR_PER_USD', '4100'),

    'locales' => ['en' => 'English', 'km' => 'ខ្មែរ'],

    /*
    | Permission keys. Every server action checks one of these.
    */
    'permissions' => [
        'dashboard.view', 'reports.view', 'reports.export',
        'products.view', 'products.manage',
        'inventory.view', 'inventory.manage',
        'pos.use', 'discounts.apply', 'refunds.process', 'payments.verify', 'cash.manage',
        'orders.view', 'orders.manage', 'orders.cancel', 'kitchen.view',
        'expenses.view', 'expenses.manage',
        'customers.view', 'customers.manage', 'debts.manage',
        'menu.manage', 'appointments.manage',
        'employees.manage', 'settings.manage', 'ai.use',
    ],

    'roles' => [
        'owner' => ['*'],
        'manager' => [
            'dashboard.view', 'reports.view', 'reports.export', 'products.view', 'products.manage',
            'inventory.view', 'inventory.manage', 'pos.use', 'discounts.apply', 'refunds.process', 'payments.verify', 'cash.manage',
            'orders.view', 'orders.manage', 'orders.cancel', 'kitchen.view', 'expenses.view', 'expenses.manage',
            'customers.view', 'customers.manage', 'debts.manage', 'menu.manage', 'appointments.manage', 'ai.use',
        ],
        'cashier' => [
            'pos.use', 'cash.manage', 'orders.view', 'orders.manage', 'kitchen.view', 'products.view',
            'inventory.view', 'customers.view', 'customers.manage', 'debts.manage', 'appointments.manage',
        ],
        'kitchen' => ['kitchen.view', 'orders.view'],
        'staff' => ['orders.view', 'products.view'],
    ],

    // Roles an owner may assign when inviting (owner is never assignable).
    'assignable_roles' => ['manager', 'cashier', 'kitchen', 'staff'],

    /*
    | Business capabilities switch whole modules on per business type.
    */
    'capabilities' => [
        'menu' => 'Digital menu & QR ordering',
        'tables' => 'Table management',
        'kitchen' => 'Kitchen display',
        'variants' => 'Product variants (size, colour)',
        'barcode' => 'Barcode scanning',
        'appointments' => 'Appointments',
        'delivery' => 'Delivery orders',
    ],

    /*
    | Entitlement keys a plan may define. null value = unlimited.
    */
    'entitlements' => [
        'max_branches' => ['type' => 'limit', 'label' => 'Branches'],
        'max_employees' => ['type' => 'limit', 'label' => 'Team members'],
        'max_products' => ['type' => 'limit', 'label' => 'Products'],
        'ai_messages_per_month' => ['type' => 'limit', 'label' => 'AI questions / month'],
        'digital_menu' => ['type' => 'feature', 'label' => 'Digital menu & QR ordering'],
        'online_store' => ['type' => 'feature', 'label' => 'Online storefront'],
        'telegram_mini_app' => ['type' => 'feature', 'label' => 'Telegram Mini App'],
        'kitchen_display' => ['type' => 'feature', 'label' => 'Kitchen display'],
        // Data exports are intentionally NOT an entitlement: owners can always export.
    ],

    'payment_methods' => [
        'cash' => ['label' => 'Cash', 'online' => false],
        'khqr' => ['label' => 'KHQR', 'online' => true],
        'aba_payway' => ['label' => 'ABA PayWay', 'online' => true],
        'bank_transfer' => ['label' => 'Bank transfer', 'online' => false],
        'card' => ['label' => 'Card', 'online' => false],
    ],

    'uploads' => [
        'image_max_kb' => 4096,
        'receipt_max_kb' => 8192,
        'apk_max_kb' => 204800,
    ],

    'public_order_rate_per_minute' => (int) env('KBI_PUBLIC_ORDER_RATE', 6),
];
