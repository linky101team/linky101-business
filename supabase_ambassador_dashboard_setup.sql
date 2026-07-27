-- ============================================================
-- LinkY101 — ambassador-dashboard.html support
-- Run this once in your Supabase project's SQL Editor, AFTER
-- supabase_profiles_setup.sql has already been run.
--
-- These back the "Events Attended" and "Topics Covered" stats on
-- the ambassador dashboard. There's no management UI for them yet
-- (that would live on ambassador-events.html / ambassador-topics.html,
-- which are still static mockups), so counts will read as 0 until
-- rows are added directly or that UI gets built.
-- ============================================================

create table if not exists public.ambassador_events (
  id uuid primary key default gen_random_uuid(),
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  event_date date,
  created_at timestamptz not null default now()
);

create table if not exists public.ambassador_topics (
  id uuid primary key default gen_random_uuid(),
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  created_at timestamptz not null default now()
);

alter table public.ambassador_events enable row level security;
alter table public.ambassador_topics enable row level security;

create policy "Ambassador events are viewable by everyone"
  on public.ambassador_events for select
  to anon, authenticated
  using (true);

create policy "Ambassadors can log their own events"
  on public.ambassador_events for insert
  to authenticated
  with check (
    ambassador_id in (select id from public.profiles where auth_user_id = auth.uid())
  );

create policy "Ambassador topics are viewable by everyone"
  on public.ambassador_topics for select
  to anon, authenticated
  using (true);

create policy "Ambassadors can log their own topics"
  on public.ambassador_topics for insert
  to authenticated
  with check (
    ambassador_id in (select id from public.profiles where auth_user_id = auth.uid())
  );
