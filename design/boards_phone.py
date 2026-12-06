"""The "Glasses" settings on the phone, and setup and pairing."""
from common import *


def settings():
    main = phone("Settings",
                 ncard(nrow("Location", "Automatic", nval("London"), first=True),
                       nrow("Calculation method", "Times: Regent’s Park Mosque (London Central Mosque)", nval("Automatic")),
                       nrow("Asr", "Automatic: as my local mosque", nval(""))),
                 ncard(nrow("Alerts", "", nval("Adhan"), "speaker", True),
                       nrow("Ramadan", "", nval("Suhoor 30 min"), "moon"),
                       nrow("Glasses", "", nval("On"), "glasses")),
                 ncard(nrow("Display", "12-hour · theme", nval("System"), first=True),
                       nrow("General", "Language, about, privacy", nval(""))),
                 caption="One new row, after Ramadan. The rest is the phone app’s own settings.")

    off = phone("Glasses",
                col(svg("glasses", 54, NGOLD, 1.4), extra="align-items:center;padding:14px 0 4px"),
                t("Hear the prayer alert in your Meta glasses. Your phone still keeps the time and does the work.", 14, NTXT, 400, "text-align:center"),
                ncard(nrow("Alerts on glasses", "", toggle(False), first=True)),
                nnote("Pair your glasses in the Meta AI app first. Works with Ray-Ban Meta, Oakley Meta and Meta Ray-Ban Display."),
                back="Settings", caption="Before it is switched on. Off by default.")

    iphone = phone("Glasses",
                   ncard(nrow("Alerts on glasses", "", toggle(True), first=True),
                         nrow("Wearing my glasses", "Uses the glasses sound for alerts", toggle(True)),
                         nrow("Switch this automatically", "One-time Shortcuts setup", nval(""))),
                   nlabel("Sound in the glasses"),
                   seg(["Adhan", "Chime", "As iPhone"], "Adhan"),
                   ncard(nrow("Say the prayer name", "After a chime", toggle(True), first=True),
                         nrow("Play a test", "Listen in your glasses", nval(""), "play")),
                   nnote("Follows your Alerts: prayers set to Adhan or Chime sound here; the others stay quiet. iPhone silent mode and Focus apply. The clip is 18 s; the full adhan plays when you open the app."),
                   back="Settings", caption="iPhone. With “Wearing my glasses” off, alerts sound exactly as set for the iPhone.")

    android = phone("Glasses",
                    ncard(nrow("Alerts on glasses", "", toggle(True), first=True),
                          nrow("My glasses", "Connected", nval("Ray-Ban Meta"), "glasses")),
                    nlabel("Sound in the glasses"),
                    seg(["Adhan", "Full adhan", "Chime"], "Adhan"),
                    ncard(nrow("Say the prayer name", "After a chime", toggle(True), first=True),
                          nrow("Also on phone speaker", "Off: glasses only, where Android allows", toggle(True)),
                          nrow("Sound in glasses when silent", "Even on silent or Do Not Disturb", toggle(False)),
                          nrow("Play a test", "", nval(""), "play")),
                    nnote("The app knows when your glasses are connected and chooses the sound by itself."),
                    back="Settings", android=True, caption="Android. No extra switch needed.")

    lensset = phone("Lens and voice",
                    row(tag("beta", "Test version"), justify="flex-start"),
                    ncard(nrow("Meta Ray-Ban Display", "Connected through Meta AI", t("Connected", 12, "#9BD3AA", 700), "glasses", True)),
                    ncard(nrow("Lens card", "", toggle(True), first=True),
                          nrow("Card at prayer time", "Sent when your alert sounds", toggle(True)),
                          nrow("“Hey Meta, start MuslimSalat”", "Speaks the next prayer", toggle(True), "mic")),
                    nbutton("Show on glasses now"),
                    ncard(nrow("Disconnect", "Removes access in Meta AI", nval(""), first=True)),
                    nnote("iPhone: a card at prayer time appears only if MuslimSalat is still running. Meta may collect data about the connection; the toolkit’s analytics are switched off.", True),
                    back="Glasses", caption="Only in test builds, and only for Meta Ray-Ban Display. Store builds do not contain Meta’s toolkit.")

    body = row(main, off, iphone, android, lensset, gap=28, align="flex-start")
    note = card(t("These screens will be built as ready-made views in the module, in the phone apps’ colours (navy and gold; light theme follows the app). "
                  "They follow Settings in SPEC section 4: the glasses add a section and change nothing else. No Support or tips here.", 14))
    return page("“Glasses” settings on the phone", "Settings → Glasses.", col(body, note, gap=20), 1708)


def setup():
    s1 = phone("Glasses",
               col(svg("glasses", 54, NGOLD, 1.4), extra="align-items:center;padding:20px 0 6px"),
               t("1 of 3", 12, NMUTED, 700, "text-align:center"),
               t("Pair in Meta AI", 18, NTXT, 700, "text-align:center"),
               t("Your glasses must already be paired with this phone and connected for audio.", 14, NMUTED, 400, "text-align:center"),
               nbutton("They’re paired"), nbutton("Open Meta AI", False), back="Settings", caption="After switching on “Alerts on glasses”. Not part of the app’s 3-step first run.")
    s2 = phone("Which are your glasses?",
               ncard(nrow("Ray-Ban Meta 0A1B", "Connected", radio(True), "glasses", True),
                     nrow("Car audio", "Not connected", radio(False), "speaker"),
                     nrow("Headphones", "Not connected", radio(False), "speaker")),
               nnote("Only the device you pick gets the glasses sound."),
               nbutton("Use these"), back="Glasses", android=True, caption="Android, 2 of 3. iPhone skips this: it plays to whatever you are listening on.")
    s3 = phone("Can you hear it?",
               col(svg("speaker", 54, NGOLD, 1.4), extra="align-items:center;padding:20px 0 6px"),
               t("3 of 3", 12, NMUTED, 700, "text-align:center"),
               t("Put your glasses on. We play a chime and one short line.", 14, NTXT, 400, "text-align:center"),
               nbutton("Yes, in my glasses"), nbutton("Play again", False), nbutton("No, I didn’t", False), back="Glasses", caption="Done. Nothing to pair with us, no account.")
    s4 = phone("No sound?",
               ncard(nrow("Glasses open and charged", "Folded glasses disconnect", "", first=True),
                     nrow("Bluetooth on, glasses connected", "Check in the phone’s Bluetooth settings", ""),
                     nrow("Media volume up", "Swipe the temple to raise it", ""),
                     nrow("Phone not on silent or Focus", "Quiet phone, quiet glasses", "")),
               nbutton("Try again"), back="Glasses", caption="If the test is not heard.")

    c1 = phone("Lens and voice",
               col(svg("glasses", 54, NGOLD, 1.4), extra="align-items:center;padding:20px 0 6px"),
               t("Show prayer times on your lens", 18, NTXT, 700, "text-align:center"),
               t("You approve once in the Meta AI app. MuslimSalat asks for no camera and no microphone.", 14, NMUTED, 400, "text-align:center"),
               nbutton("Connect with Meta AI"), nnote("Test version: you need an invitation, and a recent Meta AI app and glasses software."),
               back="Glasses", caption="Testers, Meta Ray-Ban Display.")
    c2 = phone("Meta AI",
               col(t("Meta’s own screen", 13, NMUTED, 700, "text-align:center"),
                   t("The Meta AI app opens. You confirm that MuslimSalat may connect to your glasses, and it sends you back.", 14, NTXT, 400, "text-align:center"),
                   gap=10, extra=f"border:2px dashed {NLINE};border-radius:16px;padding:40px 16px;margin-top:40px"),
               caption="Not designed by us, so not drawn here.")
    c3 = phone("Connected",
               col(svg("check", 54, "#9BD3AA", 2), extra="align-items:center;padding:20px 0 6px"),
               t("Your lens card is ready", 18, NTXT, 700, "text-align:center"),
               nbutton("Show on glasses now"), nbutton("Done", False),
               nnote("To open it by voice say “Hey Meta, start MuslimSalat”."),
               back="Glasses", caption="The first card is a good moment to check readability.")
    c4 = phone("Glasses need an update",
               t("Your glasses’ software is too old for lens cards.", 14, NTXT),
               nbutton("Update in Meta AI"),
               nlabel("Other messages"),
               ncard(nrow("Meta AI app needed", "Install or update it", "", first=True),
                     nrow("Glasses are folded", "Open them to see the card", ""),
                     nrow("Connection removed", "Connect with Meta AI again", ""),
                     nrow("Battery or temperature", "Meta paused the lens; try later", "")),
               nnote("Prayer alerts on the phone are never affected by any of these."),
               back="Lens and voice", caption="Problems, in plain words.")

    owner = card(h("Your side, once, before testers can connect", 20), col(
        t("1. Register at the Meta Wearables Developer Center and accept its policy."),
        t("2. Pass business or identity verification and name a test account (required from 9 December 2026)."),
        t("3. Create the integration for <b>com.muslimsalat.app</b> (iPhone and Android), add the spoken name “MuslimSalat”, switch on the experimental voice feature."),
        t("4. Invite testers to the Beta channel. Turn on Developer Mode in your own Meta AI app: Settings → App Info → tap the version five times."),
        t("I prepare every text and value. I never sign in, enter passwords or submit for you.", 14, MUTED), gap=4), gap=10)

    audio = row(s1, s2, s3, s4, gap=28, align="flex-start")
    lensr = row(c1, c2, c3, c4, gap=28, align="flex-start")
    return page("Setup and pairing", "Two minutes for sound. Lens cards add one approval in Meta AI.",
                col(h("Glasses sound (everyone)", 22), audio, h("Lens card and voice (testers)", 22), lensr, owner, gap=18), 1380)
