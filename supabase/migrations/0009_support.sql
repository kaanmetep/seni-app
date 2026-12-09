-- "Bize yaz" from inside the app (setup guide, settings). The phone attaches a short technical
-- summary (permissions, iOS version, what the setup guide saw) so the user only has to say
-- what went wrong. Nobody can read these from the app; they are read with the service role.

create table if not exists public.support_requests (
  id bigint generated always as identity primary key,
  user_id uuid references auth.users(id) on delete set null,
  corner_id uuid,
  topic text not null default 'general',
  message text not null default '',
  diagnostics jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  handled_at timestamptz
);
create index if not exists support_requests_open on public.support_requests (created_at desc) where handled_at is null;
alter table public.support_requests enable row level security;
revoke all on public.support_requests from anon, authenticated;

-- Returns the new request's id. At most 6 an hour per person (a stuck button can't flood it).
create or replace function public.send_support(p_topic text, p_message text, p_diagnostics jsonb)
returns bigint
language plpgsql security definer set search_path = public as $$
declare
  me uuid := require_auth();
  corner uuid;
  new_id bigint;
begin
  if (select count(*) from support_requests where user_id = me and created_at > now() - interval '1 hour') >= 6 then
    raise exception 'too_many';
  end if;
  select corner_id into corner from corner_members where user_id = me limit 1;
  insert into support_requests(user_id, corner_id, topic, message, diagnostics)
  values (me, corner, left(coalesce(nullif(p_topic, ''), 'general'), 40), left(coalesce(p_message, ''), 2000),
          coalesce(p_diagnostics, '{}'::jsonb))
  returning id into new_id;
  return new_id;
end $$;
revoke all on function public.send_support(text, text, jsonb) from public, anon;
grant execute on function public.send_support(text, text, jsonb) to authenticated;
