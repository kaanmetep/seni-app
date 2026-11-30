-- The join screen checks the key before the person has signed in.
-- Returns only the host's first name, the kind and whether it is full (8-char keys, ~8.5e11 space).
grant execute on function public.peek_invite(text) to anon;
