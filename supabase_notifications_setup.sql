-- ============================================================
-- LinkY101 — notifications.html support
-- Run once in your Supabase project's SQL Editor, AFTER
-- supabase_profile_page_setup.sql (connections table) and
-- supabase_dream_wall_setup.sql (dreams/dream_supports tables)
-- have already been run.
--
-- Posts never stored who wrote them beyond a denormalized name
-- string, so there was no way to notify "the post owner" — this
-- adds a real profile_id link for that purpose. Existing posts
-- will have profile_id = null and simply won't generate reaction/
-- comment notifications (there's no reliable way to attribute them
-- after the fact).
-- ============================================================

alter table public.posts add column if not exists profile_id uuid references public.profiles(id) on delete set null;

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  profile_id uuid not null references public.profiles(id) on delete cascade,  -- recipient
  actor_id uuid references public.profiles(id) on delete set null,            -- who caused it (null = system)
  type text not null check (type in ('reaction', 'comment', 'connection_request', 'connection_accepted', 'message', 'dream_support')),
  text text not null,
  link text,
  read boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.notifications enable row level security;

drop policy if exists "Users can view their own notifications" on public.notifications;
create policy "Users can view their own notifications"
  on public.notifications for select
  to authenticated
  using (profile_id in (select id from public.profiles where auth_user_id = auth.uid()));

-- Reactions/comments are inserted client-side (posts.reactions/comments are
-- JSON blobs with no per-row trigger to hook), so any logged-in user needs
-- to be able to notify someone else — but only ever as themselves as the actor.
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

-- ---------- Connection request sent ----------
create or replace function public.notify_connection_request()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  requester_name text;
begin
  if new.requester_id = new.recipient_id then
    return new;
  end if;

  select name into requester_name from public.profiles where id = new.requester_id;

  insert into public.notifications (profile_id, actor_id, type, text, link)
  values (new.recipient_id, new.requester_id, 'connection_request',
          coalesce(requester_name, 'Someone') || ' sent you a connection request',
          'connections.html');

  return new;
end;
$$;

drop trigger if exists trg_notify_connection_request on public.connections;
create trigger trg_notify_connection_request
  after insert on public.connections
  for each row execute function public.notify_connection_request();

-- ---------- Connection request accepted ----------
create or replace function public.notify_connection_accepted()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  accepter_name text;
  accepter_role text;
  verb text;
begin
  if new.status = 'accepted' and old.status is distinct from 'accepted' then
    select name, role into accepter_name, accepter_role from public.profiles where id = new.recipient_id;
    verb := case when accepter_role = 'mentor' then 'accepted your mentorship request' else 'accepted your connection request' end;

    insert into public.notifications (profile_id, actor_id, type, text, link)
    values (new.requester_id, new.recipient_id, 'connection_accepted',
            coalesce(accepter_name, 'Someone') || ' ' || verb,
            'connections.html');
  end if;

  return new;
end;
$$;

drop trigger if exists trg_notify_connection_accepted on public.connections;
create trigger trg_notify_connection_accepted
  after update on public.connections
  for each row execute function public.notify_connection_accepted();

-- ---------- Dream supported ----------
create or replace function public.notify_dream_support()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  supporter_name text;
  dream_owner uuid;
begin
  select profile_id into dream_owner from public.dreams where id = new.dream_id;
  if dream_owner is null or dream_owner = new.profile_id then
    return new;
  end if;

  select name into supporter_name from public.profiles where id = new.profile_id;

  insert into public.notifications (profile_id, actor_id, type, text, link)
  values (dream_owner, new.profile_id, 'dream_support',
          coalesce(supporter_name, 'Someone') || ' supported your dream',
          'dream-wall.html');

  return new;
end;
$$;

drop trigger if exists trg_notify_dream_support on public.dream_supports;
create trigger trg_notify_dream_support
  after insert on public.dream_supports
  for each row execute function public.notify_dream_support();
