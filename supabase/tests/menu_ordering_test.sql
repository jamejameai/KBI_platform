-- pgTAP tests for the Digital Menu backend. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
select no_plan();

-- ------------------------------------------------------------------ setup
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'owner-a@example.com'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'owner-b@example.com');

-- Menu used by shop A (same JSON shape the app publishes).
select set_config('test.menu', $json${
  "categories": [
    {"id": "c1", "name": {"km": "ភេសជ្ជៈ", "en": "Drinks"}, "visible": true},
    {"id": "c2", "name": {"km": "", "en": "Secret"}, "visible": false}
  ],
  "items": [
    {"id": "latte", "categoryId": "c1", "name": {"km": "ឡាតេ", "en": "Latte"},
     "priceCents": 225, "available": true, "published": true,
     "photoFile": "item_1.jpg", "productId": "p-latte",
     "groups": [
       {"id": "sugar", "name": {"en": "Sugar"}, "minSelect": 1, "maxSelect": 1,
        "choices": [{"id": "s0", "name": {"en": "0%"}, "priceDeltaCents": 0},
                    {"id": "s100", "name": {"en": "100%"}, "priceDeltaCents": 0}]},
       {"id": "extras", "name": {"en": "Extras"}, "minSelect": 0, "maxSelect": 2,
        "choices": [{"id": "shot", "name": {"en": "Shot"}, "priceDeltaCents": 50},
                    {"id": "milk", "name": {"en": "Milk"}, "priceDeltaCents": 25},
                    {"id": "cream", "name": {"en": "Cream"}, "priceDeltaCents": 75,
                     "available": false}]}]},
    {"id": "mocha", "categoryId": "c1", "name": {"en": "Mocha"}, "priceCents": 250,
     "available": false, "groups": []},
    {"id": "draft", "categoryId": "c1", "name": {"en": "Draft"}, "priceCents": 100,
     "published": false, "groups": []},
    {"id": "hidden", "categoryId": "c2", "name": {"en": "Hidden"}, "priceCents": 100,
     "groups": []},
    {"id": "water", "categoryId": "c1", "name": {"en": "Water"}, "priceCents": 50,
     "productId": "p-water", "groups": []}
  ]}$json$, false);

select set_config('test.tables', $json$[
  {"id": "t1", "name": "1", "active": true, "qrToken": "Tok1Tok1Tok1Tok1Tok1_1"},
  {"id": "t2", "name": "2", "active": false, "qrToken": "Tok2Tok2Tok2Tok2Tok2_2"}
]$json$, false);

-- Latte, 0% sugar, shot + milk, x2  =>  (225 + 50 + 25) * 2 = 600
select set_config('test.lines', $json$[
  {"itemId": "latte", "quantity": 2, "note": "less ice",
   "choices": {"sugar": ["s0"], "extras": ["shot", "milk"]},
   "totalCents": 1, "priceCents": 1, "unitPriceCents": 1}
]$json$, false);

-- Helper used by the customer tests (runs with the caller's role).
create schema kbi_test;
create function kbi_test.order_with(p_lines text,
  p_token text default 'Tok1Tok1Tok1Tok1Tok1_1',
  p_key text default null, p_name text default '')
returns jsonb language sql as $$
  select public.place_order(current_setting('test.pub_a'),
    coalesce(p_key, 'key-' || md5(random()::text)), p_lines::jsonb, p_token, '', p_name);
$$;
grant usage on schema kbi_test to anon, authenticated;
grant execute on all functions in schema kbi_test to anon, authenticated;

-- ------------------------------------------------- owner A sets up a shop
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "role": "authenticated"}', true);

select set_config('test.pub_a', public.create_my_shop('Shop A') ->> 'publicId', false);
select is(public.create_my_shop('Again') ->> 'publicId', current_setting('test.pub_a'),
  'create_my_shop is idempotent per owner');
select ok(current_setting('test.pub_a') ~ '^[A-Za-z0-9_-]{12}$', 'public id is url-safe');

select throws_ok(
  $$select public.publish_menu('{"categories": [], "items": [{"id": "x"}]}', '[]')$$,
  'P0001', 'kbi:invalidMenu', 'malformed menu is refused');
select throws_ok(
  format($$select public.publish_menu(%L, '[]')$$,
    jsonb_set(current_setting('test.menu')::jsonb, '{items,0,priceCents}', '-5')),
  'P0001', 'kbi:invalidMenu', 'negative price is refused');
select throws_ok(
  $$select public.publish_menu('{"categories": [], "items": []}',
      '[{"id": "t1", "name": "1", "active": true, "qrToken": "short"}]')$$,
  'P0001', 'kbi:invalidMenu', 'weak table token is refused');

select is((public.publish_menu(current_setting('test.menu')::jsonb,
                               current_setting('test.tables')::jsonb) ->> 'version')::int,
  1, 'menu published');

-- ------------------------------------------------------- owner B (empty)
select set_config('request.jwt.claims',
  '{"sub": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb", "role": "authenticated"}', true);
select set_config('test.pub_b', public.create_my_shop('Shop B') ->> 'publicId', false);
select isnt(current_setting('test.pub_b'), current_setting('test.pub_a'),
  'each owner gets their own shop');

-- ------------------------------------------------------------ customer
reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);

-- No direct table access at all.
select throws_ok('select * from public.orders', '42501', null, 'anon cannot read orders');
select throws_ok('select * from public.shops', '42501', null, 'anon cannot read shops');
select throws_ok('select * from public.shop_tables', '42501', null, 'anon cannot read tables');
select throws_ok('select * from public.shop_menus', '42501', null, 'anon cannot read raw menus');
select throws_ok($$insert into public.orders (shop_id) values (gen_random_uuid())$$,
  '42501', null, 'anon cannot insert orders directly');
select throws_ok($$select public.publish_menu('{}', '[]')$$, '42501', null,
  'anon cannot publish menus');
select throws_ok($$select public.my_orders()$$, '42501', null, 'anon cannot list orders');
select throws_ok($$select public.kbi_price_lines('{}', '[]')$$, '42501', null,
  'internal helpers are not callable');

-- Public menu hides drafts, hidden categories, stock links and photo paths.
select set_config('test.public', public.get_public_menu(current_setting('test.pub_a'),
  'Tok1Tok1Tok1Tok1Tok1_1')::text, false);
select is(jsonb_array_length(current_setting('test.public')::jsonb -> 'categories'), 1,
  'hidden category not shown');
select is((select array_agg(i ->> 'id' order by i ->> 'id')
           from jsonb_array_elements(current_setting('test.public')::jsonb -> 'items') i),
  array['latte', 'mocha', 'water'], 'only published items in visible categories');
select ok(current_setting('test.public') not like '%productId%'
          and current_setting('test.public') not like '%photoFile%'
          and current_setting('test.public') not like '%Tok1Tok1%',
  'no stock ids, photo paths or tokens leak');
select is(current_setting('test.public')::jsonb #>> '{table,name}', '1', 'table recognised');
select is((public.get_public_menu(current_setting('test.pub_a'), 'Forged0000000000000000')
           ->> 'tableTokenValid')::boolean, false, 'forged token is not a table');
select throws_ok(format('select public.get_public_menu(%L)', current_setting('test.pub_b')),
  'P0001', 'kbi:menuNotPublished', 'unpublished shop has no menu');

-- Place an order from table 1's QR code. Client totals are ignored.
select set_config('test.r1', public.place_order(
  current_setting('test.pub_a'), 'checkout-key-0000001',
  current_setting('test.lines')::jsonb, 'Tok1Tok1Tok1Tok1Tok1_1', 'Window seat')::text, false);
select is((current_setting('test.r1')::jsonb ->> 'totalCents')::int, 600,
  'server prices the order from the menu');
select is((current_setting('test.r1')::jsonb ->> 'number')::int, 1, 'first ticket is #1');
select is(current_setting('test.r1')::jsonb ->> 'status', 'newOrder', 'starts as new');
select is((current_setting('test.r1')::jsonb ->> 'duplicate')::boolean, false, 'not a duplicate');

-- Same checkout again: same order, no new row.
select is(public.place_order(current_setting('test.pub_a'), 'checkout-key-0000001',
  current_setting('test.lines')::jsonb, 'Tok1Tok1Tok1Tok1Tok1_1')
  ->> 'trackingToken', current_setting('test.r1')::jsonb ->> 'trackingToken',
  'retry returns the original order');

-- Validation errors.
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]', 'Forged0000000000000000')$$,
  'P0001', 'kbi:tableInvalid', 'forged QR token');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]', 'Tok2Tok2Tok2Tok2Tok2_2')$$,
  'P0001', 'kbi:tableInactive', 'inactive table');
select throws_ok($$select kbi_test.order_with('[{"itemId":"mocha","quantity":1}]')$$,
  'P0001', 'kbi:itemUnavailable', 'sold out item');
select throws_ok($$select kbi_test.order_with('[{"itemId":"draft","quantity":1}]')$$,
  'P0001', 'kbi:itemNotFound', 'draft item');
select throws_ok($$select kbi_test.order_with('[{"itemId":"hidden","quantity":1}]')$$,
  'P0001', 'kbi:itemNotFound', 'item in hidden category');
select throws_ok($$select kbi_test.order_with('[{"itemId":"ghost","quantity":1}]')$$,
  'P0001', 'kbi:itemNotFound', 'unknown item');
select throws_ok($$select kbi_test.order_with('[{"itemId":"latte","quantity":1}]')$$,
  'P0001', 'kbi:optionMissing', 'required option missing');
select throws_ok($$select kbi_test.order_with('[{"itemId":"latte","quantity":1,"choices":{"sugar":["s0","s100"]}}]')$$,
  'P0001', 'kbi:tooManyOptions', 'too many choices');
select throws_ok($$select kbi_test.order_with('[{"itemId":"latte","quantity":1,"choices":{"sugar":["s0"],"extras":["cream"]}}]')$$,
  'P0001', 'kbi:optionUnavailable', 'unavailable choice');
select throws_ok($$select kbi_test.order_with('[{"itemId":"latte","quantity":1,"choices":{"sugar":["s0"],"extras":["shot","shot"]}}]')$$,
  'P0001', 'kbi:optionInvalid', 'duplicate choice');
select throws_ok($$select kbi_test.order_with('[{"itemId":"latte","quantity":1,"choices":{"sugar":["s0"],"hack":["x"]}}]')$$,
  'P0001', 'kbi:optionInvalid', 'unknown option group');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":0}]')$$,
  'P0001', 'kbi:invalidQuantity', 'zero quantity');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1.5}]')$$,
  'P0001', 'kbi:invalidQuantity', 'fractional quantity');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":100}]')$$,
  'P0001', 'kbi:invalidQuantity', 'quantity over 99');
select throws_ok($$select kbi_test.order_with('[]')$$,
  'P0001', 'kbi:emptyOrder', 'empty order');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]', null)$$,
  'P0001', 'kbi:nameRequired', 'online pickup needs a name');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]', p_key => 'short')$$,
  'P0001', 'kbi:invalidKey', 'bad idempotency key');
select throws_ok($$select public.place_order('nope-nope-nope', 'checkout-key-0000009', '[]')$$,
  'P0001', 'kbi:shopNotFound', 'unknown shop');

-- Online pickup order (no table).
select is(kbi_test.order_with('[{"itemId":"water","quantity":3}]', null, null, 'Dara') ->> 'totalCents',
  '150', 'online pickup order');

-- Rate limit: 5 QR orders per table per 10 minutes (1 placed so far).
select lives_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]') from generate_series(1, 4)$$,
  'four more orders are fine');
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]')$$,
  'P0001', 'kbi:rateLimited', 'sixth order from one table is limited');

-- Tracking.
select set_config('test.track', public.get_order_status(
  current_setting('test.r1')::jsonb ->> 'trackingToken')::text, false);
select is(current_setting('test.track')::jsonb ->> 'status', 'newOrder', 'customer can track');
select is(current_setting('test.track')::jsonb ->> 'tableName', '1', 'tracking shows table');
select ok(current_setting('test.track') not like '%productId%', 'tracking hides stock ids');
select is(public.get_order_status('00000000000000000000000000000000'), null, 'unknown token');
select is(public.get_order_status($$' or 1=1 --$$), null, 'junk token');

-- ------------------------------------------------- owner B: isolation
reset role;
select set_config('test.order_a', (select id::text from public.orders
  where tracking_token = current_setting('test.r1')::jsonb ->> 'trackingToken'), false);
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub": "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb", "role": "authenticated"}', true);
select is((select count(*) from public.orders), 0::bigint, 'B cannot see A''s orders');
select is((select count(*) from public.order_events), 0::bigint, 'B cannot see A''s history');
select is((select count(*) from public.shops), 1::bigint, 'B sees only own shop');
select is((select count(*) from public.shop_tables), 0::bigint, 'B cannot see A''s tables');
select is((select count(*) from public.shop_menus), 0::bigint, 'B cannot see A''s menu');
select is(jsonb_array_length(public.my_orders()), 0, 'B''s order list is empty');
select throws_ok(format($$select public.set_order_status(%L, 'accepted')$$,
    current_setting('test.order_a')),
  'P0001', 'kbi:notAuthorized', 'B cannot change A''s order');
select throws_ok($$update public.orders set total_cents = 0$$, '42501', null,
  'owners cannot update orders directly');
select throws_ok($$delete from public.orders$$, '42501', null,
  'owners cannot delete orders directly');
select throws_ok($$select public.place_staff_order('staff-key-00000001', '[{"itemId":"water","quantity":1}]')$$,
  'P0001', 'kbi:menuNotPublished', 'B has no menu yet');

-- ------------------------------------------------- owner A: workflow
select set_config('request.jwt.claims',
  '{"sub": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "role": "authenticated"}', true);
select is(jsonb_array_length(public.my_orders()), 6, 'A sees all 6 of its orders');
select is((select count(*) from public.orders), 6::bigint, 'A can read own orders (RLS)');
select ok((select bool_and(lines::text like '%productId%') from public.orders
           where lines::text like '%latte%'), 'owner gets stock ids for linking');

select throws_ok(format($$select public.set_order_status(%L, 'ready')$$, current_setting('test.order_a')),
  'P0001', 'kbi:invalidTransition', 'cannot skip from new to ready');
select is(public.set_order_status(current_setting('test.order_a')::uuid, 'accepted') ->> 'status',
  'accepted', 'accept');
select is(public.set_order_status(current_setting('test.order_a')::uuid, 'preparing') ->> 'status',
  'preparing', 'prepare');
select is(public.set_order_status(current_setting('test.order_a')::uuid, 'ready') ->> 'status',
  'ready', 'ready');
select throws_ok(format($$select public.set_order_status(%L, 'completed')$$, current_setting('test.order_a')),
  'P0001', 'kbi:paymentMethodRequired', 'completing needs a payment method');
select is(public.set_order_status(current_setting('test.order_a')::uuid, 'served') ->> 'status',
  'served', 'served');
select set_config('test.done', public.set_order_status(
  current_setting('test.order_a')::uuid, 'completed', 'cash')::text, false);
select is(current_setting('test.done')::jsonb ->> 'paymentStatus', 'paid', 'paid on completion');
select is(jsonb_array_length(current_setting('test.done')::jsonb -> 'history'), 6,
  'full status history kept');
select throws_ok(format($$select public.set_order_status(%L, 'cancelled')$$, current_setting('test.order_a')),
  'P0001', 'kbi:invalidTransition', 'completed is final');

-- Takeaway orders can't be "served".
select set_config('test.online_id', (select id::text from public.orders where source = 'online'), false);
select lives_ok(format($$select public.set_order_status(%L, 'accepted')$$, current_setting('test.online_id')), 'accept online');
select lives_ok(format($$select public.set_order_status(%L, 'ready')$$, current_setting('test.online_id')), 'online ready');
select throws_ok(format($$select public.set_order_status(%L, 'served')$$, current_setting('test.online_id')),
  'P0001', 'kbi:invalidTransition', 'takeaway cannot be served');

-- Staff orders use the same engine and start accepted.
select set_config('test.staff', public.place_staff_order('staff-key-00000001',
  '[{"itemId":"water","quantity":2}]', 'dineIn', 't1')::text, false);
select is(current_setting('test.staff')::jsonb ->> 'status', 'accepted', 'staff order accepted');
select is((current_setting('test.staff')::jsonb ->> 'number')::int, 7, 'numbers continue');
select is(public.place_staff_order('staff-key-00000001', '[{"itemId":"water","quantity":2}]',
  'dineIn', 't1') ->> 'id', current_setting('test.staff')::jsonb ->> 'id',
  'staff order is idempotent');
select throws_ok($$select public.place_staff_order('staff-key-00000002',
  '[{"itemId":"water","quantity":1}]', 'dineIn', 't2')$$,
  'P0001', 'kbi:tableInactive', 'staff cannot order for an inactive table');

-- Pausing ordering.
select lives_ok($$select public.update_my_shop(p_ordering_open => false)$$, 'pause ordering');
reset role;
set local role anon;
select set_config('request.jwt.claims', '{"role": "anon"}', true);
select throws_ok($$select kbi_test.order_with('[{"itemId":"water","quantity":1}]', null, null, 'Dara')$$,
  'P0001', 'kbi:orderingClosed', 'paused shop refuses orders');

-- ------------------------------------------------------ storage checks
reset role;
select is((select count(*) from public.shop_tables
           where token_hash = extensions.digest('Tok1Tok1Tok1Tok1Tok1_1', 'sha256')), 1::bigint,
  'token stored as a hash');
select is((select count(*) from public.shop_tables t
           where t::text like '%Tok1Tok1%'), 0::bigint, 'raw token never stored');
select is((select count(distinct number) from public.orders
           where shop_id = (select id from public.shops where public_id = current_setting('test.pub_a'))),
  7::bigint, 'ticket numbers are unique per shop and day');
select ok(not exists (select 1 from pg_tables where schemaname = 'public' and not rowsecurity),
  'RLS is enabled on every public table');

select * from finish();
rollback;
