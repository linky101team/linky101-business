-- ============================================================
-- LinkY101 — connections.html support
-- Run once in your Supabase project's SQL Editor, AFTER
-- supabase_profile_page_setup.sql (creates the connections table)
-- and supabase_mentor_pages_setup.sql (adds the recipient UPDATE
-- policy) have already been run.
--
-- The connections table, and all the RLS it needs for founders,
-- mentors, ambassadors, and schools to request/accept/decline,
-- already exists from those two migrations. The only gap: there
-- was nowhere to attach an optional note to a request (used by
-- the "Super Connect" flow on discover.html).
-- ============================================================

alter table public.connections add column if not exists message text;
