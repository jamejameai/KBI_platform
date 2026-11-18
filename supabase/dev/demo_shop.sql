-- LOCAL DEVELOPMENT ONLY. Creates a demo owner, shop, menu and two tables so
-- the customer web menu can be tried without the app:
--   docker exec -i supabase_db_kbi psql -U postgres < supabase/dev/demo_shop.sql
-- Then open: http://127.0.0.1:8787/m/demo-cafe-01?t=DemoTable1DemoTable1_1
-- Never run against a production database.
begin;
insert into auth.users (id, email)
values ('d0d0d0d0-0000-4000-8000-000000000001', 'demo-owner@example.com')
on conflict (id) do nothing;

insert into public.shops (owner_id, public_id, name)
values ('d0d0d0d0-0000-4000-8000-000000000001', 'demo-cafe-01', 'Sokha Café')
on conflict (public_id) do nothing;

select set_config('request.jwt.claims',
  '{"sub": "d0d0d0d0-0000-4000-8000-000000000001", "role": "authenticated"}', true);

select public.publish_menu($json${
  "categories": [
    {"id": "coffee", "name": {"km": "កាហ្វេ", "en": "Coffee"}, "visible": true},
    {"id": "tea", "name": {"km": "តែ", "en": "Tea"}, "visible": true},
    {"id": "food", "name": {"km": "អាហារ", "en": "Food"}, "visible": true}
  ],
  "items": [
    {"id": "iced-milk-coffee", "categoryId": "coffee",
     "name": {"km": "កាហ្វេទឹកដោះគោទឹកកក", "en": "Iced milk coffee"},
     "description": {"km": "កាហ្វេខ្មែរ ជាមួយទឹកដោះគោខាប់", "en": "Khmer coffee with condensed milk"},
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
     "priceCents": 225, "available": false, "groups": []},
    {"id": "lemon-tea", "categoryId": "tea", "name": {"km": "តែក្រូចឆ្មា", "en": "Lemon tea"},
     "priceCents": 125, "groups": []},
    {"id": "num-pang", "categoryId": "food", "name": {"km": "នំបុ័ងសាច់", "en": "Num pang sandwich"},
     "description": {"km": "នំបុ័ងបារាំង សាច់ ត្រសក់ជ្រក់", "en": "Baguette with pork and pickles"},
     "priceCents": 200, "groups": []}
  ]}$json$::jsonb, $json$[
  {"id": "t1", "name": "1", "active": true, "qrToken": "DemoTable1DemoTable1_1"},
  {"id": "t2", "name": "2", "active": true, "qrToken": "DemoTable2DemoTable2_2"}
]$json$::jsonb);
commit;
