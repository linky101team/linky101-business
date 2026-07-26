-- ============================================================
-- LinkY101 — "profiles" table setup for real Supabase Auth
-- Run this once in your Supabase project's SQL Editor
-- (Dashboard -> SQL Editor -> New query -> paste -> Run)
-- ============================================================

create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid unique references auth.users(id) on delete cascade,
  name text not null,
  email text not null,
  role text not null check (role in ('founder', 'mentor', 'ambassador', 'school')),
  role_color text,
  initials text,
  bio text default '',
  location text default '',
  idea text default '',
  inspire text default '',
  age int,
  school_name text,
  org text,
  title text,
  linkedin text,
  parent_email text,
  status text not null default 'active' check (status in ('active', 'pending', 'pending_consent')),
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- Anyone (including the feed, discover pages, etc.) can read profiles.
create policy "Profiles are viewable by everyone"
  on public.profiles
  for select
  to anon, authenticated
  using (true);

-- A logged-in user can create their own profile row (auth_user_id must match their session).
create policy "Users can insert their own profile"
  on public.profiles
  for insert
  to authenticated
  with check (auth.uid() = auth_user_id);

-- Under-16 signups have no Supabase Auth account yet, so they submit anonymously
-- as a "pending_consent" row with no auth_user_id attached.
create policy "Anyone can submit an under-16 consent application"
  on public.profiles
  for insert
  to anon, authenticated
  with check (status = 'pending_consent' and auth_user_id is null);

-- A logged-in user can update their own profile row.
create policy "Users can update their own profile"
  on public.profiles
  for update
  to authenticated
  using (auth.uid() = auth_user_id);
