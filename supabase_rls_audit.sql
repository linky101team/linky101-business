-- ============================================================
-- LinkY101 — Row Level Security audit & policy set
-- Run once in your Supabase project's SQL Editor.
--
-- This is a full audit against six requirements:
--   1. Users can only edit their own profile
--   2. Users can only delete their own posts
--   3. School admins can only see students from their school
--   4. Ambassador and mentor dashboards only show data for the
--      logged-in user
--   5. Everyone can read public posts and profiles
--   6. Only the sender and receiver can read messages
--
-- Every table already created this session already has RLS from
-- its own migration file — this file re-affirms those (safe to
-- re-run, changes nothing) and fixes the two real gaps:
--   - "posts" has never had a dedicated RLS migration, so its
--     current policies (if any) are whatever was set up by hand
--     early in the project. This section defines them properly,
--     including the missing "delete your own post" policy.
--   - "messages" doesn't exist yet — there's no messaging feature
--     built in the app. This creates the table and locks it down
--     to sender/receiver only, ready for whenever that UI gets
--     built. See the note at the bottom before you run this part.
--
-- On requirement 3 (school scoping): profiles stays a single
-- public-read table on purpose — discover.html, mentors.html,
-- ambassadors.html, and profile.html all depend on reading
-- arbitrary users' profiles for browsing and connecting. RLS
-- can't tell "the discover page" apart from "a school's roster
-- query" on the same table, so true database-level school
-- isolation isn't possible without breaking those pages. School
-- rosters are scoped correctly by the query itself (school-students.html
-- already filters `.eq('school_name', mySchool.name)`), the same
-- way every other role-specific dashboard in this app works. This
-- is an application-level guarantee, not a database-level one —
-- worth knowing if you ever expose the anon/service key elsewhere.
-- ============================================================


-- ============================================================
-- 1. PROFILES — "edit only your own", "everyone can read"
-- ============================================================
-- Already set up correctly by supabase_profiles_setup.sql.
-- Re-affirmed here for completeness / in case that file was never run.

alter table public.profiles enable row level security;

drop policy if exists "Profiles are viewable by everyone" on public.profiles;
create policy "Profiles are viewable by everyone"
  on public.profiles for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can insert their own profile" on public.profiles;
create policy "Users can insert their own profile"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = auth_user_id);

drop policy if exists "Anyone can submit an under-16 consent application" on public.profiles;
create policy "Anyone can submit an under-16 consent application"
  on public.profiles for insert
  to anon, authenticated
  with check (status = 'pending_consent' and auth_user_id is null);

drop policy if exists "Users can update their own profile" on public.profiles;
create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = auth_user_id)
  with check (auth.uid() = auth_user_id);

-- No delete policy: profiles are never hard-deleted in this app
-- (accounts are neutralised by editing role/name, not removed).


-- ============================================================
-- 2. POSTS — "everyone can read", "delete only your own"
-- ============================================================
-- This table predates the SQL-migration convention used for
-- everything else, so its current policies (if any) are unknown.
-- These statements fully define correct behaviour regardless of
-- what's there now.
--
-- IMPORTANT: reactions and comments are stored as JSON columns
-- directly on the post row (reactions jsonb, comments jsonb), and
-- feed.html updates them via read-modify-write UPDATE calls made
-- by whoever is reacting/commenting — not the post's owner. That
-- means UPDATE must stay open to any authenticated user; scoping
-- it to "owner only" would silently break every reaction and
-- comment in the app. DELETE has no such requirement, so that's
-- the one restricted to the owner.

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid references public.profiles(id) on delete set null,
  text text,
  author text,
  initials text,
  av_color text,
  role text,
  role_color text,
  location text,
  category text,
  reactions jsonb default '{"launch":0,"pivot":0,"clarity":0,"invest":0}'::jsonb,
  comments jsonb default '[]'::jsonb,
  created_at timestamptz not null default now()
);
alter table public.posts add column if not exists profile_id uuid references public.profiles(id) on delete set null;

alter table public.posts enable row level security;

drop policy if exists "Posts are viewable by everyone" on public.posts;
create policy "Posts are viewable by everyone"
  on public.posts for select
  to anon, authenticated
  using (true);

drop policy if exists "Users can create posts as themselves" on public.posts;
create policy "Users can create posts as themselves"
  on public.posts for insert
  to authenticated
  with check (profile_id is null or profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- Deliberately permissive — see note above. Reacting/commenting on
-- someone else's post is a legitimate update to that post's row.
drop policy if exists "Authenticated users can update posts" on public.posts;
create policy "Authenticated users can update posts"
  on public.posts for update
  to authenticated
  using (true)
  with check (true);

drop policy if exists "Users can delete their own posts" on public.posts;
create policy "Users can delete their own posts"
  on public.posts for delete
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));


-- ============================================================
-- 3. CONNECTIONS & NOTIFICATIONS — dashboards scoped to the
--    logged-in user (requirement 4's genuinely private data)
-- ============================================================
-- Already correctly scoped by supabase_profile_page_setup.sql,
-- supabase_mentor_pages_setup.sql, and supabase_notifications_setup.sql.
-- Re-affirmed here for completeness.

alter table public.connections enable row level security;

drop policy if exists "Participants can view their own connections" on public.connections;
create policy "Participants can view their own connections"
  on public.connections for select
  to authenticated
  using (
    requester_id in (select id from public.profiles where auth_user_id = auth.uid())
    or recipient_id in (select id from public.profiles where auth_user_id = auth.uid())
  );

drop policy if exists "Users can send connection requests as themselves" on public.connections;
create policy "Users can send connection requests as themselves"
  on public.connections for insert
  to authenticated
  with check (requester_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Recipients can respond to their connection requests" on public.connections;
create policy "Recipients can respond to their connection requests"
  on public.connections for update
  to authenticated
  using (recipient_id in (select id from public.profiles where auth_user_id = auth.uid()))
  with check (recipient_id in (select id from public.profiles where auth_user_id = auth.uid()));

alter table public.notifications enable row level security;

drop policy if exists "Users can view their own notifications" on public.notifications;
create policy "Users can view their own notifications"
  on public.notifications for select
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Users can create notifications for actions they perform" on public.notifications;
create policy "Users can create notifications for actions they perform"
  on public.notifications for insert
  to authenticated
  with check (
    actor_id is null
    or actor_id in (select id from public.profiles where auth_user_id = auth.uid())
  );

drop policy if exists "Users can mark their own notifications read" on public.notifications;
create policy "Users can mark their own notifications read"
  on public.notifications for update
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()))
  with check (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));


-- ============================================================
-- 4. AMBASSADOR & MENTOR CONTENT — events, topics, knockbacks
-- ============================================================
-- These are intentionally public-read: events need to be visible
-- for anyone to RSVP, topics are meant to spark public discussion,
-- and knockback stories are shared as public inspiration (mentors
-- and ambassadors both write to this same table). The "dashboard
-- only shows your own data" requirement is satisfied by every
-- ambassador/mentor page filtering its own query to `.eq('ambassador_id',
-- myProfile.id)` — writes are already locked to "as yourself" below,
-- which is the part that actually needs enforcing at the database level.

alter table public.ambassador_events enable row level security;
drop policy if exists "Ambassador events are viewable by everyone" on public.ambassador_events;
create policy "Ambassador events are viewable by everyone"
  on public.ambassador_events for select to anon, authenticated using (true);
drop policy if exists "Ambassadors can log their own events" on public.ambassador_events;
create policy "Ambassadors can log their own events"
  on public.ambassador_events for insert to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));

alter table public.ambassador_event_attendees enable row level security;
drop policy if exists "Event attendance is viewable by everyone" on public.ambassador_event_attendees;
create policy "Event attendance is viewable by everyone"
  on public.ambassador_event_attendees for select to anon, authenticated using (true);
drop policy if exists "Ambassadors can RSVP as themselves" on public.ambassador_event_attendees;
create policy "Ambassadors can RSVP as themselves"
  on public.ambassador_event_attendees for insert to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));

alter table public.ambassador_topics enable row level security;
drop policy if exists "Ambassador topics are viewable by everyone" on public.ambassador_topics;
create policy "Ambassador topics are viewable by everyone"
  on public.ambassador_topics for select to anon, authenticated using (true);
drop policy if exists "Ambassadors can log their own topics" on public.ambassador_topics;
create policy "Ambassadors can log their own topics"
  on public.ambassador_topics for insert to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));

alter table public.ambassador_knockbacks enable row level security;
drop policy if exists "Knockback stories are viewable by everyone" on public.ambassador_knockbacks;
create policy "Knockback stories are viewable by everyone"
  on public.ambassador_knockbacks for select to anon, authenticated using (true);
drop policy if exists "Ambassadors can share their own knockback stories" on public.ambassador_knockbacks;
create policy "Ambassadors can share their own knockback stories"
  on public.ambassador_knockbacks for insert to authenticated
  with check (ambassador_id in (select id from public.profiles where auth_user_id = auth.uid()));


-- ============================================================
-- 5. SCHOOL DATA — opportunities, ambassador links
-- ============================================================
-- School rosters (profiles filtered by school_name) are covered
-- under section 1's reasoning. These two tables are their own
-- separate concern: opportunities are meant to be publicly
-- browsable, and school-ambassador links are just join records.

alter table public.opportunities enable row level security;
drop policy if exists "Opportunities are viewable by everyone" on public.opportunities;
create policy "Opportunities are viewable by everyone"
  on public.opportunities for select to anon, authenticated using (true);
drop policy if exists "Authenticated users can post opportunities" on public.opportunities;
drop policy if exists "Ambassadors and schools can post opportunities" on public.opportunities;
create policy "Ambassadors and schools can post opportunities"
  on public.opportunities for insert to authenticated
  with check (
    posted_by in (select id from public.profiles where auth_user_id = auth.uid() and role in ('ambassador', 'school'))
  );

alter table public.school_ambassador_links enable row level security;
drop policy if exists "School-ambassador links are viewable by everyone" on public.school_ambassador_links;
create policy "School-ambassador links are viewable by everyone"
  on public.school_ambassador_links for select to anon, authenticated using (true);
drop policy if exists "Schools can link ambassadors to themselves" on public.school_ambassador_links;
create policy "Schools can link ambassadors to themselves"
  on public.school_ambassador_links for insert to authenticated
  with check (school_id in (select id from public.profiles where auth_user_id = auth.uid()));


-- ============================================================
-- 6. MESSAGES — "only sender and receiver can read"
-- ============================================================
-- NOTE: there is no messaging/DM feature built anywhere in the
-- app yet (no messages.html, no inbox UI, nothing inserts into
-- this table). This creates the table and locks it down correctly
-- so it's ready the moment that UI gets built, but until then
-- these policies have nothing to protect. Skip this section if
-- you'd rather add it later alongside the actual feature.

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  text text not null,
  read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.messages enable row level security;

drop policy if exists "Only sender and receiver can read a message" on public.messages;
create policy "Only sender and receiver can read a message"
  on public.messages for select
  to authenticated
  using (
    sender_id in (select id from public.profiles where auth_user_id = auth.uid())
    or recipient_id in (select id from public.profiles where auth_user_id = auth.uid())
  );

drop policy if exists "Users can send messages as themselves" on public.messages;
create policy "Users can send messages as themselves"
  on public.messages for insert
  to authenticated
  with check (sender_id in (select id from public.profiles where auth_user_id = auth.uid()));

drop policy if exists "Recipients can mark messages as read" on public.messages;
create policy "Recipients can mark messages as read"
  on public.messages for update
  to authenticated
  using (recipient_id in (select id from public.profiles where auth_user_id = auth.uid()))
  with check (recipient_id in (select id from public.profiles where auth_user_id = auth.uid()));
