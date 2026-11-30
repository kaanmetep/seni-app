-- Any member who subscribes covers the whole corner (not only its creator), so a member of a
-- corner whose subscription lapsed can bring it back themselves.
create or replace function public.set_premium(p_corner uuid, p_until timestamptz) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform require_auth();
  if not is_member(p_corner) then raise exception 'not_member'; end if;
  update corners set premium_until = greatest(coalesce(premium_until, p_until), p_until) where id = p_corner;
end $$;
