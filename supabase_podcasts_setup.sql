-- ============================================================
-- LinkY101 — podcasts.html support
-- Run once in your Supabase project's SQL Editor.
--
-- "Admin" access (who can add episodes) is a hardcoded email
-- allowlist, matching the same list used client-side in
-- podcasts.html. To add another admin, add their email to the
-- array below AND to ADMIN_EMAILS in podcasts.html.
-- ============================================================

create table if not exists public.podcasts (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  guest_name text,
  audio_url text,
  external_url text,
  duration_minutes int,
  episode_number int,
  published_date date,
  created_at timestamptz not null default now()
);

alter table public.podcasts enable row level security;

drop policy if exists "Podcasts are viewable by everyone" on public.podcasts;
create policy "Podcasts are viewable by everyone"
  on public.podcasts for select
  to anon, authenticated
  using (true);

drop policy if exists "Admins can add episodes" on public.podcasts;
create policy "Admins can add episodes"
  on public.podcasts for insert
  to authenticated
  with check (
    (auth.jwt() ->> 'email') in ('lyeadon101@gmail.com')
  );

-- Seed the original 8 hardcoded episodes (only if the table is empty).
insert into public.podcasts (title, description, episode_number, duration_minutes, published_date)
select * from (values
  ('How I Made My First £1,000 at 16', 'We sit down with a teen founder who went from zero to £1,000 in 3 months selling custom phone cases. The highs, the lows, and the DMs that changed everything.', 12, 45, date '2026-07-01'),
  ('School vs Business — Can You Do Both?', 'GCSEs, homework, revision... AND a business? We talk to three founders juggling school and startups about how they manage their time.', 11, 38, date '2026-06-01'),
  ('The Pitch That Changed Everything', 'What happens when a 15-year-old pitches to a room of investors? Harrison and Tom break down the best (and worst) pitches they''ve seen.', 10, 42, date '2026-06-01'),
  ('From Side Hustle to Real Business', 'When does a side hustle become a proper business? We explore the moment founders knew they had something real — and what they did next.', 9, 41, date '2026-05-01'),
  ('Imposter Syndrome: Are We All Just Winging It?', 'That voice in your head saying you''re not good enough? Turns out every founder has it. Harrison and Tom open up about their own battles with self-doubt.', 8, 35, date '2026-05-01'),
  ('Instagram Marketing on a £0 Budget', 'No budget? No problem. Two teen founders share exactly how they grew to 5,000 followers and their first customers using nothing but their phone.', 7, 39, date '2026-04-01'),
  ('Parents: Help or Hindrance?', 'Your parents want to help but sometimes they just don''t get it. We talk about navigating family support, setting boundaries, and when to listen.', 6, 44, date '2026-04-01'),
  ('Our Biggest Failures (So Far)', 'Harrison and Tom share their own knockback stories — the products nobody bought, the partnerships that fell apart, and what they''d do differently.', 5, 48, date '2026-03-01')
) as seed(title, description, episode_number, duration_minutes, published_date)
where not exists (select 1 from public.podcasts);
