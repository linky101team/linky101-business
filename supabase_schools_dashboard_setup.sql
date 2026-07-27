-- ============================================================
-- LinkY101 — schools.html dashboard support
-- Run once in your Supabase project's SQL Editor.
--
-- Students / ambassadors / mentors-connected stats are all
-- computed from existing tables (profiles, connections) — no
-- schema needed for those. "Upcoming Opportunities" is the one
-- real gap: no opportunities table exists anywhere yet, so this
-- creates a minimal one just so the dashboard can show a real
-- count. There's no posting UI for it yet (that would live on
-- opportunities.html / school-opportunities.html, both still
-- static mockups) — out of scope for this task.
-- ============================================================

create table if not exists public.opportunities (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  organisation text,
  description text,
  location text,
  deadline date,
  posted_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.opportunities enable row level security;

drop policy if exists "Opportunities are viewable by everyone" on public.opportunities;
create policy "Opportunities are viewable by everyone"
  on public.opportunities
  for select
  to anon, authenticated
  using (true);

drop policy if exists "Authenticated users can post opportunities" on public.opportunities;
create policy "Authenticated users can post opportunities"
  on public.opportunities
  for insert
  to authenticated
  with check (posted_by in (select id from public.profiles where auth_user_id = auth.uid()));
