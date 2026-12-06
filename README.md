# MuslimSalat for Meta glasses

Ray-Ban Meta, Oakley Meta and Meta Ray-Ban Display. Follows `../SPEC.md` (section 10).

There is no store app for glasses: this is a **module** that the iPhone and Android apps include. This folder holds the module, its tests and its design. The phone apps' sessions add it later, only with the user's OK. Nothing here has been pushed anywhere.

## Status

Design approved on 6 December 2026 (below). Building: shared rules and lens-card model in Swift (`ios/`), the same in Kotlin (`android/`), and the optional glance web page (`webpage/`). Not built yet: the adapters to Meta's Wearables Device Access Toolkit, which need the SDK fetched and, to run on real glasses, a verified Meta developer account (the user's).

### Fajr adhan (added 6 December 2026)

The user supplied a Fajr adhan (`apps/shared/audio/adhan-fajr.mp3`; see `apps/SPEC.md` section 3). Wherever the glasses play an adhan, Fajr uses that recording and every other prayer keeps the standard one. In the code this is `AdhanRecording.name(for:sound:)` (Swift) and `AdhanRecording.name(alert, sound)` (Kotlin): `adhan-fajr` / `adhan-fajr-short` for Fajr, `adhan` / `adhan-short` otherwise, nothing for chimes. The 18 second opening for the glasses is to be cut from the same Fajr file when the sound assets are built; the iOS notification clip in the shared folder is not used for glasses. Only the files are shared; nothing about their source goes in app screens. The files are in `sounds/`: `adhan-fajr.mp3` (the full 4 min 2 s recording, identical to the shared copy) and `adhan-fajr-short.mp3` (its first 17.8 s, mono, 1 s fade-out). Provenance (kept in repositories only): `apps/shared/audio/README.md`. The standard adhan files for the other prayers are not added here yet. The Swift test for this passes (32 tests in all); the Kotlin one is written but not yet run (see Status).

## Layout

- `design/` canvas sources (`python3 -B design/render.py docs/design` rebuilds the boards and the PNGs); `docs/design/` the approved boards.
- `ios/MuslimSalatGlasses/` Swift package: `GlassesCore` (no dependencies) and its tests (`swift test`).
- `android/` Kotlin library and tests.
- `webpage/` the glance page for Meta Ray-Ban Display and its tests (`node --test`).

## Approved design

### 6 December 2026

Approved by the user with the words "yes approve", answering "Do you approve the glasses design with all its recommendations?" Design: https://claude.ai/artifact/XMc7nszPPrYB4Q56Ab9qjA. Research and sources are on its "Research and sources" board (read 6 December 2026). Nothing was changed by the user, so every recommendation below stands.

#### Feature list as approved

**A. Glasses sound (for everyone, in the phone apps' store releases)**
- The prayer alert the phone already makes is heard in the glasses: adhan opening (18 s) or chime, following each prayer's alert mode. Vibrate, silent notification and Off make no sound; sunrise never does.
- Spoken prayer name after the chime. Suhoor reminder and Imsak are chimes with a spoken line, never an adhan. Iftar is the one Maghrib alert, relabelled. Where Imsak equals Fajr there is one alert at Fajr ("Suhoor has ended").
- Android: choose which Bluetooth device is the glasses; glasses and phone, or glasses only; full adhan as an option; opt-in sound while the phone is silent. iPhone: a "Wearing my glasses" switch (optionally flipped by a Shortcuts automation) for a separate glasses sound.
- Settings -> Glasses on the phone with a test button; works offline from the phone's saved times; notification wording that suits Meta's mirrored notifications if they ship.

**B. Lens card and "Hey Meta" (Meta Ray-Ban Display; testers only until Meta opens publishing; left out of store builds)**
- Connect once through the Meta AI app. Next-prayer card with countdown and "Times: ..."; Today card with five prayers, sunrise and the Qibla bearing; prayer-time card with Stop and Dismiss, Jumu'ah; Ramadan cards (day count, Suhoor, Imsak, Iftar); a "Show on glasses" button; "Hey Meta, start MuslimSalat" speaks and shows the next prayer; plain messages for folded glasses, old software and lost connection; the toolkit's analytics switched off.

**C. Glance web page (optional)**: next prayer, countdown, today and Ramadan rows for Meta Ray-Ban Display, added by a QR code; no alerts when closed; putting it on a website is a separate step that needs the user's OK.

**Not included:** a separate glasses store app, free-form voice questions, a Qibla pointer, any use of camera or microphones, Support or tips on the glasses.

#### Decisions (all as recommended)

| # | Question | Answer |
|---|---|---|
| 1 | A module the iPhone and Android apps include, added by those sessions only with the user's OK | Yes |
| 2 | Layer A (glasses sound) goes into the phone apps' normal releases | Yes |
| 3 | Layer B built now behind a switch, testers only, left out of store builds until Meta opens publishing | Yes |
| 4 | Build the glance web page; hosting it is later | Yes, build; publish later |
| 5 | Default glasses sound | Adhan opening (18 s) |
| 6 | Full adhan in the glasses on Android | Offer, off by default |
| 7 | Spoken prayer name after the chime | On |
| 8 | iPhone: separate glasses sound through "Wearing my glasses" and optional Shortcuts | Include the switch |
| 9 | Android: sound on both glasses and phone, "glasses only" as a choice | Both |
| 10 | Android: sound in the glasses while the phone is silent | Offer, off by default |
| 11 | Lens card at prayer time without a fresh tap (the user's switch counts as the request), subject to testing and Meta's rules | Yes, testers only |
| 12 | Imsak equal to Fajr: one alert | Yes |
| 13 | Qibla: bearing in degrees on the Today card only | Yes |

#### Still the user's

Which glasses and phones they own (not yet answered); a Meta developer account with business or identity verification and a test account (required from 9 December 2026); creating the integration for `com.muslimsalat.app`; a privacy policy page (muslimsalat.com has none yet); any store or Meta submission.

#### Boards

![Overview](docs/design/Main.png)
![Feature list and decisions](docs/design/Features.png)
![How an alert reaches the glasses](docs/design/Alerts.png)
![What you hear](docs/design/Hear.png)
![What you see on Meta Ray-Ban Display](docs/design/Display.png)
![Optional glance page](docs/design/WebPage.png)
![Glasses settings on the phone](docs/design/Settings.png)
![Setup and pairing](docs/design/Setup.png)
![Test plan](docs/design/Tests.png)
![Research and sources](docs/design/Research.png)
