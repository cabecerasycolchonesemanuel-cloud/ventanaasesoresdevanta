-- Run this script in Supabase SQL Editor for the dedicated sales-advisor portal.
-- Public sign-ups should be disabled; invite advisors from Authentication > Users.

create table if not exists public.leads (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  phone text,
  product text not null,
  size text,
  status text not null default 'Nuevo'
    check (status in ('Nuevo', 'Contactado', 'Cotización enviada', 'Ganado', 'Perdido')),
  next_followup date,
  notes text,
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now()
);

create table if not exists public.quotes (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,
  product text not null,
  size text,
  details text,
  amount numeric(12, 2) check (amount is null or amount >= 0),
  status text not null default 'Borrador'
    check (status in ('Borrador', 'Enviada', 'Aceptada', 'Rechazada')),
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now()
);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,
  product text not null,
  amount numeric(12, 2) not null check (amount >= 0),
  commission numeric(12, 2) not null default 0 check (commission >= 0),
  sale_date date not null default current_date,
  created_by uuid not null default auth.uid() references auth.users (id),
  created_at timestamptz not null default now()
);

create or replace function public.manage_record_creator()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    new.created_by := (select auth.uid());
  elsif new.created_by is distinct from old.created_by then
    raise exception 'Record creator cannot be changed';
  end if;
  return new;
end;
$$;

drop trigger if exists leads_manage_record_creator on public.leads;
create trigger leads_manage_record_creator
  before insert or update on public.leads
  for each row execute function public.manage_record_creator();

drop trigger if exists quotes_manage_record_creator on public.quotes;
create trigger quotes_manage_record_creator
  before insert or update on public.quotes
  for each row execute function public.manage_record_creator();

drop trigger if exists sales_manage_record_creator on public.sales;
create trigger sales_manage_record_creator
  before insert or update on public.sales
  for each row execute function public.manage_record_creator();

alter table public.leads enable row level security;
alter table public.quotes enable row level security;
alter table public.sales enable row level security;

revoke all on public.leads, public.quotes, public.sales from anon, public;
grant select, insert, update, delete on public.leads, public.quotes, public.sales to authenticated;

drop policy if exists "Invited advisors manage shared leads" on public.leads;
create policy "Invited advisors manage shared leads"
  on public.leads for all to authenticated
  using (true) with check (true);

drop policy if exists "Invited advisors manage shared quotes" on public.quotes;
create policy "Invited advisors manage shared quotes"
  on public.quotes for all to authenticated
  using (true) with check (true);

drop policy if exists "Invited advisors manage shared sales" on public.sales;
create policy "Invited advisors manage shared sales"
  on public.sales for all to authenticated
  using (true) with check (true);

create index if not exists leads_created_at_idx on public.leads (created_at desc);
create index if not exists leads_followup_idx on public.leads (next_followup);
create index if not exists quotes_created_at_idx on public.quotes (created_at desc);
create index if not exists sales_created_at_idx on public.sales (created_at desc);
create index if not exists sales_sale_date_idx on public.sales (sale_date desc);
