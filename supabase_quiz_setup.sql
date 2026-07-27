-- ============================================================
-- LinkY101 — quiz.html support
-- Run once in your Supabase project's SQL Editor.
-- ============================================================

-- Full quiz record: answers saved as they go, then the computed
-- result once finished. One row per user — retaking overwrites it.
create table if not exists public.quiz_results (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null unique references public.profiles(id) on delete cascade,
  answers jsonb not null default '[]'::jsonb,
  entrepreneur_type text,
  entrepreneur_type_emoji text,
  top_ideas jsonb,
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.quiz_results enable row level security;

drop policy if exists "Quiz results are viewable by everyone" on public.quiz_results;
create policy "Quiz results are viewable by everyone"
  on public.quiz_results
  for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can save their own quiz results" on public.quiz_results;
create policy "Users can save their own quiz results"
  on public.quiz_results
  for insert
  to authenticated
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Users can update their own quiz results" on public.quiz_results;
create policy "Users can update their own quiz results"
  on public.quiz_results
  for update
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()))
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- A quick-glance summary shown directly on the user's profile.
alter table public.profiles add column if not exists entrepreneur_type text;
alter table public.profiles add column if not exists entrepreneur_type_emoji text;
