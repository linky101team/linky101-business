-- ============================================================
-- LinkY101 — profile.html support
-- Run this once in your Supabase project's SQL Editor, AFTER
-- supabase_profiles_setup.sql has already been run.
-- ============================================================

-- Lets users list skills on their profile (shown + editable on profile.html)
alter table public.profiles add column if not exists skills text[] default '{}'::text[];

-- Backs the "Connect" button on other people's profiles
create table if not exists public.connections (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'declined')),
  created_at timestamptz not null default now(),
  unique (requester_id, recipient_id)
);

alter table public.connections enable row level security;

-- Only the two people involved in a connection can see it exists.
create policy "Participants can view their own connections"
  on public.connections
  for select
  to authenticated
  using (
    requester_id in (select id from public.profiles where auth_user_id = auth.uid())
    or recipient_id in (select id from public.profiles where auth_user_id = auth.uid())
  );

-- A logged-in user can only send a connection request as themselves.
create policy "Users can send connection requests as themselves"
  on public.connections
  for insert
  to authenticated
  with check (
    requester_id in (select id from public.profiles where auth_user_id = auth.uid())
  );
