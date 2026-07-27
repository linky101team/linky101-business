-- ============================================================
-- LinkY101 — school-students / school-ambassadors /
-- school-opportunities / school-safeguarding / school-settings
--
-- Run once in your Supabase project's SQL Editor, after
-- supabase_schools_dashboard_setup.sql (opportunities table)
-- has already been run.
-- ============================================================

-- Lets a school target an opportunity at just their own students.
-- Null = general/platform-wide, visible to every school.
alter table public.opportunities add column if not exists school_name text;

-- Lets a school record who their Designated Safeguarding Lead is.
alter table public.profiles add column if not exists dsl_name text;
alter table public.profiles add column if not exists dsl_email text;
alter table public.profiles add column if not exists dsl_phone text;

-- Ambassadors have no inherent school affiliation, so this join
-- table is what "ambassadors linked to this school" actually means:
-- a school explicitly invites/links an ambassador to their account.
create table if not exists public.school_ambassador_links (
  id uuid primary key default gen_random_uuid(),
  school_id uuid not null references public.profiles(id) on delete cascade,
  ambassador_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (school_id, ambassador_id)
);

alter table public.school_ambassador_links enable row level security;

drop policy if exists "School-ambassador links are viewable by everyone" on public.school_ambassador_links;
create policy "School-ambassador links are viewable by everyone"
  on public.school_ambassador_links
  for select
  to anon, authenticated
  using (true);

drop policy if exists "Schools can link ambassadors to themselves" on public.school_ambassador_links;
create policy "Schools can link ambassadors to themselves"
  on public.school_ambassador_links
  for insert
  to authenticated
  with check (school_id in (select id from public.profiles where auth_user_id = auth.uid()));
