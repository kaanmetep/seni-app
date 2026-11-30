-- Push when someone takes the lead in a "kim önde" tracker: "Arda Tuvalet liginde öne geçti. 5 · 3".
-- Only a real overtake (was behind or level with someone who had at least 1, now strictly ahead),
-- and at most once per person, tracker and 10 minutes, so +1 / −1 / +1 can't spam.
create table if not exists public.lead_pushes (
  corner_id uuid not null,
  tracker_id text not null,
  user_id uuid not null,
  at timestamptz not null default now(),
  primary key (corner_id, tracker_id, user_id)
);
alter table public.lead_pushes enable row level security;
revoke all on public.lead_pushes from anon, authenticated;

create or replace function public.on_count() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  before int := case when tg_op = 'UPDATE' then old.count else 0 end;
  best_other int;
  last_at timestamptz;
begin
  if new.count <= before then return new; end if;
  select coalesce(max(count), 0) into best_other from tracker_counts
    where corner_id = new.corner_id and tracker_id = new.tracker_id and user_id <> new.user_id;
  if best_other < 1 or before > best_other or new.count <= best_other then return new; end if;
  select at into last_at from lead_pushes
    where corner_id = new.corner_id and tracker_id = new.tracker_id and user_id = new.user_id;
  if last_at is not null and last_at > now() - interval '10 minutes' then return new; end if;
  insert into lead_pushes(corner_id, tracker_id, user_id, at) values (new.corner_id, new.tracker_id, new.user_id, now())
    on conflict (corner_id, tracker_id, user_id) do update set at = now();
  perform call_notify(jsonb_build_object('type', 'lead', 'corner_id', new.corner_id, 'tracker_id', new.tracker_id,
                                         'user_id', new.user_id, 'mine', new.count, 'theirs', best_other));
  return new;
end $$;

drop trigger if exists count_push on public.tracker_counts;
create trigger count_push after insert or update of count on public.tracker_counts
  for each row execute function public.on_count();

-- the toilet tracker's new name, for corners created before the rename
update public.trackers set title = 'Tuvalet ligi' where id = 'poop' and title = 'Büyük işler';
