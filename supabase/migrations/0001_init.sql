-- Seni backend, v1.
-- A "corner" is the shared space of a couple (2), best friends (2) or a friend group (max 6).
-- Clients never write tables directly: every write goes through a security-definer RPC that
-- checks membership. Reads are allowed to members through RLS, but the app uses
-- `corner_snapshot()` (one round trip for app + widget).
-- Coordinates are stored only to compute the distance between members on the server; no RPC
-- or policy ever returns another member's coordinates.

create extension if not exists pgcrypto;

-- ───────────────────────────── tables ─────────────────────────────

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '' check (char_length(display_name) <= 40),
  apns_token text,
  apns_sandbox boolean not null default false,
  created_at timestamptz not null default now()
);

create table public.corners (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('love', 'bff', 'crew')),
  name text check (char_length(name) <= 40),            -- group name (crew); null for pairs
  since date not null default current_date,
  reunion date,                                         -- "Kavuşmaya / buluşmaya kaç gün"
  invite_code text not null unique,
  created_by uuid not null references auth.users(id) on delete cascade,
  premium_until timestamptz,                            -- set from the creator's subscription; covers everyone
  created_at timestamptz not null default now()
);

create table public.corner_members (
  corner_id uuid not null references public.corners(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 40),
  joined_at timestamptz not null default now(),
  primary key (corner_id, user_id)
);
create index on public.corner_members(user_id);

create table public.statuses (
  user_id uuid primary key references auth.users(id) on delete cascade,
  state text not null default 'home' check (state in ('home', 'out', 'onTheWay', 'sleeping', 'working', 'coffee', 'studying')),
  source text not null default 'manual' check (source in ('auto', 'manual')),
  since timestamptz not null default now(),
  battery real check (battery between 0 and 1),
  charging boolean,
  next_alarm timestamptz,
  steps_today int check (steps_today >= 0),
  steps_day date,
  updated_at timestamptz not null default now()
);

-- private: never selectable by anyone (no policy); read only inside corner_snapshot()
create table public.locations (
  user_id uuid primary key references auth.users(id) on delete cascade,
  lat double precision not null check (lat between -90 and 90),
  lon double precision not null check (lon between -180 and 180),
  updated_at timestamptz not null default now()
);

create table public.trackers (
  corner_id uuid not null references public.corners(id) on delete cascade,
  id text not null check (char_length(id) <= 64),
  title text not null check (char_length(title) between 1 and 60),
  style text not null check (style in ('daysSince', 'daysUntil', 'versus', 'distance', 'steps')),
  is_custom boolean not null default false,
  sort int not null default 0,
  primary key (corner_id, id)
);

create table public.tracker_counts (
  corner_id uuid not null,
  tracker_id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  count int not null default 0 check (count >= 0),
  updated_at timestamptz not null default now(),
  primary key (corner_id, tracker_id, user_id),
  foreign key (corner_id, tracker_id) references public.trackers(corner_id, id) on delete cascade
);

create table public.nudges (
  id bigint generated always as identity primary key,
  corner_id uuid not null references public.corners(id) on delete cascade,
  from_user uuid not null references auth.users(id) on delete cascade,
  kind text not null check (kind in ('miss', 'poke', 'call')),
  created_at timestamptz not null default now()
);
create index on public.nudges(corner_id, created_at desc);

-- ───────────────────────────── RLS ─────────────────────────────

alter table public.profiles enable row level security;
alter table public.corners enable row level security;
alter table public.corner_members enable row level security;
alter table public.statuses enable row level security;
alter table public.locations enable row level security;
alter table public.trackers enable row level security;
alter table public.tracker_counts enable row level security;
alter table public.nudges enable row level security;

create or replace function public.is_member(c uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from corner_members where corner_id = c and user_id = auth.uid());
$$;

create or replace function public.shares_corner(other uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from corner_members a join corner_members b on a.corner_id = b.corner_id
    where a.user_id = auth.uid() and b.user_id = other);
$$;

create policy "own profile" on public.profiles for select using (id = auth.uid());
create policy "member corners" on public.corners for select using (public.is_member(id));
create policy "member rows" on public.corner_members for select using (public.is_member(corner_id));
create policy "status of corner mates" on public.statuses for select using (user_id = auth.uid() or public.shares_corner(user_id));
create policy "member trackers" on public.trackers for select using (public.is_member(corner_id));
create policy "member counts" on public.tracker_counts for select using (public.is_member(corner_id));
create policy "member nudges" on public.nudges for select using (public.is_member(corner_id));
-- locations: no policy at all → not readable through the API

-- ───────────────────────────── helpers ─────────────────────────────

-- 8 chars from an alphabet without look-alikes (no 0/O, 1/I/L)
create or replace function public.new_invite_code() returns text
language plpgsql volatile as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  code text;
begin
  loop
    code := '';
    for i in 1..8 loop
      code := code || substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1);
    end loop;
    exit when not exists (select 1 from corners where invite_code = code);
  end loop;
  return code;
end $$;

create or replace function public.capacity(kind text) returns int
language sql immutable as $$ select case kind when 'crew' then 6 else 2 end $$;

create or replace function public.require_auth() returns uuid
language plpgsql stable as $$
begin
  if auth.uid() is null then raise exception 'not_signed_in' using errcode = '28000'; end if;
  return auth.uid();
end $$;

-- ───────────────────────────── RPCs ─────────────────────────────

-- Creates the caller's corner with its trackers. One corner per user for now: creating a new
-- one while already in a corner is refused (leave first).
create or replace function public.create_corner(
  p_kind text, p_my_name text, p_since date, p_name text default null,
  p_reunion date default null, p_trackers jsonb default '[]'::jsonb
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
  c uuid;
  t jsonb;
  i int := 0;
begin
  if exists (select 1 from corner_members where user_id = me) then
    raise exception 'already_in_corner';
  end if;
  if coalesce(btrim(p_my_name), '') = '' then raise exception 'name_required'; end if;
  insert into profiles(id, display_name) values (me, btrim(p_my_name))
    on conflict (id) do update set display_name = excluded.display_name;
  insert into corners(kind, name, since, reunion, invite_code, created_by)
    values (p_kind, nullif(btrim(p_name), ''), coalesce(p_since, current_date), p_reunion, new_invite_code(), me)
    returning id into c;
  insert into corner_members(corner_id, user_id, display_name) values (c, me, btrim(p_my_name));
  for t in select * from jsonb_array_elements(coalesce(p_trackers, '[]'::jsonb)) loop
    insert into trackers(corner_id, id, title, style, is_custom, sort)
      values (c, t->>'id', t->>'title', t->>'style', coalesce((t->>'isCustom')::boolean, false), i)
      on conflict do nothing;
    i := i + 1;
  end loop;
  insert into statuses(user_id) values (me) on conflict (user_id) do nothing;
  return c;
end $$;

-- Looks an invite up without joining (to show "Elif seni bekliyor" before signing in is done).
create or replace function public.peek_invite(p_code text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  r record;
begin
  select co.id, co.kind, co.name,
         (select count(*) from corner_members m where m.corner_id = co.id) as members,
         (select display_name from corner_members m where m.corner_id = co.id and m.user_id = co.created_by) as host
    into r
    from corners co where co.invite_code = upper(btrim(p_code));
  if not found then return null; end if;
  return jsonb_build_object('kind', r.kind, 'name', r.name, 'host', r.host,
                            'isFull', r.members >= capacity(r.kind));
end $$;

create or replace function public.join_corner(p_code text, p_my_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
  co record;
  n int;
begin
  if coalesce(btrim(p_my_name), '') = '' then raise exception 'name_required'; end if;
  select * into co from corners where invite_code = upper(btrim(p_code)) for update;
  if not found then raise exception 'invite_not_found'; end if;
  if exists (select 1 from corner_members where corner_id = co.id and user_id = me) then
    return co.id;                                   -- joining twice is fine
  end if;
  if exists (select 1 from corner_members where user_id = me) then
    raise exception 'already_in_corner';
  end if;
  select count(*) into n from corner_members where corner_id = co.id;
  if n >= capacity(co.kind) then raise exception 'corner_full'; end if;
  insert into profiles(id, display_name) values (me, btrim(p_my_name))
    on conflict (id) do update set display_name = excluded.display_name;
  insert into corner_members(corner_id, user_id, display_name) values (co.id, me, btrim(p_my_name));
  insert into statuses(user_id) values (me) on conflict (user_id) do nothing;
  return co.id;
end $$;

create or replace function public.leave_corner(p_corner uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
begin
  delete from corner_members where corner_id = p_corner and user_id = me;
  -- the last one out turns off the lights
  if not exists (select 1 from corner_members where corner_id = p_corner) then
    delete from corners where id = p_corner;
  elsif exists (select 1 from corners where id = p_corner and created_by = me) then
    -- hand the corner over to the longest-standing member (subscription stays until it lapses)
    update corners set created_by = (select user_id from corner_members where corner_id = p_corner order by joined_at limit 1)
      where id = p_corner;
  end if;
end $$;

create or replace function public.update_corner(
  p_corner uuid, p_since date default null, p_reunion date default null,
  p_clear_reunion boolean default false, p_name text default null
) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_auth();
  if not is_member(p_corner) then raise exception 'not_member'; end if;
  update corners set
    since = coalesce(p_since, since),
    reunion = case when p_clear_reunion then null else coalesce(p_reunion, reunion) end,
    name = coalesce(nullif(btrim(p_name), ''), name)
  where id = p_corner;
end $$;

create or replace function public.set_my_name(p_name text) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := require_auth();
begin
  if coalesce(btrim(p_name), '') = '' then raise exception 'name_required'; end if;
  insert into profiles(id, display_name) values (me, btrim(p_name))
    on conflict (id) do update set display_name = excluded.display_name;
  update corner_members set display_name = btrim(p_name) where user_id = me;
end $$;

create or replace function public.set_trackers(p_corner uuid, p_trackers jsonb) returns void
language plpgsql security definer set search_path = public as $$
declare
  t jsonb;
  i int := 0;
  keep text[] := '{}';
begin
  perform require_auth();
  if not is_member(p_corner) then raise exception 'not_member'; end if;
  for t in select * from jsonb_array_elements(coalesce(p_trackers, '[]'::jsonb)) loop
    insert into trackers(corner_id, id, title, style, is_custom, sort)
      values (p_corner, t->>'id', t->>'title', t->>'style', coalesce((t->>'isCustom')::boolean, false), i)
      on conflict (corner_id, id) do update set title = excluded.title, sort = excluded.sort;
    keep := keep || (t->>'id');
    i := i + 1;
  end loop;
  delete from trackers where corner_id = p_corner and not (id = any(keep));
end $$;

create or replace function public.bump_tracker(p_corner uuid, p_tracker text, p_delta int default 1) returns int
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
  result int;
begin
  if not is_member(p_corner) then raise exception 'not_member'; end if;
  if p_delta not in (-1, 1) then raise exception 'bad_delta'; end if;
  insert into tracker_counts(corner_id, tracker_id, user_id, count)
    values (p_corner, p_tracker, me, greatest(p_delta, 0))
    on conflict (corner_id, tracker_id, user_id)
    do update set count = greatest(tracker_counts.count + p_delta, 0), updated_at = now()
    returning count into result;
  return result;
end $$;

create or replace function public.set_status(
  p_state text, p_source text default 'manual', p_since timestamptz default null,
  p_battery real default null, p_charging boolean default null, p_next_alarm timestamptz default null
) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := require_auth();
begin
  insert into statuses(user_id, state, source, since, battery, charging, next_alarm, updated_at)
    values (me, p_state, p_source, coalesce(p_since, now()), p_battery, p_charging, p_next_alarm, now())
  on conflict (user_id) do update set
    since = case when statuses.state = excluded.state then statuses.since else coalesce(p_since, now()) end,
    state = excluded.state, source = excluded.source,
    battery = coalesce(excluded.battery, statuses.battery),
    charging = coalesce(excluded.charging, statuses.charging),
    next_alarm = excluded.next_alarm, updated_at = now();
end $$;

create or replace function public.set_steps(p_steps int, p_day date) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := require_auth();
begin
  insert into statuses(user_id, steps_today, steps_day) values (me, greatest(p_steps, 0), p_day)
  on conflict (user_id) do update set steps_today = greatest(p_steps, 0), steps_day = p_day;
end $$;

-- coarse (~100 m) position, used only for the distance between members
create or replace function public.set_location(p_lat double precision, p_lon double precision) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := require_auth();
begin
  insert into locations(user_id, lat, lon, updated_at) values (me, round(p_lat::numeric, 3), round(p_lon::numeric, 3), now())
  on conflict (user_id) do update set lat = excluded.lat, lon = excluded.lon, updated_at = now();
end $$;

create or replace function public.clear_location() returns void
language sql security definer set search_path = public as $$
  delete from locations where user_id = auth.uid();
$$;

create or replace function public.km_between(lat1 double precision, lon1 double precision,
                                             lat2 double precision, lon2 double precision) returns double precision
language sql immutable as $$
  select 6371 * 2 * asin(sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2) +
    cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lon2 - lon1) / 2), 2)));
$$;

-- rate-limited: the same person can't send more than one nudge every 3 seconds
create or replace function public.send_nudge(p_corner uuid, p_kind text default 'miss') returns bigint
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
  nid bigint;
begin
  if not is_member(p_corner) then raise exception 'not_member'; end if;
  if exists (select 1 from nudges where corner_id = p_corner and from_user = me
             and created_at > now() - interval '3 seconds') then
    raise exception 'too_fast';
  end if;
  insert into nudges(corner_id, from_user, kind) values (p_corner, me, p_kind) returning id into nid;
  return nid;
end $$;

create or replace function public.set_push_token(p_token text, p_sandbox boolean) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := require_auth();
begin
  insert into profiles(id, apns_token, apns_sandbox) values (me, p_token, p_sandbox)
  on conflict (id) do update set apns_token = excluded.apns_token, apns_sandbox = excluded.apns_sandbox;
end $$;

-- Called by the creator's app with the expiry of their verified StoreKit subscription.
-- TODO(server-verify): validate with the App Store Server API (signed transaction) in an Edge Function.
create or replace function public.set_premium(p_corner uuid, p_until timestamptz) returns void
language plpgsql security definer set search_path = public as $$
declare me uuid := require_auth();
begin
  if not exists (select 1 from corners where id = p_corner and created_by = me) then
    raise exception 'not_owner';
  end if;
  update corners set premium_until = greatest(coalesce(premium_until, p_until), p_until) where id = p_corner;
end $$;

-- Everything a screen or widget needs, in one call. Never contains coordinates.
create or replace function public.corner_snapshot() returns jsonb
language plpgsql stable security definer set search_path = public as $$
declare
  me uuid := require_auth();
  c record;
  loc_me record;
  result jsonb;
begin
  select co.* into c from corners co join corner_members m on m.corner_id = co.id
    where m.user_id = me order by m.joined_at limit 1;
  if not found then return null; end if;
  select * into loc_me from locations where user_id = me;

  select jsonb_build_object(
    'id', c.id, 'kind', c.kind, 'name', c.name, 'since', c.since, 'reunion', c.reunion,
    'inviteCode', c.invite_code, 'createdBy', c.created_by, 'premiumUntil', c.premium_until,
    'me', me, 'now', now(),
    'members', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', m.user_id, 'name', m.display_name, 'joinedAt', m.joined_at,
        'status', case when s.user_id is null then null else jsonb_build_object(
          'state', s.state, 'source', s.source, 'since', s.since, 'updatedAt', s.updated_at,
          'battery', s.battery, 'charging', s.charging, 'nextAlarm', s.next_alarm,
          'steps', case when s.steps_day = current_date then s.steps_today else null end) end,
        'km', case when m.user_id <> me and loc_me.user_id is not null and l.user_id is not null
                   then round(km_between(loc_me.lat, loc_me.lon, l.lat, l.lon)::numeric, 1) end
      ) order by m.joined_at)
      from corner_members m
      left join statuses s on s.user_id = m.user_id
      left join locations l on l.user_id = m.user_id
      where m.corner_id = c.id), '[]'::jsonb),
    'trackers', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', t.id, 'title', t.title, 'style', t.style, 'isCustom', t.is_custom,
        'counts', coalesce((select jsonb_object_agg(tc.user_id::text, tc.count)
                            from tracker_counts tc where tc.corner_id = t.corner_id and tc.tracker_id = t.id), '{}'::jsonb)
      ) order by t.sort)
      from trackers t where t.corner_id = c.id), '[]'::jsonb),
    'lastNudge', (
      select jsonb_build_object('from', n.from_user, 'kind', n.kind, 'at', n.created_at)
      from nudges n where n.corner_id = c.id and n.from_user <> me order by n.created_at desc limit 1)
  ) into result;
  return result;
end $$;

-- App Store requirement: an account can be deleted from inside the app.
create or replace function public.delete_my_account() returns void
language plpgsql security definer set search_path = public, auth as $$
declare
  me uuid := require_auth();
  c uuid;
begin
  for c in select corner_id from corner_members where user_id = me loop
    perform leave_corner(c);
  end loop;
  delete from auth.users where id = me;   -- cascades to profile, status, location, counts, nudges
end $$;

-- lock everything down: RPCs for signed-in users only
revoke all on all functions in schema public from public, anon;
grant execute on function
  public.create_corner(text, text, date, text, date, jsonb),
  public.peek_invite(text),
  public.join_corner(text, text),
  public.leave_corner(uuid),
  public.update_corner(uuid, date, date, boolean, text),
  public.set_my_name(text),
  public.set_trackers(uuid, jsonb),
  public.bump_tracker(uuid, text, int),
  public.set_status(text, text, timestamptz, real, boolean, timestamptz),
  public.set_steps(int, date),
  public.set_location(double precision, double precision),
  public.clear_location(),
  public.send_nudge(uuid, text),
  public.set_push_token(text, boolean),
  public.set_premium(uuid, timestamptz),
  public.corner_snapshot(),
  public.delete_my_account()
to authenticated;
grant execute on function public.is_member(uuid), public.shares_corner(uuid) to authenticated;
revoke insert, update, delete on all tables in schema public from anon, authenticated;
