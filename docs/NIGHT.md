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

Later in the night: kalp atışı (hold the heart → the other phone feels four heartbeats), widget glow
"Ece seni özledi · 5 dk", partner name on the waiting screen, years on "kaç yıllık" trackers, wake-up
alarm in Settings (iOS 26+), privacy manifests, version 1.0.0, account deletion verified from the UI.

## Waiting on Kaan (morning)
1. Plug in + unlock the iPhone, run `scripts/run-device.sh` (signing with the new capabilities already passed).
2. Try a real purchase from Xcode (Run uses App/Seni.storekit) and Sign in with Apple on the phone
   (the simulator path uses test accounts: `-seniTestUser`, see CLAUDE.md).
3. APNs key → Supabase function secrets `APNS_KEY`, `APNS_KEY_ID` (docs/APPSTORE.md step 4).
4. App Store Connect: app + the two subscription products (docs/APPSTORE.md), listing text is ready there.
5. Host web/privacy.html at getseni.app/privacy (+ AASA for invite links) once the domain is bought.
6. Supabase: the overnight access token `seni-claude-build` (Account → Access Tokens) can be revoked;
   it expires in 7 days anyway. You are still signed in to Supabase in the app's browser pane.
7. Test users (sim-*@seni.test) and their corners are in the database; delete them before launch:
   `scripts/sql.sh -e "delete from auth.users where email like '%@seni.test'"`.

## Known gaps (honest list)
- Purchases are trusted from the device (`TODO(server-verify)`): add App Store Server API verification.
- Real Sign in with Apple and real StoreKit purchases were not exercised in the simulator (no Apple ID /
  StoreKit config under simctl); both use the standard APIs and were compiled for device.
- Push delivery not verified end to end (no APNs key yet); triggers + function return 200.
- Distance and steps were tested on the backend, not with real device sensors.
