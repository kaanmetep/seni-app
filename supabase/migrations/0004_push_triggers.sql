-- Push: new nudges and status changes call the `notify` Edge Function through pg_net.
-- The shared secret lives in a private table (no RLS policy → unreadable through the API).
create extension if not exists pg_net;

create table if not exists public.app_secrets (name text primary key, value text not null);
alter table public.app_secrets enable row level security;
revoke all on public.app_secrets from anon, authenticated;

create or replace function public.call_notify(payload jsonb) returns void
language plpgsql security definer set search_path = public, extensions as $$
declare
  secret text := (select value from app_secrets where name = 'hook_secret');
begin
  if secret is null then return; end if;
  perform net.http_post(
    url := 'https://mgkjcelnselpbovpqlmm.supabase.co/functions/v1/notify',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-seni-hook', secret),
    body := payload);
end $$;
revoke all on function public.call_notify(jsonb) from public, anon, authenticated;

create or replace function public.on_nudge() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform call_notify(jsonb_build_object('type', 'nudge', 'id', new.id));
  return new;
end $$;

drop trigger if exists nudge_push on public.nudges;
create trigger nudge_push after insert on public.nudges for each row execute function public.on_nudge();

-- only real changes of state (not battery ticks) wake the others
create or replace function public.on_status() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' and old.state = new.state then return new; end if;
  perform call_notify(jsonb_build_object('type', 'status', 'user_id', new.user_id, 'state', new.state, 'source', new.source));
  return new;
end $$;

drop trigger if exists status_push on public.statuses;
create trigger status_push after insert or update of state on public.statuses for each row execute function public.on_status();
