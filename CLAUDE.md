# Seni

Home-screen widget app for couples, best friends and friend groups. iOS first (Swift/SwiftUI, iOS 17+).
Product plan, research and design references: `/Users/kaan/KnowUsBetterApp/docs/widget-app/` (PLAN.md, onboarding/, screenshots/).

## Map: where everything lives

```
project.yml                      XcodeGen spec. Source of truth for targets/settings. .xcodeproj is generated, not committed.
App/                             The app shell. Thin: launch + routing only.
  Sources/SeniApp.swift          @main, registers fonts, starts PresenceEngine (no prompts).
  Sources/RootView.swift         Routes: onboarding → (later) home, settings, paywall.
  Sources/SeniShortcuts.swift    AppShortcutsProvider (Evdeyim/Dışarıdayım/Uyandım) + AppIntentsPackage pulling SeniPresence intents.
  Sources/PresenceDebugView.swift  DEBUG-only panel ("Durum testi" on the corner placeholder) to drive the presence layer.
  Resources/Assets.xcassets      App icon, launch color, accent color.
Packages/SeniKit/                Everything else, as a local Swift package with one target per layer.
  Sources/SeniCore/              Models + logic. No SwiftUI. Will be shared with the widget extension.
    ConnectionKind.swift         love only in v1 (bff/crew removed 2026-12-08; how to bring them back is in the file, old screens in docs/friend-modes/).
    Tracker.swift                Things counted together + the per-kind catalog shown in onboarding.
    OnboardingDraft.swift        Onboarding answers + invite code helpers.
    DraftStore.swift             Local persistence (UserDefaults; switch to App Group suite for widgets).
    DayCount.swift               "411 gündür birlikte".
    TurkishSuffix.swift          Name suffixes with vowel harmony (Ece'yi, Kaan'ı).
    Presence/                    PresenceStatus (home/out/onTheWay/sleeping/working + battery, since, source),
                                 PresenceSignals + PresenceResolver (all priority rules, pure, tested),
                                 PresenceStore (UserDefaults; signals, status, home point), WakeAlarmTime.
  Sources/SeniDesign/            The design system. Views never use raw colors/fonts.
    Palette.swift                All colors. Pink is the secondary color, used only as light (neon/glow).
    Typography.swift             Libre Caslon Text Bold for display/serif, system font for body.
    Motion.swift                 Easing, staggered `.rise()`, screen dissolve transition.
    SeniBackground.swift         Aged-black backdrop with breathing pink light leak + film grain.
    Controls.swift               GoButton (round arrow), PillButton, TextAction, Hairline, SelectionDot.
    Neon.swift                   NeonTint (+ environment), ThreadFigure (heart/rings/loops, one calligraphic stroke), ThreadStroke, ThreadMark (writes in, flickers on, glint), NeonUnderline. App icon: scripts/make-icon.py mirrors the heart (`--v2`: thick neon tube with specular edge on a dark wall; the one shipped).
    KindStyle.swift              ConnectionKind → figure + tint.
    AppIconStyle.swift           Per-kind alternate app icons (offer only, never automatic) + AppIconThumb.
    Wordmark.swift               "seni" from Libre Caslon glyph outlines; the i's dot is a neon heart (lights after the opening mark, beats on tap).
    Haptics.swift                Named haptic phrases (heartbeat, clink, ripple, softBeat) = each mark's signature.
    ScenePieces.swift            NoteCard (notification-like), CountUpNumber, ScoreNumber, ThreadDivider.
    Parallax.swift               Tilt (CoreMotion, smoothed) + `.parallax(depth)`: layers drift a few points with the phone's tilt; off with Reduce Motion.
    LightMotes.swift             Faint dust drifting up through the light (first screen), LiveDot.
    LineIcons.swift              Hand-drawn status icons (home, out, on the way, waiting, sleeping, coffee, book).
    TrackerArt.swift             Line drawing per tracker (calendar, hourglass, swirl = Tuvalet ligi, pins = km, footsteps…), accent lit when chosen.
    PhraseReveal.swift           A sentence arriving word group by word group at reading pace (+ timing, FlowLayout).
    PhoneMock.swift              Line-language iPhone (titanium edge, island, status bar, tinted wallpaper); screen laid out at 393×852 and scaled.
    WidgetPieces.swift           In-app renderings of widgets (StatusTile, PairWidget, NumberWidget).
    GroupSketch.swift            The 4 groups' line drawings for home cards (copied from onboarding GroupDecor; TODO merge).
    Tile.swift                   Tiles (post-paywall language): TileSurface (soft surface lit from above, optional tint glow),
                                 `.tile()`, TileCaption, TileChip, TilePressStyle, RoundIconButton.
    Resources/                   Fonts (OFL) + grain.png.
  Sources/SeniPresence/          On-device status detection. Depends on SeniCore only. Everything is `#if os(iOS)`.
    PresenceEngine.swift         @MainActor singleton: detectors → signals → resolver → `status`; `onPublish` + TODO(backend).
    LocationAuthorizer.swift     While Using → Always upgrade, one-shot fix.
    HomeGeofence.swift           CLMonitor circle around home (+ CLServiceSession on iOS 18+).
    MotionActivityReader.swift   CoreMotion activity → walking/automotive/… signal.
    BatteryReader.swift          UIDevice battery, rounded to 5 %.
    PresenceIntents.swift        Shortcuts intents + SeniFocusFilter (SetFocusFilterIntent: Uyuyor/Çalışıyor).
    WakeAlarmService.swift       AlarmKit wake-up alarms (iOS 26+, guarded) + stop intent = "Uyandım".
  Sources/SeniOnboarding/        Onboarding feature.
    OnboardingFlow.swift         Public entry view; maps steps to screens.
    OnboardingStep.swift         Step order. Add a screen here first.
    OnboardingModel.swift        @Observable state; saves the draft on every change.
    OnboardingCopy.swift         All kind/name-dependent sentences.
    StepScaffold.swift           Shared layout: top bar, content, bottom row (note + forward button).
    Steps/                       One file per screen: Welcome (first screen), Groups, Preview, (paywall injected), About, Save, Invite, SignInSheet.
    JoinFlow.swift               "Davet kodum var": key → "Kaan seni bekliyor." → name → Apple → joined.
    AppleSignIn.swift            Sign in with Apple button + nonce; DEBUG `-seniTestUser email pw` uses a test account.
  Sources/SeniHome/              Everything after onboarding (no "köşe" in the UI; code still says corner).
    HomeView.swift               Home = header → 4 long low GroupCards (Şu an./Sayaçlar./Hedefler./Ligler.) → HomeHeart.
                                 Card opens GroupDetailSheet (the old bento tiles live there). Owns sheets + ArrivalView cover.
    HomeGroups.swift             GroupCard, GroupSummary (card lines), GroupDetailSheet. (No özledim/heart: removed 2026-12-08; nudges table/RPC still on the server, unused.)
    ArrivalView.swift            "Ece geldi." full screen when a new member appears in the snapshot (CornerModel.arrived).
    HomeTiles.swift              PartnerTile, CrewTile (people grid + free seat), InviteTile (waiting), MeTile,
                                 DaysTile, CountdownTile, VersusTile
                                 (tap +1 / hold −1), DistanceTile, StepsTile (one-tap "Paylaş").
    Sheets.swift                 SheetHeader, `.seniSheet()`, StatusPicker, DatePickSheet.
    SettingsView.swift           Profile tile + grouped tile rows; TextEditSheet, AlarmSheet, TrackerEditor.
    CornerModel.swift            Live snapshot + all actions (optimistic). HomeCopy.swift = every home sentence.
    Setup/                       First-run permission guide (full screen after sign-up): SetupGuide (intro → one page per
                                 permission → summary; also the home warning tile), SetupModel (reads the phone, asks,
                                 infers failures from inactive→active, auto-retries, 21:00 "Evde misin?" reminder, log),
                                 SetupCopy (every sentence), SupportSheet ("Bize yaz" → send_support RPC, Mail fallback).
                                 Rules (what counts as broken, step order) are pure in SeniCore/SetupDiagnosis.swift.
                                 Debug: `-seniFixture pair -seniSetup` (first run) or `-seniSetup review` (summary) or `-seniSetup widget`
                                 (one step). Last steps = home widget then lock-screen widget (WidgetHowTo / SetupHowTo LockHowTo;
                                 done when WidgetCenter sees them); sleep step plays SleepHowTo (Odak › Uyku › bottom › Filtre Ekle).
                                 DEBUG Settings › Geliştirici: "Partner davetle katıldı" (CornerModel.devSimulateJoin → ArrivalView),
                                 "Partnerin gözünden gör" (devViewAsPartner: me = partner, local only; bottom strip returns),
                                 "Her şeyi sil" (devResetEverything). SettingsView body sections are AnyView-boxed on purpose (device stack crash).
    Fixtures.swift               DEBUG local snapshots for `-seniFixture`.
  Tests/SeniCoreTests/           Unit tests for SeniCore (PresenceTests = resolver rules, alarm times).
scripts/                         generate.sh, run-sim.sh, run-device.sh, test.sh, make-icons.sh (all 3 icons from the mark geometry)
```

## Rules

- Dependencies only go downwards: feature targets → SeniDesign → SeniCore. Features never import each other.
- New feature = new target in `Packages/SeniKit/Package.swift` (e.g. `SeniHome`, `SeniPaywall`), routed from `RootView`.
- Colors only from `Palette`, fonts only from `Typography`, motion only from `Motion`.
- Design language: aged black, warm off-white serif headlines, pink only as neon light.
  Everything after the paywall (home, settings, sheets, save/invite/join) is built from **tiles**: soft rounded
  surfaces lit from above (`Tile.swift`: `TileSurface`, `.tile()`, `TileCaption`, `TileChip`). Kaan asked for this
  explicitly (compact bento home, "kutu kutu"); it overrides the old "hairlines instead of boxes" rule there.
  Onboarding before the paywall keeps hairlines. No emoji icons, no colored words in headlines, nothing that bounces.
  The user rejects "AI slop" hard.
- Never say "köşe" in anything user-facing (UI, share text, push, store copy). Code names (`corner`, `CornerModel`) stay.
- UI strings are Turkish source strings (`developmentLanguage: tr`); Xcode extracts them into a String Catalog.
- After adding/removing files: `scripts/generate.sh`.

## Commands

- `scripts/run-sim.sh` build + launch in the simulator
- `scripts/run-device.sh` build + install + launch on a connected iPhone (team X7LR832FZJ, bundle `app.getseni.ios`)
- `scripts/test.sh` unit tests · `python3 -I scripts/backend-test.py` backend E2E (RLS, invites, capacity…)
- `scripts/sql.sh <file>` / `scripts/sql.sh -e "select …"` run SQL on Supabase (needs Secrets/supabase.env)
- Simulator E2E: `xcrun simctl launch booted app.getseni.ios -seniTestUser <email> <pw> -seniFakePremium` (test users in Secrets/test-users.env)
- Debug: `-seniFixture <pair|waiting|long|empty|reunionToday|noLocation|locked>` opens home (or the
  lapsed paywall) on a local snapshot, no network. `-seniSignIn` + `-seniTestUser email pw` signs that test user in at
  launch (switches users). `-seniSignOut` signs out and forgets local state first (fresh join tests).
- E2E against the real backend: create throwaway users and act as "the other person" with a small admin-API script
  (see docs/NIGHT.md, Night 3); `python3 -I scripts/backend-test.py` covers RPCs and RLS.
- Debug: launch with `-seniStep N` (OnboardingStep raw value) to open straight on a screen, e.g. `xcrun simctl launch booted app.getseni.ios -seniStep 4`

## Not built yet

Auth (Save step buttons are stubs: `TODO(auth)`), backend (presence sync: `TODO(backend)` in PresenceEngine), widget extension + App Group, home screen, paywall, Android, product UI for presence permissions/alarms.
