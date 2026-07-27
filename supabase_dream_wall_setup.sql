-- ============================================================
-- LinkY101 — dream-wall.html support
-- Run once in your Supabase project's SQL Editor.
--
-- Dreams get their own dedicated table rather than overloading
-- "posts" (which has no real "category" column, so the previous
-- dream-wall implementation that tried to insert into posts with
-- a category was silently failing).
-- ============================================================

create table if not exists public.dreams (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  text text not null,
  category text,
  author text,
  initials text,
  av_color text,
  location text,
  created_at timestamptz not null default now()
);

alter table public.dreams enable row level security;

drop policy if exists "Dreams are viewable by everyone" on public.dreams;
create policy "Dreams are viewable by everyone"
  on public.dreams for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can pin their own dreams" on public.dreams;
create policy "Users can pin their own dreams"
  on public.dreams for insert
  to authenticated
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- One "support" per person per dream — this is the like button.
create table if not exists public.dream_supports (
  id uuid primary key default gen_random_uuid(),
  dream_id uuid not null references public.dreams(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (dream_id, profile_id)
);

alter table public.dream_supports enable row level security;

drop policy if exists "Dream supports are viewable by everyone" on public.dream_supports;
create policy "Dream supports are viewable by everyone"
  on public.dream_supports for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can support dreams as themselves" on public.dream_supports;
create policy "Users can support dreams as themselves"
  on public.dream_supports for insert
  to authenticated
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Users can withdraw their own support" on public.dream_supports;
create policy "Users can withdraw their own support"
  on public.dream_supports for delete
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));
