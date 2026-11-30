# Seni: where we are (handoff, 2026-11-30)

Read this together with `/Users/kaan/Seni/CLAUDE.md` (code map + rules) before doing anything.
Product plan and early research: `/Users/kaan/KnowUsBetterApp/docs/widget-app/PLAN.md`.

## The product in one line
Home-screen widget app for a partner, a best friend or a friend group: see what they're doing
(status + place + duration), "miss you"/nudge taps, counters, days together. iOS first, native Swift.
Name **seni** (always lowercase in the UI), domain getseni.app (not bought yet), bundle `app.getseni.ios`.

## How Kaan works (important)
- Writes in casual Turkish; answer in Turkish. He tests every change **on his iPhone** — always finish
  with `scripts/run-device.sh` (phone must be unlocked) and send a simulator screenshot/board.
- Taste: "high-end", calm, cozy, dark. He rejects anything that looks like **AI slop / cheap**:
  emoji icons, bordered boxes everywhere, colored words in headlines, generic AI stock photos,
  busy layouts, things that bounce. He likes: the calligraphic neon heart, line drawings like the
  "Evde" house tile, Libre Caslon serif, slow-but-not-sluggish motion, hairlines, sweet details.
- He iterates fast on feel (timing, size, spacing). Make the change, verify in the simulator
  (screenshots lag ~1–2 s behind taps; wait before judging), install on the phone, explain briefly.
- He gives feedback per element; keep each effect a separate piece so it can be removed alone.

## Onboarding as built (Packages/SeniKit/Sources/SeniOnboarding)
1. **Who** (`WhoStep`): mark writes itself in (2.9 s, pen-tip light, neon flicker, glint, haptic
   signature), then question "seni'yi kiminle kullanacaksın?" (small sans) and three choices visible at
   once: **Sevgilimle. / Arkadaşımla. / Arkadaş grubumla.** (big serif). Always opens on Sevgilimle.
   Switching: old mark dissolves, light burst, new mark writes in (1.55 s), neon underline slides,
   tint changes (rose → mint → amber). Words arrive at 1.6 s on launch. Live example line under the
   choices (typewriter + live dot): Elif "şu an uyuyor · alarmına 7 dk var" / Zeynep "10 dk'ya kapında" /
   "3 kişi şu an dışarıda · biri yolda". "Hesabım var" bottom-left (stub alert). Faint light motes.
   Mark reacts to taps (beat + flash + glint + haptic).
2. **Hero / intro** (`HeroStep`): no mark, no title. Three scenes per kind, separated by `ThreadDivider`
   (wavy light thread, 1.45 s, glittering dust cloud only at the moving tip):
   scattered status cards → stacked notification cards + text → text + count-up number.
   Pacing `Pace.first` = 0.1 / 2.1 / 3.2 / 4.9 / 6.0 / finale 7.1 s; `Pace.again` (back nav) ≈ 2 s.
   Finale "ve çok daha fazlası." with a light sweep (no dots), then "Başlayalım".
   Each scene's sentence arrives word group by word group (`PhraseReveal`, reading pace); the thread to the
   next scene starts as soon as the last group appears, so `Pace.first` is computed from the copy.
3. **Trackers** ("Neyi sayalım?", 01 — 02). Love shelf, exactly (Kaan): Birlikte kaç gün (only default) ·
   Kavuşmaya kaç gün · Tuvalet ligi (poop) · Aranızda kaç km · Adım sayısı · Kendin yaz.
   Layout: a contact sheet, two columns divided by hairlines (no boxes); each
   tracker is a `TrackerArt` line drawing + serif label; chosen = bright with its light on + SelectionDot, others 0.3
   and unlit. Last cell "Kendin yaz" (pen). The sheet fades out under the title and above the bottom row.
4. **About** ("Biraz sizden bahsedelim.", 02 — 02): names side by side joined by a Caslon "&", date below, big day
   count in a faint tint bloom. No subtitles on either screen (Kaan: title alone is enough).
5. **Preview**: Evde / Dışarıda line drawings (NeonUnderline on the chosen one), a LiveDot note
   "Gerçekte konumunla kendiliğinden değişir.", and a `PhoneMock` rising from below (top half visible, fades into
   the dark behind the bottom row) whose home screen shows the real-size widgets; choosing Evde/Dışarıda changes
   the user's tile live. Bottom-left still offers the per-mode app icon.
6. **Save** (Apple/Google buttons are stubs: `TODO(auth)`), 7. **Invite** (key code, ShareLink). Not polished yet.

## Design system (Packages/SeniKit/Sources/SeniDesign)
- Marks: `ThreadFigure` heart / rings / loops (one calligraphic stroke, same lead-in and tail),
  `ThreadMark` renders + animates them. App icons (3) come from `scripts/make-icons.sh`, which mirrors
  the geometry in `scripts/make-icon.py` — keep both in sync when the heart changes.
- `NeonTint` (rose/mint/amber) flows through the environment; `ConnectionKind.tint/figure`.
- `Rise` entrance (1.0 s, 12 pt, blur 5, stagger 0.08) and elements are not tappable until they've arrived.
- Status line icons (house, road, waiting, moon, coffee, book) in `LineIcons.swift` use Canvas;
  they must be converted to Shape/Path before they can be used inside WidgetKit.
- Wordmark "seni" = `Wordmark` view: Libre Caslon Text Bold drawn from the font's own glyph outlines
  (CoreText), the i's dot replaced by a small heart positioned from the real dot's bounds (1.36× its width).
  On the first launch it starts ink, switches on in the neon tint at 3.25 s (after the big mark) with
  two flicker dips + one lub-dub; otherwise already lit. Slow glow breathing; tap = beat + flash + soft haptic.
  App icons were NOT changed for this.

## Automatic status (decided with Kaan, not built)
Detect statuses instead of typing them: home geofence via `CLMonitor` (needs "Always" location; ask after showing
value, promise "only home/away, never exact location"), CoreMotion for "yolda", Focus Filter for sleeping/working,
battery, Shortcuts App Intents as a no-permission fallback, weather/local time for long distance.
Clock alarms can NOT be read by any app. "alarmına 7 dk var" is only real if the alarm is set inside seni
(AlarmKit, iOS 26+; idea: "sevgilin seni uyandırsın"). Proposed as its own session (SeniPresence target).

## Presence detection (Packages/SeniKit/Sources/SeniPresence, 2026-11-30)
Statuses are detected on the phone and funnel into `PresenceEngine.shared.status`. No backend yet:
`onPublish` + `TODO(backend)` is where the sync goes (send state/source/since/battery/nextAlarm, never coordinates).
Priority rules live in `PresenceResolver` (SeniCore, unit-tested): manual (4 h, or until a newer geofence/Focus
change or a car trip) > Sleep focus (until "Uyandım") > yolda (confident car/bike, or walking ≤20 min after
leaving home) > Work focus > home geofence. Nothing known → no status, never a guess.

Real (code works, but only exercised through the DEBUG "Durum testi" panel; not tested on a device yet):
- Home geofence: `CLMonitor`, 150 m circle, home = "Evi burası yap" (one fix). Asks While Using, then the
  Always upgrade. No `UIBackgroundModes` needed; with Always, iOS relaunches the app on a crossing and
  `start()` in `SeniApp.init` reopens the monitor. With only While Using it works while the app runs.
- Motion: CoreMotion activity updates + a 15-min lookback after leaving home. Updates stop when the app is
  suspended, so "yolda" mostly comes from geofence-exit wakes.
- Battery: UIDevice, no permission. Nil in the simulator.
- Shortcuts / Siri: Evdeyim, Dışarıdayım, Uyandım (App Shortcuts, no permission).
- Focus Filter: "seni durumu" (Uyuyor / Çalışıyor). The user adds it per Focus in Settings → Focus; seni
  never sees other Focus modes. Turning the Focus off calls it with no value → `off`.
- AlarmKit (iOS 26+ only): schedule wake-ups, `alarmUpdates` → `nextAlarm` → "alarmına 7 dk var"
  (`WakeAlarmTime.countdownPhrase`). Stopping the alarm runs `WakeAlarmStopIntent` = Uyandım.
  Clock app alarms stay unreadable.

Stubbed / missing: backend sync and widget refresh; App Group store (PresenceStore uses .standard);
the value-first permission screens (only the debug panel asks); alarm-setting UI; no countdown alarms (they
would need a Live Activity widget); the motion/geofence path has not been tried on a real iPhone. Permission
copy is in `project.yml` (Turkish, "tam konumun telefonundan çıkmaz").

## Decisions already made
- Swift/SwiftUI, iOS 17 minimum (interactive widgets need 17; iPhone XS/XR and newer). Android later in Kotlin.
- Alternate app icons: offered to the user (never switched silently; iOS shows its own alert).
- Domain: getseni.app preferred (seni.love rejected, seni.app is a $300 premium).

## Built overnight (2026-11-30), see docs/NIGHT.md and docs/APPSTORE.md
Backend on Supabase (own project `seni`, eu-central-1), Apple sign-in, hard paywall (one subscription covers
the corner), save/invite/join, home, settings, widgets, push, presence sync, "kalp atışı".
Repo: github.com/kaanmetep/seni-app (main, pushed at every step).

## Not built yet
Android, English, server-side receipt verification, analytics.

## After the paywall (redesigned 2026-12-01, see docs/NIGHT.md "Night 2")
Tiles everywhere after the paywall; bento home with everything one tap away; settings as grouped tiles.
"köşe" is gone from everything user-facing (code still says corner).
