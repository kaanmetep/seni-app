-- New members start with no status instead of a made-up "Evde" (statuses.state defaults to 'home').
-- The row is created by the first real set_status / set_steps (both upsert).

CREATE OR REPLACE FUNCTION public.create_corner(p_kind text, p_my_name text, p_since date, p_name text DEFAULT NULL::text, p_reunion date DEFAULT NULL::date, p_trackers jsonb DEFAULT '[]'::jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
  return c;
end $function$;

CREATE OR REPLACE FUNCTION public.join_corner(p_code text, p_my_name text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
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
  return co.id;
end $function$;
