-- ALYEH'S COMPANY: run this whole script in Supabase SQL Editor.
create extension if not exists pgcrypto;
create table if not exists public.admin_users (
  email text primary key,
  created_at timestamptz not null default now()
);
alter table public.admin_users enable row level security;
create policy "admins can read their own admin record" on public.admin_users
 for select to authenticated using (lower(email)=lower(auth.jwt()->>'email'));

create table if not exists public.orders (
  id text primary key,
  customer_name text not null,
  contact text not null,
  service text not null,
  design text not null,
  details text not null,
  deadline date,
  budget numeric,
  status text not null default 'Pending' check (status in ('Pending','In progress','Completed','Cancelled')),
  owner_message text not null default '',
  created_at timestamptz not null default now()
);
alter table public.orders enable row level security;
create policy "anyone can submit an order" on public.orders
 for insert to anon, authenticated with check (
   status='Pending' and owner_message=''
 );
create policy "admins can read orders" on public.orders
 for select to authenticated using (
   exists (select 1 from public.admin_users a where lower(a.email)=lower(auth.jwt()->>'email'))
);
create policy "admins can update orders" on public.orders
 for update to authenticated using (
   exists (select 1 from public.admin_users a where lower(a.email)=lower(auth.jwt()->>'email'))
) with check (
   exists (select 1 from public.admin_users a where lower(a.email)=lower(auth.jwt()->>'email'))
);
create policy "admins can delete orders" on public.orders
 for delete to authenticated using (
   exists (select 1 from public.admin_users a where lower(a.email)=lower(auth.jwt()->>'email'))
);

-- Public order tracking only returns limited fields when both order ID and
-- the customer's contact value match. It never exposes the full order list.
create or replace function public.track_order(p_id text, p_contact text)
returns table(order_id text, design text, status text, owner_message text, created_at timestamptz)
language sql stable security definer set search_path=public
as $$
  select o.id, o.design, o.status, o.owner_message, o.created_at
  from public.orders o
  where upper(o.id)=upper(trim(p_id))
    and lower(trim(o.contact))=lower(trim(p_contact))
  limit 1;
$$;
revoke all on function public.track_order(text,text) from public;
grant execute on function public.track_order(text,text) to anon, authenticated;
grant usage on schema public to anon, authenticated;
grant insert on public.orders to anon, authenticated;
