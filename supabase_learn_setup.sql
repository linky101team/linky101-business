-- ============================================================
-- LinkY101 — learn.html support
-- Run once in your Supabase project's SQL Editor.
--
-- Creates the lessons table and seeds it with the same 10 lessons
-- that were previously hardcoded in learn.html, so no content is
-- lost in the move to Supabase. Also creates lesson_completions
-- to track per-user progress.
-- ============================================================

create table if not exists public.lessons (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  category text,
  content_type text not null default 'article' check (content_type in ('article', 'video', 'tip')),
  duration_label text,
  emoji text,
  gradient_from text,
  gradient_to text,
  author_name text,
  author_initials text,
  author_color text,
  author_role text,
  is_featured boolean not null default false,
  reactions int not null default 0,
  created_at timestamptz not null default now()
);

alter table public.lessons enable row level security;

drop policy if exists "Lessons are viewable by everyone" on public.lessons;
create policy "Lessons are viewable by everyone"
  on public.lessons for select
  to anon, authenticated
  using (true);

create table if not exists public.lesson_completions (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  completed_at timestamptz not null default now(),
  unique (profile_id, lesson_id)
);

alter table public.lesson_completions enable row level security;

drop policy if exists "Completions are viewable by everyone" on public.lesson_completions;
create policy "Completions are viewable by everyone"
  on public.lesson_completions for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can mark their own lessons complete" on public.lesson_completions;
create policy "Users can mark their own lessons complete"
  on public.lesson_completions for insert
  to authenticated
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Users can un-mark their own completions" on public.lesson_completions;
create policy "Users can un-mark their own completions"
  on public.lesson_completions for delete
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- Seed the original 10 lessons (only if the table is empty, so this
-- stays safe to re-run and won't duplicate content).
insert into public.lessons (title, description, category, content_type, duration_label, emoji, gradient_from, gradient_to, author_name, author_initials, author_color, author_role, is_featured, reactions)
select * from (values
  ('How to Know If Your Idea Is Actually Good', 'Every founder wonders: "Is this a real business or am I kidding myself?" Owen breaks down the 3 questions you need to answer before you spend a single penny. Spoiler: it''s not about whether YOU think it''s good.', 'Getting Started', 'article', '5 min', '🎯', '#fef3c7', '#fed7aa', 'Owen Clater', 'OC', '#f97316', 'CEO, Becks & Clates · Angel Investor', true, 142),
  ('Pricing Your Product When You''re 15', 'You don''t need an economics degree. Here''s a dead simple formula: find what people are willing to pay, then work backwards.', 'Money & Pricing', 'article', '3 min', '💰', '#e0f2fe', '#bae6fd', 'Nick Howe', 'NH', '#38bdf8', 'NatWest Entrepreneur Accelerator', false, 89),
  ('Your 60-Second Pitch: What to Say and What to Skip', 'You''ve got one minute to hook an investor. Nick breaks down the exact structure: problem, solution, traction, ask. Nothing else.', 'Pitching', 'video', '4 min', '🎤', '#fce7f3', '#fef3c7', 'Nick Newman', 'NN', '#0f172a', 'CEO, National Careers Week CIC', false, 134),
  ('Finding Your First 10 Customers (Without Spending a Penny)', 'Forget ads. Your first customers come from conversations, not campaigns. Here''s exactly where to find them and what to say.', 'Marketing', 'article', '4 min', '📣', '#d1fae5', '#ecfdf5', 'Owen Clater', 'OC', '#f97316', 'CEO, Becks & Clates · Angel Investor', false, 112),
  ('Imposter Syndrome: You''re Not a Fraud, You''re Just 15', 'Every young founder feels like they don''t belong in the room. Here''s why that feeling is actually a sign you''re exactly where you need to be.', 'Mindset', 'article', '3 min', '🧠', '#ede9fe', '#e0e7ff', 'Bailey Greetham-Clark', 'BG', '#14b8a6', 'Founder, BeGreatFitness', false, 156),
  ('Can You Actually Run a Business Under 18?', 'Yes. But there are rules. Here''s what you need to know about trading as a minor in the UK — from registering with HMRC to getting parental consent.', 'Legal', 'article', '5 min', '⚖️', '#fef3c7', '#fde68a', 'Sophie Surfleet', 'SS', '#6366f1', 'E-Factor NEL', false, 98),
  ('What Zero Sales Taught Me About Business', 'Bailey launched his first product to zero sales. Instead of quitting, he asked one question that changed everything. This is that story.', 'Mindset', 'video', '6 min', '💪', '#fee2e2', '#fce7f3', 'Bailey Greetham-Clark', 'BG', '#14b8a6', 'Founder, BeGreatFitness', false, 178),
  ('Using AI to Build Your Business 10x Faster', 'You don''t need a team. AI tools can help you write copy, design logos, build websites, and create business plans — all for free. Here''s how.', 'Getting Started', 'article', '3 min', '🤖', '#d1fae5', '#a7f3d0', 'Sepehr Khosravi', 'SK', '#ec4899', 'AI Squads', false, 201),
  ('Your First Business Plan on One Page', 'Forget 30-page documents. Nick Howe''s one-page business plan template covers everything an investor needs to see. Download and fill it in.', 'Getting Started', 'article', '4 min', '📋', '#e0f2fe', '#dbeafe', 'Nick Howe', 'NH', '#38bdf8', 'NatWest Entrepreneur Accelerator', false, 145),
  ('The Instagram Bio That Gets You Followers', 'Your bio is your pitch. In 150 characters you need to say who you are, what you do, and why someone should follow. Here''s the formula.', 'Marketing', 'tip', '2 min', '🎯', '#fce7f3', '#ede9fe', 'Becky Benfield-Humberstone', 'BB', '#ff6b9d', 'Business Owner & Mentor Advocate', false, 67)
) as seed(title, description, category, content_type, duration_label, emoji, gradient_from, gradient_to, author_name, author_initials, author_color, author_role, is_featured, reactions)
where not exists (select 1 from public.lessons);
