-- LOCAL DEVELOPMENT ONLY. Seeds a demo shop `demo-cafe-01` in MySQL
-- matching `supabase/dev/demo_shop.sql`.
SET NAMES utf8mb4;
USE `kbi_menu`;

INSERT IGNORE INTO `owners` (`id`, `email`)
VALUES ('d0d0d0d0-0000-4000-8000-000000000001', 'demo-owner@example.com');

INSERT INTO `shops` (`id`, `owner_id`, `public_id`, `name`)
VALUES (
  'd0d0d0d0-0000-4000-8000-000000000002',
  'd0d0d0d0-0000-4000-8000-000000000001',
  'demo-cafe-01',
  'Sokha Café'
)
ON DUPLICATE KEY UPDATE
  `name` = VALUES(`name`);

INSERT INTO `shop_menus` (`shop_id`, `menu`, `version`, `published_at`)
VALUES (
  'd0d0d0d0-0000-4000-8000-000000000002',
  CAST('{
    "categories": [
      {"id": "coffee", "name": {"km": "កាហ្វេ", "en": "Coffee"}, "visible": true},
      {"id": "tea", "name": {"km": "តែ", "en": "Tea"}, "visible": true},
      {"id": "food", "name": {"km": "អាហារ", "en": "Food"}, "visible": true}
    ],
    "items": [
      {"id": "iced-milk-coffee", "categoryId": "coffee",
       "name": {"km": "កាហ្វេទឹកដោះគោទឹកកក", "en": "Iced milk coffee"},
       "description": {"km": "កាហ្វេខ្មែរ ជាមួយទឹកដោះគោខាប់", "en": "Khmer coffee with condensed milk"},
       "imageUrl": "/samples/menu_iced_milk_coffee.jpg",
       "priceCents": 150, "available": true, "published": true,
       "groups": [
         {"id": "size", "name": {"km": "ទំហំ", "en": "Size"}, "minSelect": 1, "maxSelect": 1,
          "choices": [
            {"id": "s", "name": {"km": "តូច", "en": "Small"}, "priceDeltaCents": 0, "isDefault": true},
            {"id": "m", "name": {"km": "មធ្យម", "en": "Medium"}, "priceDeltaCents": 25},
            {"id": "l", "name": {"km": "ធំ", "en": "Large"}, "priceDeltaCents": 50}]},
         {"id": "sugar", "name": {"km": "ស្ករ", "en": "Sugar"}, "minSelect": 1, "maxSelect": 1,
          "choices": [
            {"id": "0", "name": {"km": "0%", "en": "0%"}, "priceDeltaCents": 0},
            {"id": "50", "name": {"km": "50%", "en": "50%"}, "priceDeltaCents": 0},
            {"id": "100", "name": {"km": "100%", "en": "100%"}, "priceDeltaCents": 0, "isDefault": true}]},
         {"id": "extras", "name": {"km": "បន្ថែម", "en": "Extras"}, "minSelect": 0, "maxSelect": 2,
          "choices": [
            {"id": "shot", "name": {"km": "កាហ្វេបន្ថែម", "en": "Extra espresso"}, "priceDeltaCents": 50},
            {"id": "milk", "name": {"km": "ទឹកដោះគោបន្ថែម", "en": "Extra milk"}, "priceDeltaCents": 25}]}]},
      {"id": "latte", "categoryId": "coffee", "name": {"km": "ឡាតេ", "en": "Latte"},
       "imageUrl": "/samples/menu_latte.jpg",
       "priceCents": 225, "available": false, "groups": []},
      {"id": "lemon-tea", "categoryId": "tea", "name": {"km": "តែក្រូចឆ្មា", "en": "Lemon tea"},
       "imageUrl": "/samples/menu_lemon_tea.jpg",
       "priceCents": 125, "groups": []},
      {"id": "num-pang", "categoryId": "food", "name": {"km": "នំបុ័ងសាច់", "en": "Num pang sandwich"},
       "description": {"km": "នំបុ័ងបារាំង សាច់ ត្រសក់ជ្រក់", "en": "Baguette with pork and pickles"},
       "imageUrl": "/samples/menu_num_pang.jpg",
       "priceCents": 200, "groups": []}
    ]
  }' AS JSON),
  1,
  CURRENT_TIMESTAMP(3)
)
ON DUPLICATE KEY UPDATE
  `menu` = VALUES(`menu`),
  `published_at` = VALUES(`published_at`);

INSERT INTO `shop_tables` (`shop_id`, `id`, `name`, `active`, `token_hash`)
VALUES
  ('d0d0d0d0-0000-4000-8000-000000000002', 't1', '1', 1, UNHEX(SHA2('DemoTable1DemoTable1_1', 256))),
  ('d0d0d0d0-0000-4000-8000-000000000002', 't2', '2', 1, UNHEX(SHA2('DemoTable2DemoTable2_2', 256)))
ON DUPLICATE KEY UPDATE
  `name` = VALUES(`name`),
  `active` = VALUES(`active`),
  `token_hash` = VALUES(`token_hash`);
