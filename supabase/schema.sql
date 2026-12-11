-- Quick Market initial schema proposal.
-- Generate a timestamped migration with `supabase migration new marketplace_core`,
-- move this SQL into that generated file, and test locally before applying remotely.

create extension if not exists pgcrypto;
create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  locale text not null default 'uk' check (locale in ('uk','en','ru')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name jsonb not null,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  developer_id uuid not null references auth.users(id) on delete restrict,
  category_id uuid references public.categories(id) on delete set null,
  slug text not null unique,
  title text not null,
  summary text not null default '',
  description text not null default '',
  product_type text not null check (product_type in ('template','extension','module','service')),
  status text not null default 'draft' check (status in ('draft','published','archived')),
  price numeric(12,2) not null default 0 check (price >= 0),
  currency char(3) not null default 'USD',
  cover_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  published_at timestamptz
);
create index if not exists products_public_catalog_idx on public.products(status, category_id, created_at desc);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references auth.users(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending','paid','cancelled','refunded')),
  currency char(3) not null,
  subtotal numeric(12,2) not null check (subtotal >= 0),
  total numeric(12,2) not null check (total >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists orders_customer_created_idx on public.orders(customer_id, created_at desc);

create table if not exists public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete restrict,
  title_snapshot text not null,
  unit_price numeric(12,2) not null check (unit_price >= 0),
  quantity integer not null check (quantity between 1 and 20),
  line_total numeric(12,2) not null check (line_total >= 0),
  created_at timestamptz not null default now()
);
create index if not exists order_items_order_idx on public.order_items(order_id);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete restrict,
  provider text not null,
  provider_payment_id text,
  status text not null default 'pending' check (status in ('pending','succeeded','failed','refunded')),
  amount numeric(12,2) not null check (amount >= 0),
  currency char(3) not null,
  event_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique(provider, provider_payment_id),
  unique(provider, event_id)
);

create table if not exists public.licenses (
  id uuid primary key default gen_random_uuid(),
  order_item_id uuid not null unique references public.order_items(id) on delete restrict,
  customer_id uuid not null references auth.users(id) on delete restrict,
  product_id uuid not null references public.products(id) on delete restrict,
  license_key_hash text not null unique,
  status text not null default 'active' check (status in ('active','revoked','expired')),
  issued_at timestamptz not null default now(),
  expires_at timestamptz
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  actor_id uuid references auth.users(id) on delete set null,
  action text not null,
  entity_type text not null,
  entity_id text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.payments enable row level security;
alter table public.licenses enable row level security;
alter table public.audit_logs enable row level security;

create policy profiles_select_own on public.profiles for select to authenticated
  using ((select auth.uid()) = id);
create policy profiles_insert_own on public.profiles for insert to authenticated
  with check ((select auth.uid()) = id);
create policy profiles_update_own on public.profiles for update to authenticated
  using ((select auth.uid()) = id) with check ((select auth.uid()) = id);

create policy categories_read_active on public.categories for select to anon, authenticated
  using (is_active = true);

create policy products_read_published_or_own on public.products for select to anon, authenticated
  using (status = 'published' or developer_id = (select auth.uid()));
create policy products_developer_insert_draft on public.products for insert to authenticated
  with check (developer_id = (select auth.uid()) and status = 'draft');
create policy products_developer_update_draft on public.products for update to authenticated
  using (developer_id = (select auth.uid()) and status = 'draft')
  with check (developer_id = (select auth.uid()) and status = 'draft');

create policy orders_read_own on public.orders for select to authenticated
  using (customer_id = (select auth.uid()));
create policy order_items_read_own_order on public.order_items for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id and o.customer_id = (select auth.uid())));
create policy payments_read_own_order on public.payments for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id and o.customer_id = (select auth.uid())));
create policy licenses_read_own on public.licenses for select to authenticated
  using (customer_id = (select auth.uid()));

-- Privileged writes to orders/order_items/payments/licenses/audit_logs are server/RPC-only.
-- Browser roles receive SELECT only on customer-owned records.
grant select on public.categories, public.products to anon, authenticated;
-- RLS policies below constrain developers to their own draft products.
grant insert, update on public.products to authenticated;
grant select, insert, update on public.profiles to authenticated;
grant select on public.orders, public.order_items, public.payments, public.licenses to authenticated;

create or replace function private.create_marketplace_order(p_product_id uuid, p_quantity integer default 1)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_product public.products%rowtype;
  v_order_id uuid;
  v_total numeric(12,2);
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;
  if p_quantity is null or p_quantity < 1 or p_quantity > 20 then
    raise exception 'Quantity must be between 1 and 20' using errcode = '22023';
  end if;

  select * into v_product from public.products
  where id = p_product_id and status = 'published' for share;
  if not found then
    raise exception 'Product not found or unavailable' using errcode = 'P0002';
  end if;
  if v_product.developer_id = v_user_id then
    raise exception 'Self-purchase is not allowed' using errcode = '22023';
  end if;

  v_total := round(v_product.price * p_quantity, 2);
  insert into public.orders(customer_id, currency, subtotal, total)
    values (v_user_id, v_product.currency, v_total, v_total) returning id into v_order_id;
  insert into public.order_items(order_id, product_id, title_snapshot, unit_price, quantity, line_total)
    values (v_order_id, v_product.id, v_product.title, v_product.price, p_quantity, v_total);
  return v_order_id;
end;
$$;

revoke all on function private.create_marketplace_order(uuid, integer) from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function private.create_marketplace_order(uuid, integer) to authenticated;

-- PostgREST-facing wrapper. The privileged implementation remains in the non-exposed
-- private schema; the wrapper itself runs as invoker and is callable only by signed-in users.
create or replace function public.create_marketplace_order(p_product_id uuid, p_quantity integer default 1)
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.create_marketplace_order(p_product_id, p_quantity);
$$;
revoke all on function public.create_marketplace_order(uuid, integer) from public, anon;
grant execute on function public.create_marketplace_order(uuid, integer) to authenticated;
