-- KBI Digital Menu: online QR / web ordering.
--
-- Design rules
-- * Every row belongs to one shop; owners only ever see their own shop (RLS).
-- * Customers (anon) have NO table access at all. They can only call the
--   public functions below, which validate everything server-side.
-- * Prices are always computed here from the published menu. Totals sent by
--   a client are never accepted.
-- * Table QR tokens are stored only as SHA-256 hashes.
-- * Money is integer US cents.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------- tables

create table public.shops (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  public_id text not null unique check (public_id ~ '^[A-Za-z0-9_-]{8,32}$'),
  name text not null default '' check (char_length(name) <= 120),
  ordering_open boolean not null default true,
  khr_per_usd integer not null default 4000 check (khr_per_usd between 1000 and 10000),
  max_qr_orders_per_window integer not null default 5
    check (max_qr_orders_per_window between 1 and 50),
  max_online_orders_per_window integer not null default 30
    check (max_online_orders_per_window between 1 and 500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index shops_owner_idx on public.shops (owner_id);

-- The menu exactly as the owner's app published it (same JSON as the app).
create table public.shop_menus (
  shop_id uuid primary key references public.shops (id) on delete cascade,
  menu jsonb not null,
  version integer not null default 1,
  published_at timestamptz not null default now()
);

create table public.shop_tables (
  shop_id uuid not null references public.shops (id) on delete cascade,
  id text not null check (id ~ '^[A-Za-z0-9_-]{1,64}$'),
  name text not null check (char_length(name) between 1 and 60),
  active boolean not null default true,
  token_hash bytea not null,
  primary key (shop_id, id),
  unique (shop_id, token_hash)
);

create table public.shop_day_counters (
  shop_id uuid not null references public.shops (id) on delete cascade,
  business_day date not null,
  last_number integer not null,
  primary key (shop_id, business_day)
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops (id) on delete cascade,
  number integer not null check (number > 0),
  business_day date not null,
  source text not null check (source in ('tableQr', 'online', 'staff')),
  fulfillment text not null check (fulfillment in ('dineIn', 'takeaway')),
  table_id text,
  table_name text,
  lines jsonb not null,
  total_cents bigint not null check (total_cents >= 0),
  note text not null default '' check (char_length(note) <= 200),
  customer_name text not null default '' check (char_length(customer_name) <= 60),
  customer_phone text not null default '' check (customer_phone ~ '^[0-9+ ]{0,20}$'),
  status text not null default 'newOrder' check (status in (
    'newOrder', 'accepted', 'rejected', 'preparing', 'ready', 'served',
    'completed', 'cancelled')),
  payment_status text not null default 'unpaid'
    check (payment_status in ('unpaid', 'paid')),
  payment_method text check (payment_method in ('cash', 'khqrCheckedByStaff')),
  idempotency_key text not null check (idempotency_key ~ '^[A-Za-z0-9_-]{16,64}$'),
  tracking_token text not null unique
    default encode(extensions.gen_random_bytes(16), 'hex'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (shop_id, idempotency_key),
  unique (shop_id, business_day, number)
);
create index orders_shop_created_idx on public.orders (shop_id, created_at desc);
create index orders_shop_updated_idx on public.orders (shop_id, updated_at desc);
create index orders_open_idx on public.orders (shop_id)
  where status not in ('completed', 'rejected', 'cancelled');
create index orders_table_recent_idx on public.orders (shop_id, table_id, created_at);

-- Immutable status history.
create table public.order_events (
  id bigint generated always as identity primary key,
  order_id uuid not null references public.orders (id) on delete cascade,
  shop_id uuid not null references public.shops (id) on delete cascade,
  status text not null,
  actor uuid,
  at timestamptz not null default now()
);
create index order_events_order_idx on public.order_events (order_id, id);

-- ------------------------------------------------------------------ RLS

alter table public.shops enable row level security;
alter table public.shop_menus enable row level security;
alter table public.shop_tables enable row level security;
alter table public.shop_day_counters enable row level security;
alter table public.orders enable row level security;
alter table public.order_events enable row level security;

-- Owners may READ their own rows. All writes go through the functions below.
create policy shops_owner_read on public.shops
  for select to authenticated using (owner_id = (select auth.uid()));
create policy menus_owner_read on public.shop_menus
  for select to authenticated using (shop_id in (
    select id from public.shops where owner_id = (select auth.uid())));
create policy tables_owner_read on public.shop_tables
  for select to authenticated using (shop_id in (
    select id from public.shops where owner_id = (select auth.uid())));
create policy orders_owner_read on public.orders
  for select to authenticated using (shop_id in (
    select id from public.shops where owner_id = (select auth.uid())));
create policy events_owner_read on public.order_events
  for select to authenticated using (shop_id in (
    select id from public.shops where owner_id = (select auth.uid())));

revoke all on public.shops, public.shop_menus, public.shop_tables,
  public.shop_day_counters, public.orders, public.order_events
  from anon, authenticated;
grant select on public.shops, public.shop_menus, public.shop_tables,
  public.orders, public.order_events to authenticated;

-- Live order updates for the owner's app (RLS applies to realtime too).
alter publication supabase_realtime add table public.orders;

-- -------------------------------------------------------------- helpers

create or replace function public.kbi_is_int(j jsonb, lo bigint, hi bigint)
returns boolean language sql immutable set search_path = '' as $$
  select coalesce(jsonb_typeof(j) = 'number'
    and j::text ~ '^-?[0-9]{1,12}$'
    and (j::text)::bigint between lo and hi, false);
$$;

create or replace function public.kbi_can_transition(
  p_from text, p_to text, p_fulfillment text)
returns boolean language sql immutable set search_path = '' as $$
  select case
    when p_to = 'served' and p_fulfillment <> 'dineIn' then false
    when p_from = 'newOrder' then p_to in ('accepted', 'rejected', 'cancelled')
    when p_from = 'accepted' then p_to in ('preparing', 'ready', 'cancelled')
    when p_from = 'preparing' then p_to in ('ready', 'cancelled')
    when p_from = 'ready' then p_to in ('served', 'completed', 'cancelled')
    when p_from = 'served' then p_to = 'completed'
    else false
  end;
$$;

-- Checks the shape of a menu published by the app.
create or replace function public.kbi_validate_menu(p_menu jsonb)
returns void language plpgsql immutable set search_path = '' as $$
declare
  c jsonb; i jsonb; g jsonb; ch jsonb;
  v_cat_ids text[] := '{}';
  v_item_ids text[] := '{}';
  v_ids text[];
begin
  if jsonb_typeof(p_menu) is distinct from 'object'
     or jsonb_typeof(p_menu -> 'categories') is distinct from 'array'
     or jsonb_typeof(p_menu -> 'items') is distinct from 'array'
     or jsonb_array_length(p_menu -> 'categories') > 200
     or jsonb_array_length(p_menu -> 'items') > 1000
     or octet_length(p_menu::text) > 2000000 then
    raise exception 'kbi:invalidMenu';
  end if;
  for c in select * from jsonb_array_elements(p_menu -> 'categories') loop
    if jsonb_typeof(c -> 'id') is distinct from 'string'
       or jsonb_typeof(c -> 'name') is distinct from 'object'
       or (c ->> 'id') = any (v_cat_ids) then
      raise exception 'kbi:invalidMenu';
    end if;
    v_cat_ids := v_cat_ids || (c ->> 'id');
  end loop;
  for i in select * from jsonb_array_elements(p_menu -> 'items') loop
    if jsonb_typeof(i -> 'id') is distinct from 'string'
       or (i ->> 'id') = any (v_item_ids)
       or not ((i ->> 'categoryId') = any (v_cat_ids))
       or jsonb_typeof(i -> 'name') is distinct from 'object'
       or not public.kbi_is_int(i -> 'priceCents', 0, 100000000)
       or jsonb_typeof(coalesce(i -> 'groups', '[]')) <> 'array'
       or jsonb_array_length(coalesce(i -> 'groups', '[]')) > 20 then
      raise exception 'kbi:invalidMenu';
    end if;
    v_item_ids := v_item_ids || (i ->> 'id');
    v_ids := '{}';
    for g in select * from jsonb_array_elements(coalesce(i -> 'groups', '[]')) loop
      if jsonb_typeof(g -> 'id') is distinct from 'string'
         or (g ->> 'id') = any (v_ids)
         or not public.kbi_is_int(g -> 'minSelect', 0, 50)
         or not public.kbi_is_int(g -> 'maxSelect', 1, 50)
         or (g ->> 'minSelect')::int > (g ->> 'maxSelect')::int
         or jsonb_typeof(g -> 'choices') is distinct from 'array'
         or jsonb_array_length(g -> 'choices') not between 1 and 50
         or (g ->> 'minSelect')::int > jsonb_array_length(g -> 'choices') then
        raise exception 'kbi:invalidMenu';
      end if;
      v_ids := v_ids || (g ->> 'id');
      for ch in select * from jsonb_array_elements(g -> 'choices') loop
        if jsonb_typeof(ch -> 'id') is distinct from 'string'
           or not public.kbi_is_int(ch -> 'priceDeltaCents', 0, 100000000) then
          raise exception 'kbi:invalidMenu';
        end if;
      end loop;
    end loop;
  end loop;
end;
$$;

-- Prices order lines from a menu. Mirrors OrderEngine.priceLine in the app.
-- p_lines: [{itemId, quantity, choices: {groupId: [choiceId]}, note}]
-- returns {lines: [...snapshot...], total: cents}
create or replace function public.kbi_price_lines(p_menu jsonb, p_lines jsonb)
returns jsonb language plpgsql stable set search_path = '' as $$
declare
  v_line jsonb; v_item jsonb; v_cat jsonb; v_group jsonb; v_choice jsonb;
  v_choices jsonb; v_ids jsonb; v_id text; v_key text;
  v_qty int; v_note text; v_unit bigint; v_total bigint := 0;
  v_opts jsonb; v_out jsonb := '[]';
begin
  if jsonb_typeof(p_lines) is distinct from 'array'
     or jsonb_array_length(p_lines) = 0 then
    raise exception 'kbi:emptyOrder';
  end if;
  if jsonb_array_length(p_lines) > 50 then
    raise exception 'kbi:tooManyLines';
  end if;

  for v_line in select * from jsonb_array_elements(p_lines) loop
    v_item := null;
    v_cat := null;
    if jsonb_typeof(v_line) is distinct from 'object'
       or jsonb_typeof(v_line -> 'itemId') is distinct from 'string' then
      raise exception 'kbi:itemNotFound';
    end if;
    if not public.kbi_is_int(v_line -> 'quantity', 1, 99) then
      raise exception 'kbi:invalidQuantity';
    end if;
    v_qty := (v_line ->> 'quantity')::int;
    if v_line ? 'note' and jsonb_typeof(v_line -> 'note') is distinct from 'string' then
      raise exception 'kbi:noteTooLong';
    end if;
    v_note := btrim(coalesce(v_line ->> 'note', ''));
    if char_length(v_note) > 200 then
      raise exception 'kbi:noteTooLong';
    end if;

    select e into v_item from jsonb_array_elements(p_menu -> 'items') e
      where e ->> 'id' = v_line ->> 'itemId' limit 1;
    select e into v_cat from jsonb_array_elements(p_menu -> 'categories') e
      where e ->> 'id' = v_item ->> 'categoryId' limit 1;
    -- Hidden items / categories are treated as not existing.
    if v_item is null or v_cat is null
       or not coalesce((v_item ->> 'published')::boolean, true)
       or not coalesce((v_cat ->> 'visible')::boolean, true) then
      raise exception 'kbi:itemNotFound';
    end if;
    if not coalesce((v_item ->> 'available')::boolean, true) then
      raise exception 'kbi:itemUnavailable';
    end if;

    v_choices := coalesce(v_line -> 'choices', '{}');
    if jsonb_typeof(v_choices) is distinct from 'object' then
      raise exception 'kbi:optionInvalid';
    end if;
    -- Every requested group must exist on the item.
    for v_key in select jsonb_object_keys(v_choices) loop
      if not exists (select 1 from jsonb_array_elements(coalesce(v_item -> 'groups', '[]')) g
                     where g ->> 'id' = v_key) then
        raise exception 'kbi:optionInvalid';
      end if;
    end loop;

    v_unit := (v_item ->> 'priceCents')::bigint;
    v_opts := '[]';
    for v_group in select * from jsonb_array_elements(coalesce(v_item -> 'groups', '[]')) loop
      v_ids := coalesce(v_choices -> (v_group ->> 'id'), '[]');
      if jsonb_typeof(v_ids) is distinct from 'array'
         or exists (select 1 from jsonb_array_elements(v_ids) x
                    where jsonb_typeof(x) <> 'string')
         or (select count(distinct x) from jsonb_array_elements_text(v_ids) x)
            <> jsonb_array_length(v_ids) then
        raise exception 'kbi:optionInvalid';
      end if;
      if jsonb_array_length(v_ids) < (v_group ->> 'minSelect')::int then
        raise exception 'kbi:optionMissing';
      end if;
      if jsonb_array_length(v_ids) > (v_group ->> 'maxSelect')::int then
        raise exception 'kbi:tooManyOptions';
      end if;
      for v_id in select * from jsonb_array_elements_text(v_ids) loop
        v_choice := null;
        select e into v_choice from jsonb_array_elements(v_group -> 'choices') e
          where e ->> 'id' = v_id limit 1;
        if v_choice is null then
          raise exception 'kbi:optionInvalid';
        end if;
        if not coalesce((v_choice ->> 'available')::boolean, true) then
          raise exception 'kbi:optionUnavailable';
        end if;
        v_unit := v_unit + (v_choice ->> 'priceDeltaCents')::bigint;
        v_opts := v_opts || jsonb_build_object(
          'groupId', v_group ->> 'id',
          'choiceId', v_id,
          'groupName', v_group -> 'name',
          'choiceName', v_choice -> 'name',
          'priceDeltaCents', (v_choice ->> 'priceDeltaCents')::bigint);
      end loop;
    end loop;

    v_out := v_out || jsonb_build_array(jsonb_strip_nulls(jsonb_build_object(
      'itemId', v_item ->> 'id',
      'name', v_item -> 'name',
      'basePriceCents', (v_item ->> 'priceCents')::bigint,
      'quantity', v_qty,
      'options', v_opts,
      'note', v_note,
      'productId', v_item ->> 'productId')));
    v_total := v_total + v_unit * v_qty;
  end loop;

  return jsonb_build_object('lines', v_out, 'total', v_total);
end;
$$;

create or replace function public.kbi_next_number(p_shop uuid, p_day date)
returns integer language sql volatile set search_path = '' as $$
  insert into public.shop_day_counters as c (shop_id, business_day, last_number)
  values (p_shop, p_day, 1)
  on conflict (shop_id, business_day)
    do update set last_number = c.last_number + 1
  returning last_number;
$$;

-- Full order as the owner's app reads it (same field names as MenuOrder).
create or replace function public.kbi_order_json(o public.orders)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'id', o.id,
    'number', o.number,
    'source', o.source,
    'fulfillment', o.fulfillment,
    'lines', o.lines,
    'createdAt', o.created_at,
    'updatedAt', o.updated_at,
    'idempotencyKey', o.idempotency_key,
    'tableId', o.table_id,
    'tableName', o.table_name,
    'note', o.note,
    'customerName', o.customer_name,
    'customerPhone', o.customer_phone,
    'status', o.status,
    'paymentStatus', o.payment_status,
    'paymentMethod', o.payment_method,
    'history', coalesce((
      select jsonb_agg(jsonb_build_object('status', e.status, 'at', e.at) order by e.id)
      from public.order_events e where e.order_id = o.id), '[]'));
$$;

-- What a customer gets back after ordering.
create or replace function public.kbi_receipt(o public.orders, p_duplicate boolean)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'number', o.number,
    'trackingToken', o.tracking_token,
    'status', o.status,
    'totalCents', o.total_cents,
    'duplicate', p_duplicate);
$$;

create or replace function public.kbi_my_shop_id()
returns uuid language sql stable security definer set search_path = '' as $$
  select id from public.shops where owner_id = auth.uid() limit 1;
$$;

create or replace function public.kbi_shop_json(s public.shops)
returns jsonb language sql stable set search_path = '' as $$
  select jsonb_build_object(
    'publicId', s.public_id,
    'name', s.name,
    'orderingOpen', s.ordering_open,
    'khrPerUsd', s.khr_per_usd);
$$;

-- -------------------------------------------------- owner functions (auth)

-- Creates the signed-in owner's shop (or returns the existing one).
create or replace function public.create_my_shop(p_name text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_shop public.shops;
begin
  if auth.uid() is null then raise exception 'kbi:notAuthorized'; end if;
  select * into v_shop from public.shops where owner_id = auth.uid() limit 1;
  if not found then
    insert into public.shops (owner_id, public_id, name)
    values (auth.uid(),
            translate(encode(extensions.gen_random_bytes(9), 'base64'), '+/', '-_'),
            left(btrim(coalesce(p_name, '')), 120))
    returning * into v_shop;
  end if;
  return public.kbi_shop_json(v_shop);
end;
$$;

create or replace function public.my_shop()
returns jsonb language sql stable security definer set search_path = '' as $$
  select public.kbi_shop_json(s) from public.shops s
  where s.owner_id = auth.uid() limit 1;
$$;

create or replace function public.update_my_shop(
  p_name text default null,
  p_ordering_open boolean default null,
  p_khr_per_usd integer default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_shop public.shops;
begin
  update public.shops set
    name = coalesce(left(btrim(p_name), 120), name),
    ordering_open = coalesce(p_ordering_open, ordering_open),
    khr_per_usd = coalesce(p_khr_per_usd, khr_per_usd),
    updated_at = now()
  where owner_id = auth.uid()
  returning * into v_shop;
  if not found then raise exception 'kbi:notAuthorized'; end if;
  return public.kbi_shop_json(v_shop);
end;
$$;

-- Replaces the shop's public menu and tables in one transaction.
-- p_tables: [{id, name, active, qrToken}]
create or replace function public.publish_menu(p_menu jsonb, p_tables jsonb)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_shop uuid := public.kbi_my_shop_id();
  v_t jsonb;
  v_version int;
  v_at timestamptz;
begin
  if v_shop is null then raise exception 'kbi:notAuthorized'; end if;
  perform public.kbi_validate_menu(p_menu);
  if jsonb_typeof(p_tables) is distinct from 'array'
     or jsonb_array_length(p_tables) > 300 then
    raise exception 'kbi:invalidMenu';
  end if;
  for v_t in select * from jsonb_array_elements(p_tables) loop
    if jsonb_typeof(v_t -> 'id') is distinct from 'string'
       or (v_t ->> 'id') !~ '^[A-Za-z0-9_-]{1,64}$'
       or char_length(coalesce(v_t ->> 'name', '')) not between 1 and 60
       or jsonb_typeof(v_t -> 'active') is distinct from 'boolean'
       or coalesce(v_t ->> 'qrToken', '') !~ '^[A-Za-z0-9_-]{22}$' then
      raise exception 'kbi:invalidMenu';
    end if;
  end loop;

  delete from public.shop_tables where shop_id = v_shop;
  insert into public.shop_tables (shop_id, id, name, active, token_hash)
  select v_shop, x.e ->> 'id', x.e ->> 'name', (x.e ->> 'active')::boolean,
         extensions.digest(x.e ->> 'qrToken', 'sha256')
  from jsonb_array_elements(p_tables) as x(e);

  -- Only keep what the public menu needs.
  insert into public.shop_menus as m (shop_id, menu)
  values (v_shop, jsonb_build_object(
            'categories', p_menu -> 'categories',
            'items', p_menu -> 'items'))
  on conflict (shop_id) do update
    set menu = excluded.menu, version = m.version + 1, published_at = now()
  returning version, published_at into v_version, v_at;

  return jsonb_build_object('version', v_version, 'publishedAt', v_at);
end;
$$;

-- Orders the app must show: everything open, plus anything changed since
-- p_since (so finished orders also sync).
create or replace function public.my_orders(p_since timestamptz default null)
returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_agg(public.kbi_order_json(o) order by o.created_at), '[]')
  from (
    select * from public.orders
    where shop_id = public.kbi_my_shop_id()
      and (status not in ('completed', 'rejected', 'cancelled')
           or updated_at > coalesce(p_since, now() - interval '1 day'))
    order by created_at desc
    limit 300
  ) o;
$$;

create or replace function public.set_order_status(
  p_order_id uuid, p_status text, p_payment_method text default null)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_order public.orders;
begin
  select * into v_order from public.orders
  where id = p_order_id and shop_id = public.kbi_my_shop_id()
  for update;
  if not found then raise exception 'kbi:notAuthorized'; end if;
  if not public.kbi_can_transition(v_order.status, p_status, v_order.fulfillment) then
    raise exception 'kbi:invalidTransition';
  end if;
  if p_status = 'completed'
     and coalesce(p_payment_method, '') not in ('cash', 'khqrCheckedByStaff') then
    raise exception 'kbi:paymentMethodRequired';
  end if;
  update public.orders set
    status = p_status,
    payment_status = case when p_status = 'completed' then 'paid' else payment_status end,
    payment_method = case when p_status = 'completed' then p_payment_method else payment_method end,
    updated_at = now()
  where id = v_order.id
  returning * into v_order;
  insert into public.order_events (order_id, shop_id, status, actor)
  values (v_order.id, v_order.shop_id, p_status, auth.uid());
  return public.kbi_order_json(v_order);
end;
$$;

-- Staff take an order in the app; same engine as customer orders.
create or replace function public.place_staff_order(
  p_idempotency_key text,
  p_lines jsonb,
  p_fulfillment text default 'takeaway',
  p_table_id text default null,
  p_note text default '',
  p_customer_name text default '')
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  v_shop public.shops;
  v_menu jsonb;
  v_table public.shop_tables;
  v_priced jsonb;
  v_day date := (now() at time zone 'Asia/Phnom_Penh')::date;
  v_order public.orders;
begin
  select * into v_shop from public.shops where owner_id = auth.uid() limit 1;
  if not found then raise exception 'kbi:notAuthorized'; end if;
  if p_idempotency_key is null or p_idempotency_key !~ '^[A-Za-z0-9_-]{16,64}$' then
    raise exception 'kbi:invalidKey';
  end if;
  select * into v_order from public.orders
  where shop_id = v_shop.id and idempotency_key = p_idempotency_key;
  if found then return public.kbi_order_json(v_order) || '{"duplicate": true}'; end if;
  if not v_shop.ordering_open then raise exception 'kbi:orderingClosed'; end if;
  if coalesce(p_fulfillment, '') not in ('dineIn', 'takeaway') then
    raise exception 'kbi:invalidKey';
  end if;
  if char_length(coalesce(p_note, '')) > 200
     or char_length(coalesce(p_customer_name, '')) > 60 then
    raise exception 'kbi:noteTooLong';
  end if;
  select menu into v_menu from public.shop_menus where shop_id = v_shop.id;
  if not found then raise exception 'kbi:menuNotPublished'; end if;
  if p_table_id is not null then
    select * into v_table from public.shop_tables
    where shop_id = v_shop.id and id = p_table_id;
    if not found then raise exception 'kbi:tableInvalid'; end if;
    if not v_table.active then raise exception 'kbi:tableInactive'; end if;
  end if;
  v_priced := public.kbi_price_lines(v_menu, p_lines);

  insert into public.orders (shop_id, number, business_day, source, fulfillment,
    table_id, table_name, lines, total_cents, note, customer_name, status,
    idempotency_key)
  values (v_shop.id, public.kbi_next_number(v_shop.id, v_day), v_day, 'staff',
    p_fulfillment, v_table.id, v_table.name, v_priced -> 'lines',
    (v_priced ->> 'total')::bigint, btrim(coalesce(p_note, '')),
    btrim(coalesce(p_customer_name, '')), 'accepted', p_idempotency_key)
  returning * into v_order;
  insert into public.order_events (order_id, shop_id, status, actor) values
    (v_order.id, v_shop.id, 'newOrder', auth.uid()),
    (v_order.id, v_shop.id, 'accepted', auth.uid());
  return public.kbi_order_json(v_order) || '{"duplicate": false}';
end;
$$;

-- ------------------------------------------------ public functions (anon)

-- The customer menu. Hidden items, stock links and photo paths are removed.
create or replace function public.get_public_menu(
  p_public_id text, p_table_token text default null)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  v_shop public.shops;
  v_menu jsonb;
  v_table public.shop_tables;
  v_cats jsonb;
  v_items jsonb;
begin
  select * into v_shop from public.shops where public_id = p_public_id;
  if not found then raise exception 'kbi:shopNotFound'; end if;
  select menu into v_menu from public.shop_menus where shop_id = v_shop.id;
  if not found then raise exception 'kbi:menuNotPublished'; end if;

  if coalesce(p_table_token, '') <> '' then
    select * into v_table from public.shop_tables
    where shop_id = v_shop.id
      and token_hash = extensions.digest(p_table_token, 'sha256');
  end if;

  select coalesce(jsonb_agg(jsonb_build_object('id', c ->> 'id', 'name', c -> 'name')
                            order by ord), '[]')
  into v_cats
  from jsonb_array_elements(v_menu -> 'categories') with ordinality as x(c, ord)
  where coalesce((c ->> 'visible')::boolean, true);

  select coalesce(jsonb_agg(jsonb_build_object(
           'id', i ->> 'id',
           'categoryId', i ->> 'categoryId',
           'name', i -> 'name',
           'description', coalesce(i -> 'description', '{}'),
           'priceCents', (i ->> 'priceCents')::bigint,
           'available', coalesce((i ->> 'available')::boolean, true),
           'groups', coalesce(i -> 'groups', '[]')) order by ord), '[]')
  into v_items
  from jsonb_array_elements(v_menu -> 'items') with ordinality as x(i, ord)
  where coalesce((i ->> 'published')::boolean, true)
    and exists (select 1 from jsonb_array_elements(v_cats) c
                where c ->> 'id' = i ->> 'categoryId');

  return jsonb_build_object(
    'shop', public.kbi_shop_json(v_shop),
    'table', case when v_table.id is null then null
                  else jsonb_build_object('name', v_table.name, 'active', v_table.active) end,
    'tableTokenValid', coalesce(p_table_token, '') = '' or v_table.id is not null,
    'categories', v_cats,
    'items', v_items);
end;
$$;

-- A customer places an order from the web menu.
-- With p_table_token: a dine-in order for that table (from the QR code).
-- Without: an online pickup order (name required).
create or replace function public.place_order(
  p_public_id text,
  p_idempotency_key text,
  p_lines jsonb,
  p_table_token text default null,
  p_note text default '',
  p_customer_name text default '',
  p_customer_phone text default '')
returns jsonb language plpgsql volatile security definer set search_path = '' as $$
declare
  v_shop public.shops;
  v_menu jsonb;
  v_table public.shop_tables;
  v_existing public.orders;
  v_order public.orders;
  v_priced jsonb;
  v_source text;
  v_recent int;
  v_day date := (now() at time zone 'Asia/Phnom_Penh')::date;
  v_phone text := btrim(regexp_replace(coalesce(p_customer_phone, ''), '\s+', ' ', 'g'));
begin
  select * into v_shop from public.shops where public_id = p_public_id;
  if not found then raise exception 'kbi:shopNotFound'; end if;
  if p_idempotency_key is null or p_idempotency_key !~ '^[A-Za-z0-9_-]{16,64}$' then
    raise exception 'kbi:invalidKey';
  end if;
  -- A retry of the same checkout returns the original order.
  select * into v_existing from public.orders
  where shop_id = v_shop.id and idempotency_key = p_idempotency_key;
  if found then return public.kbi_receipt(v_existing, true); end if;

  if not v_shop.ordering_open then raise exception 'kbi:orderingClosed'; end if;
  if char_length(coalesce(p_note, '')) > 200
     or char_length(coalesce(p_customer_name, '')) > 60 then
    raise exception 'kbi:noteTooLong';
  end if;
  if v_phone !~ '^[0-9+ ]{0,20}$' then raise exception 'kbi:invalidPhone'; end if;
  select menu into v_menu from public.shop_menus where shop_id = v_shop.id;
  if not found then raise exception 'kbi:menuNotPublished'; end if;

  if coalesce(p_table_token, '') <> '' then
    -- The table comes ONLY from the secret QR token.
    v_source := 'tableQr';
    select * into v_table from public.shop_tables
    where shop_id = v_shop.id
      and token_hash = extensions.digest(p_table_token, 'sha256');
    if not found then raise exception 'kbi:tableInvalid'; end if;
    if not v_table.active then raise exception 'kbi:tableInactive'; end if;
    -- Serialise orders per table so the rate limit count is exact.
    perform pg_advisory_xact_lock(hashtextextended(v_shop.id::text || ':' || v_table.id, 0));
    select count(*) into v_recent from public.orders
    where shop_id = v_shop.id and table_id = v_table.id and source = 'tableQr'
      and created_at > now() - interval '10 minutes';
    if v_recent >= v_shop.max_qr_orders_per_window then
      raise exception 'kbi:rateLimited';
    end if;
  else
    v_source := 'online';
    if btrim(coalesce(p_customer_name, '')) = '' then
      raise exception 'kbi:nameRequired';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(v_shop.id::text || ':online', 0));
    select count(*) into v_recent from public.orders
    where shop_id = v_shop.id and source = 'online'
      and created_at > now() - interval '10 minutes';
    if v_recent >= v_shop.max_online_orders_per_window then
      raise exception 'kbi:rateLimited';
    end if;
  end if;

  v_priced := public.kbi_price_lines(v_menu, p_lines);

  begin
    insert into public.orders (shop_id, number, business_day, source, fulfillment,
      table_id, table_name, lines, total_cents, note, customer_name,
      customer_phone, idempotency_key)
    values (v_shop.id, public.kbi_next_number(v_shop.id, v_day), v_day, v_source,
      case when v_source = 'tableQr' then 'dineIn' else 'takeaway' end,
      v_table.id, v_table.name, v_priced -> 'lines',
      (v_priced ->> 'total')::bigint, btrim(coalesce(p_note, '')),
      btrim(coalesce(p_customer_name, '')), v_phone, p_idempotency_key)
    returning * into v_order;
  exception when unique_violation then
    -- Two identical submissions raced; return the one that won.
    select * into v_existing from public.orders
    where shop_id = v_shop.id and idempotency_key = p_idempotency_key;
    if found then return public.kbi_receipt(v_existing, true); end if;
    raise;
  end;
  insert into public.order_events (order_id, shop_id, status)
  values (v_order.id, v_shop.id, 'newOrder');
  return public.kbi_receipt(v_order, false);
end;
$$;

-- Order progress for the customer who holds the tracking token.
create or replace function public.get_order_status(p_tracking_token text)
returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'shopName', s.name,
    'number', o.number,
    'status', o.status,
    'fulfillment', o.fulfillment,
    'tableName', o.table_name,
    'totalCents', o.total_cents,
    'createdAt', o.created_at,
    'updatedAt', o.updated_at,
    'lines', (select coalesce(jsonb_agg(jsonb_build_object(
                'name', l -> 'name',
                'quantity', l -> 'quantity',
                'options', (select coalesce(jsonb_agg(op -> 'choiceName'), '[]')
                            from jsonb_array_elements(l -> 'options') op),
                'note', l -> 'note')), '[]')
              from jsonb_array_elements(o.lines) l))
  from public.orders o join public.shops s on s.id = o.shop_id
  where p_tracking_token ~ '^[0-9a-f]{32}$' and o.tracking_token = p_tracking_token;
$$;

-- --------------------------------------------------------------- grants

revoke execute on all functions in schema public from public, anon, authenticated;

grant execute on function
  public.get_public_menu(text, text),
  public.place_order(text, text, jsonb, text, text, text, text),
  public.get_order_status(text)
to anon, authenticated;

grant execute on function
  public.create_my_shop(text),
  public.my_shop(),
  public.update_my_shop(text, boolean, integer),
  public.publish_menu(jsonb, jsonb),
  public.my_orders(timestamptz),
  public.set_order_status(uuid, text, text),
  public.place_staff_order(text, jsonb, text, text, text, text)
to authenticated;

-- RLS policies and owner functions call this.
grant execute on function public.kbi_my_shop_id() to authenticated;
