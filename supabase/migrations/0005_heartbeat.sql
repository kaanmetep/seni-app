-- "Kalp atışı": hold the heart to send your heartbeat (felt as haptics on the other phone).
alter table public.nudges drop constraint if exists nudges_kind_check;
alter table public.nudges add constraint nudges_kind_check check (kind in ('miss', 'poke', 'call', 'beat'));
