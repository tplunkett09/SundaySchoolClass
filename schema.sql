-- =====================================================================
-- Sunday School Notes: database setup for Supabase
--
-- 1. Change the two passcodes in STEP 1 below.
-- 2. In Supabase: SQL Editor -> New query -> paste this whole file -> Run.
-- Run it once on a new, empty project.
-- =====================================================================

-- ---------------------------------------------------------------------
-- STEP 1: Private settings (the website can never read this table)
-- ---------------------------------------------------------------------
create table public.settings (
  id               int primary key default 1 check (id = 1),
  class_passcode   text not null,
  leader_passcode  text not null,
  groupme_bot_id   text,                 -- fill in later (see README)
  site_url         text,                 -- your GitHub Pages address, added to GroupMe posts
  notify_sections  text[] not null default array['question','prayer','stood_out','crossref'],
  notify_chat      boolean not null default false  -- also send website chat messages to GroupMe?
);

insert into public.settings (class_passcode, leader_passcode)
values ('CHANGE-ME-class-passcode', 'CHANGE-ME-leader-code');   -- <<< CHANGE THESE

alter table public.settings enable row level security;   -- no policies = no access from the site

-- ---------------------------------------------------------------------
-- STEP 2: Tables
-- ---------------------------------------------------------------------
create table public.members (
  user_id      uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  is_leader    boolean not null default false,
  joined_at    timestamptz not null default now()
);

create table public.chapters (
  id         bigint generated always as identity primary key,
  reference  text not null check (char_length(reference) between 1 and 80),   -- e.g. "James 1"
  theme      text check (char_length(theme) <= 200),                          -- e.g. "Joy in trials"
  week_of    date,                                                            -- the Sunday it's discussed
  created_at timestamptz not null default now()
);

create table public.notes (
  id          bigint generated always as identity primary key,
  chapter_id  bigint not null references public.chapters(id) on delete cascade,
  section     text not null check (section in ('stood_out','question','crossref','prayer')),
  body        text not null check (char_length(body) between 1 and 4000),
  done        boolean not null default false,        -- leader marks questions "discussed"
  author_id   uuid not null default auth.uid() references public.members(user_id) on delete cascade,
  author_name text not null default '',
  created_at  timestamptz not null default now()
);
create index on public.notes (chapter_id);

create table public.messages (
  id          bigint generated always as identity primary key,
  body        text not null default '' check (char_length(body) <= 4000),
  photo_url   text,
  reply_to    bigint references public.messages(id) on delete set null,
  author_id   uuid not null default auth.uid() references public.members(user_id) on delete cascade,
  author_name text not null default '',
  created_at  timestamptz not null default now(),
  check (char_length(body) > 0 or photo_url is not null)
);
create index on public.messages (created_at desc);

create table public.reactions (
  id          bigint generated always as identity primary key,
  target_type text not null check (target_type in ('note','message')),
  target_id   bigint not null,
  emoji       text not null check (emoji in ('👍','❤️','🙏','🙌')),
  user_id     uuid not null default auth.uid() references public.members(user_id) on delete cascade,
  created_at  timestamptz not null default now(),
  unique (target_type, target_id, emoji, user_id)
);
create index on public.reactions (target_type, target_id);

-- ---------------------------------------------------------------------
-- STEP 3: Helper functions
-- ---------------------------------------------------------------------
create function public.is_member() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where user_id = auth.uid());
$$;

create function public.is_leader() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.members where user_id = auth.uid() and is_leader);
$$;

-- Joining: checks the passcode, then adds this browser's anonymous login to the class.
create function public.join_class(p_name text, p_passcode text, p_leader_code text default null)
returns public.members
language plpgsql security definer set search_path = public as $$
declare
  s public.settings;
  m public.members;
  lead boolean := false;
begin
  if auth.uid() is null then
    raise exception 'Not signed in';
  end if;
  if coalesce(trim(p_name), '') = '' then
    raise exception 'Please enter your name';
  end if;
  select * into s from public.settings where id = 1;
  if p_passcode is distinct from s.class_passcode then
    perform pg_sleep(1);                      -- slows down guessing
    raise exception 'That class passcode is not right';
  end if;
  if coalesce(p_leader_code, '') <> '' then
    if p_leader_code <> s.leader_passcode then
      perform pg_sleep(1);
      raise exception 'That leader code is not right';
    end if;
    lead := true;
  end if;
  insert into public.members (user_id, display_name, is_leader)
  values (auth.uid(), left(trim(p_name), 40), lead)
  on conflict (user_id) do update
    set display_name = excluded.display_name,
        is_leader    = public.members.is_leader or excluded.is_leader
  returning * into m;
  return m;
end $$;

revoke all on function public.join_class(text, text, text) from public, anon;
grant execute on function public.join_class(text, text, text) to authenticated;

-- Stamps the real author on every new note/message (people can't post as someone else).
create function public.stamp_author() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.author_id  := auth.uid();
    new.author_name := coalesce((select display_name from public.members where user_id = auth.uid()), '');
    new.created_at := now();
  else
    new.author_id   := old.author_id;
    new.author_name := old.author_name;
    new.created_at  := old.created_at;
  end if;
  return new;
end $$;

create trigger notes_stamp    before insert or update on public.notes    for each row execute function public.stamp_author();
create trigger messages_stamp before insert or update on public.messages for each row execute function public.stamp_author();

-- ---------------------------------------------------------------------
-- STEP 4: Security rules (row-level security)
-- Only people who joined with the passcode can read or post.
-- ---------------------------------------------------------------------
alter table public.members   enable row level security;
alter table public.chapters  enable row level security;
alter table public.notes     enable row level security;
alter table public.messages  enable row level security;
alter table public.reactions enable row level security;

create policy "members can see the class list" on public.members  for select to authenticated using (public.is_member());
create policy "leaders can remove members"     on public.members  for delete to authenticated using (public.is_leader());

create policy "members read chapters"    on public.chapters for select to authenticated using (public.is_member());
create policy "leaders add chapters"     on public.chapters for insert to authenticated with check (public.is_leader());
create policy "leaders edit chapters"    on public.chapters for update to authenticated using (public.is_leader());
create policy "leaders delete chapters"  on public.chapters for delete to authenticated using (public.is_leader());

create policy "members read notes"       on public.notes for select to authenticated using (public.is_member());
create policy "members add notes"        on public.notes for insert to authenticated with check (public.is_member());
create policy "author or leader edits"   on public.notes for update to authenticated using (author_id = auth.uid() or public.is_leader());
create policy "author or leader deletes" on public.notes for delete to authenticated using (author_id = auth.uid() or public.is_leader());

create policy "members read chat"        on public.messages for select to authenticated using (public.is_member());
create policy "members post chat"        on public.messages for insert to authenticated with check (public.is_member());
create policy "author or leader deletes chat" on public.messages for delete to authenticated using (author_id = auth.uid() or public.is_leader());

create policy "members read reactions"   on public.reactions for select to authenticated using (public.is_member());
create policy "members add own reaction" on public.reactions for insert to authenticated with check (public.is_member() and user_id = auth.uid());
create policy "remove own reaction"      on public.reactions for delete to authenticated using (user_id = auth.uid());

-- ---------------------------------------------------------------------
-- STEP 5: Live updates (new posts appear without refreshing)
-- ---------------------------------------------------------------------
alter publication supabase_realtime add table public.chapters, public.notes, public.messages, public.reactions;

-- ---------------------------------------------------------------------
-- STEP 6: Photo storage for chat (5 MB limit, images only)
-- ---------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('photos', 'photos', true, 5242880, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

create policy "members upload photos" on storage.objects for insert to authenticated
  with check (bucket_id = 'photos' and public.is_member());
create policy "owner or leader deletes photos" on storage.objects for delete to authenticated
  using (bucket_id = 'photos' and (owner = auth.uid() or public.is_leader()));

-- ---------------------------------------------------------------------
-- STEP 7: GroupMe notifications
-- Does nothing until you add your bot ID (see README, "Connect GroupMe").
-- ---------------------------------------------------------------------
create extension if not exists pg_net;

create function public.notify_groupme() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  s   public.settings;
  ch  text;
  msg text;
begin
  select * into s from public.settings where id = 1;
  if coalesce(s.groupme_bot_id, '') = '' then
    return new;
  end if;

  if tg_table_name = 'notes' then
    if not (new.section = any (s.notify_sections)) then
      return new;
    end if;
    select reference into ch from public.chapters where id = new.chapter_id;
    msg := case new.section
             when 'question'  then '❓ New question for Sunday'
             when 'prayer'    then '🙏 Prayer request'
             when 'stood_out' then '📖 What stood out'
             else                  '🔎 Cross-reference'
           end
           || ' (' || coalesce(ch, '') || ') from ' || new.author_name || E':\n' || left(new.body, 600);
  else
    if not s.notify_chat then
      return new;
    end if;
    msg := '💬 ' || new.author_name || ': ' || left(coalesce(nullif(new.body, ''), '📷 shared a photo'), 600);
  end if;

  if coalesce(s.site_url, '') <> '' then
    msg := msg || E'\n' || s.site_url;
  end if;

  perform net.http_post(
    url     := 'https://api.groupme.com/v3/bots/post',
    body    := jsonb_build_object('bot_id', s.groupme_bot_id, 'text', msg),
    headers := '{"Content-Type": "application/json"}'::jsonb
  );
  return new;
end $$;

create trigger notes_to_groupme    after insert on public.notes    for each row execute function public.notify_groupme();
create trigger messages_to_groupme after insert on public.messages for each row execute function public.notify_groupme();

-- Done! Optionally add your first chapter here, or do it from the site as a leader:
-- insert into public.chapters (reference, theme, week_of) values ('James 1', 'Joy in trials', '2026-12-13');
