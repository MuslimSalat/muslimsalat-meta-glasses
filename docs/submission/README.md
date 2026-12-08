# Submission: MuslimSalat for Meta glasses

State on 8 December 2026, set up in the account owner's Wearables Developer Center (team 1042344362230737).

## Where it goes

Not the Meta Quest (Horizon) Store. Glasses apps go through the **Wearables Developer Center** (`wearables.developer.meta.com`). There is no public store for glasses apps yet; the route is a private **Beta release channel** with invited testers.

The glasses part is a module inside the MuslimSalat iPhone and Android apps. The Meta toolkit (lens card, voice launch) goes in the testers' build only. The glasses sound for store builds is designed but not built.

## Done in the portal

Project **MuslimSalat**, id `2623057981511155`.

| Setting | Value |
|---|---|
| iOS Team ID | `H4VP9ZS9FY` (Noora Labs Ltd) |
| iOS bundle id | `com.muslimsalat.app` |
| iOS universal link | `https://muslimsalat.com/wearables` |
| Android package | `com.muslimsalat.app` |
| Android app signature | `WEcK2i9wJcRSX3h7Z5pgZLhix0bqVpYehnbpexPyssk` |
| Capabilities | Display, Voice invocation (both experimental, testers only). No permissions needed |
| Listing | name MuslimSalat, the astrolabe icon (light and dark), `https://muslimsalat.com/privacy`, `https://muslimsalat.com/terms` |
| Version | 1.0.0 |

The app ID and client token are in `meta-app.local.properties` at the repo root (not committed).

**Android signature:** the SHA-256 of Play's *previous* app signing key (`58:47:0A:DA:…:F2:B2:C9`), base64url without padding. Play signs this app with hybrid keys, and Android 16 and older see that key as the signer. Meta has not said which key Android 17 devices need (meta-wearables-dat-android issue 243). A build installed any other way than from Play has a different signature.

## Testers' builds

The phone apps include the module only when asked to; their store builds are unchanged and contain nothing of Meta's. Both builds have two modes:

- `developer`: the tester switches on Developer Mode in the Meta AI app. Needs nothing from Meta's portal or muslimsalat.com.
- `release-channel`: the tester is invited to the Beta channel. Reads `meta-app.local.properties`.

iPhone (writes `apps/ios/MuslimSalatGlasses.xcodeproj`, not committed):

```bash
python3 -I apps/meta-glasses/ios/testers.py developer
```

Android:

```bash
cd apps/android && ./gradlew -Pglasses=developer :app:assembleDebug
```

For TestFlight, after `testers.py`, run in `apps/ios` (add `--upload` only when the owner says so):

```bash
PROJECT=MuslimSalatGlasses.xcodeproj APP_ENTITLEMENTS=MuslimSalatGlasses.xcodeproj/glasses/App.entitlements tools/release.sh <build> <work folder>
```

The iPhone build uses Bluetooth LE only (Meta's current guide), so it declares no external accessory and needs no MFi number. A testers' build uploaded to App Store Connect or Play must never be sent for public release.

For Play, with a version code Play has not taken yet:

```bash
android/play-bundle.sh <code>
```

It writes `dist/MuslimSalat-glasses-testers-<code>.aab` (not in git), under the 10 MB Claude can upload through Chrome: arm64 only, no R8 map (kept as `mapping-full.txt` in `apps/android/app/build/outputs/mapping/release/`), adhan and Fajr adhan re-encoded to 48 kbit/s mono. The store build keeps its own audio.

### Uploaded, 8 December 2026 (developer mode)

- **iPhone:** build 6 (version 1.0.0) uploaded to App Store Connect; upload succeeded and Apple was processing it. TestFlight not looked at afterwards (Chrome was not signed in to App Store Connect). Do not attach build 6 to the App Store version. Xcode warned that Meta's two frameworks have no debug symbols; the upload went through.
- **Android:** version code 5 (`1.0.1-glasses`) published to Play internal testing at 15:23, release name "5 glasses testers - do not promote". Play's warnings: no testers specified, 9,897 devices fewer than the last internal release (Android 10 and arm64 only), no deobfuscation file, no native symbols.
- Checked later the same day: TestFlight shows build 6 in group "Team", installed on the owner's iPhone, no crashes reported.
- Play internal testing: the "Global Quran internal testers" list (the owner only) is now selected; the track is active. Sign-up link: https://play.google.com/apps/internaltest/4700145744774440772

## Still needed before Developer Mode works on glasses

Meta's setup page: from 9 December 2026 the developer account must be verified **and** a designated test account added before Developer Mode can be used in the Meta AI app.

1. Verification: done (portal shows "Business verification: Verified").
2. **Owner:** add a test account at Team > Members > Team accounts > Add account (0 of 10 on 8 December). It asks for the Meta account's email and gives a link. Meta says to use an account set up for testing, not a personal one.
3. **Owner:** in the Meta AI app, Settings > App Info, tap the version number five times, switch on Developer Mode. Then MuslimSalat > Settings > Glasses.

**8 December:** the owner has no Meta glasses. The first test account address offered was refused by the portal ("Check that it belongs to a Meta account"). Without glasses, only Meta's Mock Device Kit can be used; steps 2 and 3 wait until there is hardware, or an invited tester who has it (below).

## Still needed for invited testers (release channel, later)

1. **iPhone link:** `muslimsalat.com/.well-known/apple-app-site-association` is not hosted (the site answers with a web page). It must list `H4VP9ZS9FY.com.muslimsalat.app` for `/wearables`, served as JSON without redirects.
2. Attach version 1.0.0 to the Beta channel (portal shows it "Ready", published to nothing).
3. **Owner:** choose the testers (their Meta account emails) and add them to the Beta channel.
4. A testers' build made in `release-channel` mode. Android's registered signature only matches a build installed from Play.

## Public release: not possible yet (checked 8 December 2026)

- Meta's [FAQ](https://developers.meta.com/wearables/faq/): developers will "soon be able to submit" toolkit and web app experiences; no date.
- The portal offers only the private Beta channel; version 1.0.0's menu has View and Edit, no submit.
- Display and Voice invocation are listed as experimental, for testing only.
- Open today: `webpage/` hosted on muslimsalat.com could be added by link on a Meta Ray-Ban Display whose owner has Developer Mode on (FAQ, "How can I share my web app?"). **Live since 8 December 2026** at https://muslimsalat.com/glasses/ (owner's OK; v5 commit f1ed13b). The five live files match `webpage/`. Checked in a browser with a saved London place; the location prompt itself and real glasses are untried. A change to `webpage/` reaches the site only when it is copied into v5 and deployed.

## Not verified

Nothing has run on real glasses: the lens card, the voice launch, sound with the phone locked, the temple tap and "Hey Meta, stop".
