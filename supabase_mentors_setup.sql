-- ============================================================
-- LinkY101 — mentors.html support
-- Run once in your Supabase project's SQL Editor.
-- ============================================================

-- Lets a mentor's card show real availability + response time.
-- No self-service editor exists yet for these, so every mentor
-- gets a sensible default until a future mentor-profile page
-- (mirroring ambassador-profile.html) lets them change it.
alter table public.profiles add column if not exists availability text default 'open';
alter table public.profiles add column if not exists response_time text default 'Usually responds within 2 days';

alter table public.profiles drop constraint if exists profiles_availability_check;
alter table public.profiles add constraint profiles_availability_check
  check (availability in ('open', 'limited', 'closed'));
