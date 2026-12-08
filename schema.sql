-- =====================================================================
-- DBS Quest — Supabase schema (run once in the SQL editor of a new project)
-- =====================================================================

-- 1. Profiles: one row per user (created automatically on sign-up)
create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  email       text not null,
  name        text not null default '',
  org         text not null default '',
  rejection_rate_band  text,
  rejection_rate_exact numeric check (rejection_rate_exact is null or (rejection_rate_exact >= 0 and rejection_rate_exact <= 100)),
  rejection_rate_at    timestamptz,
  is_admin    boolean not null default false,
  created_at  timestamptz not null default now()
);

-- Emails listed here become admins automatically when they sign up
create table if not exists public.admin_emails ( email text primary key );

-- 2. Game progress: whole saved state per user (levels, stars, certificate)
create table if not exists public.progress (
  user_id    uuid primary key references public.profiles(id) on delete cascade,
  state      jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- 3. Attempts: one row per finished level, for reporting
create table if not exists public.attempts (
  id          bigint generated always as identity primary key,
  user_id     uuid not null references public.profiles(id) on delete cascade,
  level       int  not null,
  played_at   timestamptz not null default now(),
  seconds     int,
  mcq         int,
  game        int,
  overall     int,
  passed      boolean,
  lives       int,
  answers     jsonb,
  game_detail jsonb
);
create index if not exists attempts_user_idx on public.attempts(user_id, played_at desc);

-- 4. App settings readable by everyone (e.g. the partner logo for demos)
create table if not exists public.app_settings (
  key        text primary key,
  value      text,
  updated_at timestamptz not null default now()
);

-- ---------- helper: is the current user an admin? ----------
create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce((select is_admin from public.profiles where id = auth.uid()), false);
$$;

-- ---------- create profile on sign-up ----------
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, email, name, org, is_admin)
  values (new.id, lower(new.email),
          coalesce(new.raw_user_meta_data->>'name',''),
          coalesce(new.raw_user_meta_data->>'org',''),
          exists(select 1 from public.admin_emails a where a.email = lower(new.email)));
  return new;
end $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- Row Level Security ----------
alter table public.profiles     enable row level security;
alter table public.progress     enable row level security;
alter table public.attempts     enable row level security;
alter table public.app_settings enable row level security;
alter table public.admin_emails enable row level security;

-- profiles: see/edit yourself; admins see everyone
drop policy if exists "profiles self read"  on public.profiles;
drop policy if exists "profiles self update" on public.profiles;
create policy "profiles self read"   on public.profiles for select to authenticated using (id = auth.uid() or public.is_admin());
create policy "profiles self update" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
-- users may only change these columns (never is_admin / email)
revoke update on public.profiles from authenticated;
grant  update (name, org, rejection_rate_band, rejection_rate_exact, rejection_rate_at) on public.profiles to authenticated;

-- progress: your own row; admins read all
drop policy if exists "progress own" on public.progress;
drop policy if exists "progress admin read" on public.progress;
create policy "progress own"        on public.progress for all    to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "progress admin read" on public.progress for select to authenticated using (public.is_admin());

-- attempts: insert/read your own; admins read all
drop policy if exists "attempts own insert" on public.attempts;
drop policy if exists "attempts read" on public.attempts;
create policy "attempts own insert" on public.attempts for insert to authenticated with check (user_id = auth.uid());
create policy "attempts read"       on public.attempts for select to authenticated using (user_id = auth.uid() or public.is_admin());

-- app settings: anyone can read; only admins write
drop policy if exists "settings read" on public.app_settings;
drop policy if exists "settings admin write" on public.app_settings;
create policy "settings read"        on public.app_settings for select to anon, authenticated using (true);
create policy "settings admin write" on public.app_settings for all    to authenticated using (public.is_admin()) with check (public.is_admin());

-- admin_emails: admins only
drop policy if exists "admin emails admin" on public.admin_emails;
create policy "admin emails admin" on public.admin_emails for all to authenticated using (public.is_admin()) with check (public.is_admin());

-- =====================================================================
-- Make someone an admin (run after they have registered):
--   update public.profiles set is_admin = true where email = 'you@example.com';
-- or, before they register:
--   insert into public.admin_emails(email) values ('you@example.com');
-- =====================================================================
