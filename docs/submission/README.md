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

For Play, in `apps/android`, with a version code Play has not taken yet. Then move the bundle out of `app/build`, where the store build is expected:

```bash
./gradlew -Pglasses=developer -PglassesVersionCode=<code> :app:bundleRelease
```

### Uploaded, 8 December 2026 (developer mode)

- **iPhone:** build 6 (version 1.0.0) uploaded to App Store Connect; upload succeeded and Apple was processing it. TestFlight not looked at afterwards (Chrome was not signed in to App Store Connect). Do not attach build 6 to the App Store version. Xcode warned that Meta's two frameworks have no debug symbols; the upload went through.
- **Android:** version code 5 (`1.0.1-glasses`) built and signed, **not yet on Play**: at 21 MB it is over what Claude can upload through Chrome. File: `dist/MuslimSalat-glasses-testers-5.aab` (not in git). It goes in Play Console, Internal testing, Create new release. Never promote it.
- Play internal testing has **no tester list selected** for this app, so nobody can install from it until the owner picks one.

## Still needed before an invited tester can use it

1. **Owner:** verify the developer account (portal banner: required from 9 December for developer mode and for release channels).
2. **iPhone link** (release-channel mode only): `muslimsalat.com/.well-known/apple-app-site-association` is not hosted (the site answers with a web page). It must list `H4VP9ZS9FY.com.muslimsalat.app` for `/wearables`, served as JSON without redirects.
3. **Distribution:** iPhone build 6 is uploaded. Android: drag the bundle into Play internal testing and select a tester list. Android's registered signature only matches a build installed from Play.
4. **Owner:** choose the testers (their Meta account emails) and add them to the Beta channel.
5. Attach version 1.0.0 to the Beta channel (Meta was still building it on 8 December).

## Not verified

Nothing has run on real glasses: the lens card, the voice launch, sound with the phone locked, the temple tap and "Hey Meta, stop".
