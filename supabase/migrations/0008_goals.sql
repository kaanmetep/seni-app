-- Goals ("Hedefler"): spor günleri, ders çalışma… Each member marks the days they did it;
-- home and widgets show this week's seven days side by side (a dot per day).

alter table public.trackers drop constraint trackers_style_check;
alter table public.trackers add constraint trackers_style_check
  check (style in ('daysSince', 'daysUntil', 'versus', 'distance', 'steps', 'goal'));

create table if not exists public.tracker_days (
  corner_id uuid not null,
  tracker_id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  day date not null,
  created_at timestamptz not null default now(),
  primary key (corner_id, tracker_id, user_id, day),
  foreign key (corner_id, tracker_id) references public.trackers(corner_id, id) on delete cascade
);
alter table public.tracker_days enable row level security;
drop policy if exists "member days" on public.tracker_days;
create policy "member days" on public.tracker_days for select using (public.is_member(corner_id));

-- Marks or unmarks one of my days on a goal. The day is the phone's local date; only the last
-- week (and tomorrow, for time zones ahead of the server) can be changed. Returns: marked now?
create or replace function public.toggle_goal_day(p_corner uuid, p_tracker text, p_day date) returns boolean
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
begin
  if not is_member(p_corner) then raise exception 'not_member'; end if;
  if p_day < current_date - 7 or p_day > current_date + 1 then raise exception 'bad_day'; end if;
  if not exists (select 1 from trackers where corner_id = p_corner and id = p_tracker and style = 'goal') then
    raise exception 'not_goal';
  end if;
  delete from tracker_days where corner_id = p_corner and tracker_id = p_tracker and user_id = me and day = p_day;
  if found then return false; end if;
  insert into tracker_days(corner_id, tracker_id, user_id, day) values (p_corner, p_tracker, me, p_day);
  return true;
end $$;
revoke all on function public.toggle_goal_day(uuid, text, date) from public, anon;
grant execute on function public.toggle_goal_day(uuid, text, date) to authenticated;
revoke insert, update, delete on public.tracker_days from anon, authenticated;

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
                            from tracker_counts tc where tc.corner_id = t.corner_id and tc.tracker_id = t.id), '{}'::jsonb),
        -- goals: the days each member marked, last 14 days (the app shows the current week)
        'days', coalesce((select jsonb_object_agg(d.user_id::text, d.days) from (
                            select td.user_id, jsonb_agg(td.day order by td.day) as days
                            from tracker_days td
                            where td.corner_id = t.corner_id and td.tracker_id = t.id
                              and td.day >= current_date - 14
                            group by td.user_id) d), '{}'::jsonb)
      ) order by t.sort)
      from trackers t where t.corner_id = c.id), '[]'::jsonb),
    'lastNudge', (
      select jsonb_build_object('from', n.from_user, 'kind', n.kind, 'at', n.created_at)
      from nudges n where n.corner_id = c.id and n.from_user <> me order by n.created_at desc limit 1)
  ) into result;
  return result;
end $$;

