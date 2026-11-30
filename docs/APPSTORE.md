# App Store: what to enter and what is still on Kaan

## Before the first TestFlight build (Kaan, ~20 min)
1. **App Store Connect → New App**: name `seni`, bundle `app.getseni.ios`, SKU `seni-ios`, primary language Turkish.
2. **Subscriptions** (App Store Connect → Monetization → Subscriptions):
   - Group: `seni Premium`
   - `app.getseni.ios.premium.yearly` — 1 year — $29.99 — Introductory offer: Free, 3 days
   - `app.getseni.ios.premium.monthly` — 1 month — $4.99 — Introductory offer: Free, 3 days
   - Same ids are in `App/Seni.storekit` (local StoreKit testing: run from Xcode, Product › Scheme uses it).
3. **Capabilities** are requested automatically by Xcode signing (Sign in with Apple, App Groups
   `group.app.getseni.ios`, Keychain Sharing, Push Notifications, Associated Domains). If Xcode asks, let it
   register the widget id `app.getseni.ios.widgets` too.
4. **APNs key**: developer.apple.com → Keys → + → Apple Push Notifications service. Then set the Supabase
   Edge Function secrets `APNS_KEY` (the .p8 file contents), `APNS_KEY_ID` (10 chars). `APNS_TEAM_ID` is set.
   Until then everything works except the actual push delivery (the function logs instead).
5. **Privacy policy URL**: host `web/privacy.html` at `https://getseni.app/privacy` (the app links there).
   Terms: the app uses Apple's standard EULA link.
6. **getseni.app**: buy the domain; for invite links to open the app, serve an `apple-app-site-association`
   with `applinks` for `X7LR832FZJ.app.getseni.ios` and path `/j/*`. Until then the key works by typing it.
7. Archive: Xcode → Product → Archive (Release). `aps-environment` is switched to production by export.

## Listing (Turkish)
**Name:** seni
**Subtitle (30):** Sevdiğin, ana ekranında
**Promotional text:** Evde mi, yolda mı, uyuyor mu? Sevgilin, en yakın arkadaşın ya da grubun; hep ana ekranında.

**Description:**
seni, sevdiğin insanlar hep ana ekranında olsun diye var.

Ne yaptığını gör
Evde mi, yolda mı, uyuyor mu? Widget'ın kendiliğinden güncellenir. Eve vardığında haberin olur.

Özlediğini hissettir
Tek dokunuş, yazmadan. Widget'tan bile.

Her günü sayın
Kaç gündür birliktesiniz, kavuşmaya kaç gün kaldı, aranızda kaç km var. Bir de “Tuvalet ligi”: kim önde?

Sevgilinle, en yakın arkadaşınla ya da en fazla 6 kişilik grubunla.

Gizliliğin önce gelir: tam konumun asla paylaşılmaz. Sadece “Evde / Dışarıda” ve km.

Abonelik: 3 gün ücretsiz, sonra aylık ya da yıllık. Tek abonelik herkesi kapsar: sevgilini, arkadaşını ya da bütün grubu. İstediğin an App Store ayarlarından iptal edebilirsin.

**Keywords (100):** widget,sevgili,çift,uzak mesafe,özledim,arkadaş,konum,durum,gün sayacı,ana ekran,ilişki,bff
**Category:** Lifestyle (secondary: Social Networking)
**Age rating:** 12+ (no objectionable content; user-generated names only between invited people)

## App Privacy (nutrition label)
Data linked to the user, not used for tracking:
- Contact Info: none (Apple private relay email is not stored)
- User Content: Other User Content (names, tracker titles) — App Functionality
- Location: Coarse Location — App Functionality (optional, distance only)
- Health & Fitness: Fitness (step count, optional) — App Functionality
- Identifiers: User ID — App Functionality
- Usage/Diagnostics: none
No third-party analytics, no ads, no tracking.

## Review notes (paste into App Review Information)
seni is a home-screen widget app for couples/friends. Sign in with Apple, then subscribe (3-day free trial,
sandbox). To see a full corner without a second device: after creating a corner, the invite key is shown;
a second Apple ID can join with "Davet kodum var" on the first screen. Location and Motion are optional
(Settings › Otomatik durum) and only used to show "Evde / Yolda" and the distance in km; exact coordinates
are never shown to anyone. Account deletion: Ayarlar › Hesabımı sil.
