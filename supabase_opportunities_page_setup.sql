-- ============================================================
-- LinkY101 — opportunities.html support
-- Run once in your Supabase project's SQL Editor.
--
-- Extends the "opportunities" table (created earlier for
-- schools.html) with the fields this page needs, seeds it with
-- the 12 opportunities that were previously hardcoded, tightens
-- who can post to ambassadors/schools only, and adds save/apply
-- tracking for founders (and anyone else logged in).
-- ============================================================

create table if not exists public.opportunities (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  organisation text,
  description text,
  location text,
  deadline date,
  posted_by uuid references public.profiles(id) on delete set null,
  school_name text,
  created_at timestamptz not null default now()
);
alter table public.opportunities add column if not exists type text;
alter table public.opportunities add column if not exists tags text[] default '{}'::text[];
alter table public.opportunities add column if not exists is_featured boolean not null default false;
alter table public.opportunities add column if not exists external_url text;
alter table public.opportunities add column if not exists icon_emoji text;
alter table public.opportunities add column if not exists icon_bg text;

alter table public.opportunities enable row level security;

drop policy if exists "Opportunities are viewable by everyone" on public.opportunities;
create policy "Opportunities are viewable by everyone"
  on public.opportunities for select
  to anon, authenticated
  using (true);

-- Replaces the "any authenticated user" insert policy from the schools
-- migration — this page requires ambassador/school specifically.
drop policy if exists "Authenticated users can post opportunities" on public.opportunities;
drop policy if exists "Ambassadors and schools can post opportunities" on public.opportunities;
create policy "Ambassadors and schools can post opportunities"
  on public.opportunities for insert
  to authenticated
  with check (
    posted_by in (
      select id from public.profiles
      where auth_user_id = auth.uid() and role in ('ambassador', 'school')
    )
  );

-- ---------- Save (bookmark) ----------
create table if not exists public.opportunity_saves (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (opportunity_id, profile_id)
);
alter table public.opportunity_saves enable row level security;

drop policy if exists "Saves are viewable by everyone" on public.opportunity_saves;
create policy "Saves are viewable by everyone"
  on public.opportunity_saves for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can save opportunities as themselves" on public.opportunity_saves;
create policy "Users can save opportunities as themselves"
  on public.opportunity_saves for insert
  to authenticated
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Users can unsave their own saves" on public.opportunity_saves;
create policy "Users can unsave their own saves"
  on public.opportunity_saves for delete
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- ---------- Apply ----------
create table if not exists public.opportunity_applications (
  id uuid primary key default gen_random_uuid(),
  opportunity_id uuid not null references public.opportunities(id) on delete cascade,
  profile_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (opportunity_id, profile_id)
);
alter table public.opportunity_applications enable row level security;

drop policy if exists "Applications are viewable by everyone" on public.opportunity_applications;
create policy "Applications are viewable by everyone"
  on public.opportunity_applications for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can apply as themselves" on public.opportunity_applications;
create policy "Users can apply as themselves"
  on public.opportunity_applications for insert
  to authenticated
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- Seed the original 12 opportunities (only if the table is empty).
insert into public.opportunities (title, organisation, description, location, type, tags, is_featured, icon_emoji, icon_bg)
select * from (values
  ('Becks & Clates', 'Owen Clater · Angel Investor & Business Support · Grimsby', '1:1 mentoring, workshops, pitch practice, and pro bono business advice for startup founders aged 13–19. Owen Clater personally mentors young entrepreneurs and connects them with his network of investors and business leaders. If you''re serious about building something real, this is where you start.', 'Grimsby', 'Networking', array['🤝 Mentoring','💰 Investment','📍 Grimsby','🆓 Free'], true, '⭐', '#fef3c7'),
  ('The Business Hive', 'Business Support Hub · Grimsby', 'Co-working space, hot-desking, business support services, events, and networking for young entrepreneurs. The Business Hive offers a professional environment where you can work on your startup, attend workshops, meet other founders, and access expert advice — all in the heart of Grimsby.', 'Grimsby', 'Workspaces', array['🏢 Workspace','🤝 Networking','📍 Grimsby','📅 Events'], true, '⭐', '#fef3c7'),
  ('AI Squads', 'Sepehr Khosravi · AI Education Programme', 'Learn how to use AI to build and scale your business. Hands-on programme teaching young entrepreneurs to leverage artificial intelligence, automate tasks, and create AI-powered products. Includes pitch competitions and networking with tech leaders.', null, 'Programmes', array['🤖 AI','🎓 Programme','🏆 Competition','🆓 Free'], false, '🤖', '#e0f2fe'),
  ('Springpod', 'Virtual Work Experience Platform', 'Access virtual work experience placements with top UK employers. Explore careers in business, tech, finance, marketing, and more — all from home. Perfect for building your CV and getting a taste of different industries before you commit.', 'Virtual', 'Learning', array['💼 Work Experience','🎓 Learning','🌐 Virtual','🆓 Free'], false, '🌱', '#d1fae5'),
  ('NatWest Entrepreneur Accelerator', 'NatWest · Business Accelerator Programme', 'Free six-month programme offering co-working space, expert coaching, peer networking, and access to investors. Open to startups at any stage. Includes 1:1 mentoring from experienced entrepreneurs and access to the NatWest business support network.', null, 'Programmes', array['🚀 Accelerator','🏢 Workspace','🤝 Mentoring','🆓 Free'], false, '🏦', '#fce7f3'),
  ('Young Enterprise Company Programme', 'Young Enterprise · National Programme', 'Set up and run your own real company for a year. Learn marketing, finance, product development, and leadership. Compete against other student companies at regional and national level. One of the UK''s most prestigious enterprise programmes for young people.', 'National', 'Competitions', array['🎓 Programme','🏆 Competition','📍 National'], false, '🎓', '#e0f2fe'),
  ('E-Factor Enterprise Events', 'Sophie Surfleet · E-Factor NEL', 'Enterprise and entrepreneurship events, workshops, and school programmes across North East Lincolnshire. Get hands-on experience, meet local business leaders, and pitch your ideas at community events.', 'NEL', 'Networking', array['📅 Events','🤝 Networking','📍 NEL','🆓 Free'], false, '💡', '#fef3c7'),
  ('The Prince''s Trust Enterprise Programme', 'The Prince''s Trust · National', 'Support for 18–30 year olds to start their own business. Includes mentoring, funding of up to £1,000, and a four-day enterprise course. Younger teens can join the Explore and Achieve programmes to build confidence and skills.', 'National', 'Funding', array['💰 Funding','🤝 Mentoring','📍 National'], false, '👑', '#d1fae5'),
  ('TeenTech Awards', 'TeenTech · National STEM Competition', 'Annual innovation competition for 11–19 year olds. Submit your tech-based idea to solve a real-world problem and win prizes, mentoring, and national recognition. Categories include health, sustainability, and digital.', 'National', 'Competitions', array['🏆 Competition','📱 Tech','📍 National'], false, '🚀', '#fce7f3'),
  ('Enactus UK', 'Social Enterprise Programme · National', 'Join a community of student entrepreneurs using business to tackle social issues. Develop real projects, learn leadership skills, and compete at national and international level. Great for building your CV and making a real impact.', 'National', 'Competitions', array['🌍 Social Enterprise','🎓 Programme','🏆 Competition'], false, '🌍', '#e0f2fe'),
  ('Founders4Schools', 'Connecting Students with Business Leaders', 'Get direct access to entrepreneurs and business leaders who visit schools to share their stories and advice. Free platform connecting schools with local founders for talks, Q&As, and mock interview practice.', null, 'Networking', array['🤝 Networking','🏫 Schools','🆓 Free'], false, '🏫', '#fef3c7'),
  ('National Careers Week', 'Nick Newman · National Awareness Campaign', 'The UK''s biggest careers awareness week. Schools across the country run enterprise activities, employer talks, and career workshops. A great time to showcase your startup and connect with opportunities.', 'National', 'Networking', array['📅 Events','🎓 Careers','📍 National','🆓 Free'], false, '📅', '#d1fae5')
) as seed(title, organisation, description, location, type, tags, is_featured, icon_emoji, icon_bg)
where not exists (select 1 from public.opportunities);
