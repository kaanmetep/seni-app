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

- App: SeniCloud client, Apple sign-in (+ DEBUG test accounts), paywall (StoreKit 2, local .storekit),
  create corner at save, invite with the real key, "Davetim var" join flow, "Hesabım var" sign-in,
  home (partner/crew/waiting, my status + picker, heart: tap = özledim, hold = kalp atışı, live trackers,
  reunion date), settings (names, dates, trackers editor, automatic status, distance/steps sharing, app icon,
  subscription, legal, leave/sign out/delete account), widgets (status small/medium/lock screen with an
  interactive "Özledim", days, countdown, score, distance; nudge glow on the widget), push (Edge Function
  `notify` + triggers: özledim, kalp atışı, "eve vardı", silent refresh), presence → server sync.
- Verified in the simulator end to end with test users: fresh onboarding → corner on the server → home;
  join with a key; nudge from app and from the widget; status change; reunion date; crew corner (amber);
  locked paywall when the subscription lapses; Release build compiles; 24 unit tests + 49 backend checks.

## Waiting on Kaan
- APNs key (.p8 + Key ID) → push notifications.
- App Store Connect: create the subscription group + products (ids in docs/STATE.md).
- Revoke the overnight Supabase access token `seni-claude-build` (expires in 7 days anyway).
