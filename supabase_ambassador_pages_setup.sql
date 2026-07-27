-- ============================================================
-- LinkY101 — ambassador-events / ambassador-topics /
-- ambassador-knockbacks / ambassador-profile support
--
-- Safe to run whether or not you've already run
-- supabase_ambassador_dashboard_setup.sql — this file re-declares
-- ambassador_events / ambassador_topics with "if not exists" and
-- only adds the columns those pages need.
-- ============================================================

-- ---------- Events ----------
create table if not exists public.ambassador_events (
  id uuid primary key default gen_random_uuid(),
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  event_date date,
  created_at timestamptz not null default now()
);
alter table public.ambassador_events add column if not exists description text;
alter table public.ambassador_events add column if not exists location text;

alter table public.ambassador_events enable row level security;
drop policy if exists "Ambassador events are viewable by everyone" on public.ambassador_events;
create policy "Ambassador events are viewable by everyone"
  on public.ambassador_events for select
  to anon, authenticated
  using (true);
drop policy if exists "Ambassadors can log their own events" on public.ambassador_events;
create policy "Ambassadors can log their own events"
  on public.ambassador_events for insert
  to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- One-way RSVP: an ambassador can mark themselves as attending an event.
create table if not exists public.ambassador_event_attendees (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.ambassador_events(id) on delete cascade,
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (event_id, ambassador_id)
);
alter table public.ambassador_event_attendees enable row level security;
drop policy if exists "Event attendance is viewable by everyone" on public.ambassador_event_attendees;
create policy "Event attendance is viewable by everyone"
  on public.ambassador_event_attendees for select
  to anon, authenticated
  using (true);
drop policy if exists "Ambassadors can RSVP as themselves" on public.ambassador_event_attendees;
create policy "Ambassadors can RSVP as themselves"
  on public.ambassador_event_attendees for insert
  to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- ---------- Topics ----------
create table if not exists public.ambassador_topics (
  id uuid primary key default gen_random_uuid(),
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  created_at timestamptz not null default now()
);
alter table public.ambassador_topics add column if not exists description text;

alter table public.ambassador_topics enable row level security;
drop policy if exists "Ambassador topics are viewable by everyone" on public.ambassador_topics;
create policy "Ambassador topics are viewable by everyone"
  on public.ambassador_topics for select
  to anon, authenticated
  using (true);
drop policy if exists "Ambassadors can log their own topics" on public.ambassador_topics;
create policy "Ambassadors can log their own topics"
  on public.ambassador_topics for insert
  to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- ---------- Knockback stories ----------
create table if not exists public.ambassador_knockbacks (
  id uuid primary key default gen_random_uuid(),
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  title text not null,
  situation text,
  lesson text,
  created_at timestamptz not null default now()
);
alter table public.ambassador_knockbacks enable row level security;
drop policy if exists "Knockback stories are viewable by everyone" on public.ambassador_knockbacks;
create policy "Knockback stories are viewable by everyone"
  on public.ambassador_knockbacks for select
  to anon, authenticated
  using (true);
drop policy if exists "Ambassadors can share their own knockback stories" on public.ambassador_knockbacks;
create policy "Ambassadors can share their own knockback stories"
  on public.ambassador_knockbacks for insert
  to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));
