# Overnight build log (2026-11-30)

Goal (Kaan): finish Seni end to end, App Store-ready. Turkish only, iOS only, hard paywall
(monthly $4.99 / yearly $29.99, 3-day trial; the corner creator's subscription covers everyone),
Apple sign-in only, crew max 6, commit + push to main at every step.

## Done
- Supabase project `seni` (org "Seni", eu-central-1, ref mgkjcelnselpbovpqlmm). Keys in `Secrets/` (gitignored).
- Schema + RLS + RPCs: `supabase/migrations/0001_init.sql`. Apply with `scripts/sql.sh <file>`.
- Backend E2E tests: `python3 -I scripts/backend-test.py` (49 checks: auth, RLS, invites, capacity, trackers,
  distance without leaking coordinates, nudge rate limit, premium, leave/ownership, account deletion).
- Apple provider enabled (client id app.getseni.ios).

## Next
App client (SeniCloud), Apple sign-in, paywall, invite/join, home, settings, widgets, presence sync, push.

## Waiting on Kaan
- APNs key (.p8 + Key ID) → push notifications.
- App Store Connect: create the subscription group + products (ids in docs/STATE.md).
- Revoke the overnight Supabase access token `seni-claude-build` (expires in 7 days anyway).
