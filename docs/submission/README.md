# Submission: MuslimSalat for Meta glasses

State on 8 December 2026, set up in the account owner's Wearables Developer Center (team 1042344362230737).

## Where it goes

Not the Meta Quest (Horizon) Store. Glasses apps go through the **Wearables Developer Center** (`wearables.developer.meta.com`). There is no public store for glasses apps yet; the route is a private **Beta release channel** with invited testers.

The glasses part is a module inside the MuslimSalat iPhone and Android apps. Store builds carry the glasses sound only; the Meta toolkit (lens card, voice launch) goes in the testers' build.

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

## Still needed before a tester can use it

1. **Owner:** verify the developer account (portal banner: required from 9 December for developer mode and for release channels).
2. **iPhone link:** `muslimsalat.com/.well-known/apple-app-site-association` is not hosted (the site answers with a web page). It must list `H4VP9ZS9FY.com.muslimsalat.app` for `/wearables`, served as JSON without redirects. The iOS app also needs the Associated Domains entry `applinks:muslimsalat.com`.
3. **Phone apps:** add this module to a testers' build of the iOS and Android apps, with:
   - iOS `Info.plist` `MWDAT`: `AppLinkURLScheme` = the universal link, `MetaAppID`, `ClientToken`, `TeamID`; `bluetooth-central` background mode and the Bluetooth usage text. The toolkit uses ExternalAccessory, so App Store review would reject it: testers' build only.
   - Android manifest meta-data `APPLICATION_ID` and `CLIENT_TOKEN`. Put the app ID in a **string resource** and reference it: a bare number is read as an integer and registration fails with "not authorized".
4. **Owner:** choose the testers (their Meta account emails) and add them to the Beta channel.

## Not verified

Nothing has run on real glasses: the lens card, the voice launch, sound with the phone locked, the temple tap and "Hey Meta, stop".
