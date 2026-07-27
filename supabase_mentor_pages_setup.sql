-- ============================================================
-- LinkY101 — mentor-dashboard / mentor-founders / mentor-requests /
-- mentor-help-topics / mentor-knockbacks / mentor-profile support
--
-- Run once in your Supabase project's SQL Editor, after
-- supabase_profile_page_setup.sql (connections table) and
-- supabase_ambassador_pages_setup.sql (ambassador_knockbacks table)
-- have already been run.
--
-- No new tables needed for the mentor pages:
--  - "Help Topics" reuses the existing profiles.skills column.
--  - "Knockbacks" reuses the existing ambassador_knockbacks table
--    (it's just keyed by profile id, not actually role-specific,
--    despite the name).
--  - "My Founders" / "Requests" / dashboard stats all read from
--    the existing connections table.
-- The one real gap: mentors need to be able to accept/decline a
-- request, which means updating a connections row they didn't
-- create themselves — there was no UPDATE policy for that yet.
-- ============================================================

drop policy if exists "Recipients can respond to their connection requests" on public.connections;
create policy "Recipients can respond to their connection requests"
  on public.connections
  for update
  to authenticated
  using (recipient_id in (select id from public.profiles where auth_user_id = auth.uid()))
  with check (recipient_id in (select id from public.profiles where auth_user_id = auth.uid()));
