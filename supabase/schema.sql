-- Labour Attendance Book: Supabase database setup
-- Run this whole file once in Supabase: Dashboard -> SQL Editor -> New query -> paste -> Run.
-- Safe to run again (it skips what already exists).

-- 1. Who is admin. Only users listed here can read or change any data.
create table if not exists public.admins (
  user_id uuid primary key references auth.users (id) on delete cascade,
  added_at timestamptz not null default now()
);
alter table public.admins enable row level security;
-- (no policies on admins: nobody can read or change it from the app)

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.admins where user_id = auth.uid());
$$;
revoke all on function public.is_admin() from public;
grant execute on function public.is_admin() to authenticated;

-- 2. Settings + worker list (one row, id = 'main')
create table if not exists public.app_config (
  id text primary key,
  data jsonb not null,
  updated_at timestamptz not null default now()
);

-- 3. One row per date: that day's attendance and payments.
--    Money is stored in paise (integer), times as HH:MM.
create table if not exists public.days (
  d text primary key check (d ~ '^\d{4}-\d{2}-\d{2}$'),
  data jsonb not null,
  updated_at timestamptz not null default now()
);

-- 4. History: every change or delete keeps the OLD version here, so nothing is ever lost.
create table if not exists public.history (
  id bigint generated always as identity primary key,
  table_name text not null,
  row_key text not null,
  old_data jsonb,
  action text not null,
  changed_by uuid,
  changed_at timestamptz not null default now()
);

create or replace function public.keep_history()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.history (table_name, row_key, old_data, action, changed_by)
  values (tg_table_name,
          case when tg_table_name = 'days' then old.d else old.id end,
          old.data, tg_op, auth.uid());
  return case when tg_op = 'DELETE' then old else new end;
end;
$$;

drop trigger if exists days_history on public.days;
create trigger days_history before update or delete on public.days
  for each row execute function public.keep_history();
drop trigger if exists config_history on public.app_config;
create trigger config_history before update or delete on public.app_config
  for each row execute function public.keep_history();

-- 5. Security: only admins can read/write. Everyone else sees nothing.
alter table public.app_config enable row level security;
alter table public.days enable row level security;
alter table public.history enable row level security;

drop policy if exists "admin all" on public.app_config;
create policy "admin all" on public.app_config for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "admin all" on public.days;
create policy "admin all" on public.days for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists "admin read" on public.history;
create policy "admin read" on public.history for select to authenticated
  using (public.is_admin());

-- Table access for logged-in users (the policies above still limit it to admins only).
-- Anonymous visitors get no access at all.
grant select, insert, update, delete on public.app_config to authenticated;
grant select, insert, update, delete on public.days to authenticated;
grant select on public.history to authenticated;
revoke all on public.app_config, public.days, public.history, public.admins from anon;

-- Keep-awake check used by the daily GitHub job (.github/workflows/keep-supabase-awake.yml).
-- Returns 1 and reads no data, so it is safe for the public key.
create or replace function public.keepalive()
returns integer
language sql
stable
as $$ select 1; $$;
grant execute on function public.keepalive() to anon;

-- 6. AFTER you create your admin login (Authentication -> Users -> Add user),
--    run this line with YOUR email to make that login the admin:
--
--    insert into public.admins (user_id)
--    select id from auth.users where email = 'your-email@example.com'
--    on conflict do nothing;
