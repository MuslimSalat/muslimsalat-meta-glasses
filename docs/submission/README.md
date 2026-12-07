# Submission pack: MuslimSalat for Meta glasses

Prepared 7 December 2026. **Nothing here has been submitted.** Submitting needs the account owner to sign in to Meta, so it is the user's step.

## Where it goes

Not the Meta Quest (Horizon) Store. Glasses apps go through the **Wearables Developer Center** (`wearables.developer.meta.com`), using the same Meta developer account as Quest.

- There is no public store for glasses apps yet. Today the only route is a **Beta release channel** (up to 100 testers, 18 or older) after Meta's integration review. Public publishing is "coming soon"; check the portal for its state on the day.
- The glasses part is a module inside the MuslimSalat iPhone and Android apps. The phone apps themselves go to the App Store and Google Play as usual, with the glasses sound included and the Meta toolkit (lens card, voice launch) left out of store builds.

## Steps for the account owner

1. Sign in to the Wearables Developer Center with the Meta developer account. From 9 December 2026 the account must pass **business or identity verification** and have a designated **test account**. (Meta's rule; confirm the current wording in the portal.)
2. Create an integration for iOS `com.muslimsalat.app` and Android `com.muslimsalat.app` (check the Android id in the Android app).
3. Enter the app details below, add the privacy policy URL, and request the capabilities in the next section.
4. Copy the **app ID** and **client token** from the integration into the Beta build only (iOS `Info.plist` under `MWDAT`; Android manifest meta-data). They are not stored in this repository.
5. Create a **Beta release channel**, add up to 100 testers, and submit for Meta's integration review.
6. Tell Claude when done; the Beta build is then made with the real values.

## What to request

| Capability | Why | State |
|---|---|---|
| Display (Meta Ray-Ban Display) | next-prayer and today cards, alert cards | supported |
| Voice Invocations: "Hey Meta, start MuslimSalat" | open the next-prayer card | experimental, Beta only |
| Bluetooth audio | not a toolkit capability: the adhan plays as ordinary phone audio | none to request |
| Camera, microphone, speech, motion, inputs | not used | do not request |

## Draft listing text

- **Name:** MuslimSalat (this is also the spoken app name for "Hey Meta, start MuslimSalat")
- **Short description:** Prayer times and the adhan in your Meta glasses.
- **Long description:** MuslimSalat shows the next prayer and today's times on Meta Ray-Ban Display, and plays your prayer alerts, adhan or chime, through any Meta glasses. Times follow your local mosque. In Ramadan it marks Imsak, Suhoor and Iftar. Say "Hey Meta, start MuslimSalat" to see the next prayer.
- **Category:** Lifestyle (confirm the portal's list).
- **Age:** all ages; no accounts, no ads, no purchases.

## Draft privacy policy (a page the owner must host; the URL goes in the portal)

- **What the glasses features use:** your location, to find your local mosque's prayer times. It is sent to the MuslimSalat times service (muslimsalat.com) as latitude and longitude rounded to four decimal places, or as the city name you chose. Nothing else is sent.
- **What is stored:** the last month of prayer times and your chosen place, on your phone or in the glasses web app's local storage. No account, no identifiers, no advertising or analytics.
- **Sharing:** none beyond the times service.
- **Deleting:** remove the app or clear its storage.
- **Contact:** the owner's support address (to be filled in by the owner).

## Notes for Meta's reviewer

- Test account and glasses: the owner's.
- Beta features: lens cards need a Meta Ray-Ban Display with Developer Mode on; the voice launch needs the Voice Invocations approval. Sound alerts work on any Ray-Ban Meta or Oakley Meta over Bluetooth.
- Things that are not verified on real glasses yet: sound with the phone locked, the temple tap and "Hey Meta, stop", waking the lens for an alert. The design says so openly; do not describe them as working.
- Screenshots: the boards in `docs/design/` are mock-ups, not real photos. Real screenshots come from the Mock Device Kit preview or the glasses.

## Not done

- No portal account access, no integration, no app ID or token, no privacy page hosted, no screenshots from real hardware.
