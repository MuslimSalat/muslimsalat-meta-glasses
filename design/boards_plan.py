"""Overview, how alerts travel, features and decisions, test plan, research."""
from common import *


def overview():
    def layer(num, name, state, who, what, lines):
        items = "".join(t(f"· {x}", 14) for x in lines)
        return card(row(t(num, 13, GOLDTXT, 700), state, gap=10, align="center", justify="space-between"),
                    h(name, 21), t(who, 13, MUTED, 600), t(what, 14), col(items, gap=2), extra="flex:1;min-width:0")

    layers = row(
        layer("LAYER A", "Glasses sound", tag("yes", "Can ship to everyone"), "Every Meta pair, with or without a display",
              "The prayer alert you already set on your phone is heard in the glasses’ speakers. No Meta software needed: to the phone, the glasses are Bluetooth audio.",
              ["Adhan opening or chime", "Spoken prayer name", "Stop, test button, Ramadan rules"]),
        layer("LAYER B", "Lens card and “Hey Meta”", tag("beta"), "Meta Ray-Ban Display (voice launch: testers’ glasses)",
              "Meta’s Wearables Device Access Toolkit inside our phone apps. Today it can only go to a private test group of up to 100 people.",
              ["Next prayer and countdown card", "Prayer-time and Ramadan cards", "“Hey Meta, start MuslimSalat”"]),
        layer("LAYER C", "Glance web page", tag("test", "Optional"), "Meta Ray-Ban Display only",
              "A small web page the wearer adds to the glasses by scanning a code. Opened when wanted; it cannot call you when closed.",
              ["Next prayer, countdown, today", "Needs hosting on a website", "Meta marks it “unverified”"]),
        gap=16)

    possible = card(h("What is possible, and what is not (checked 6 December 2026)", 22), table(
        ["You want", "Answer", "In plain words"],
        [["Adhan or chime in the glasses at prayer time, phone in pocket", tag("test"),
          "Should work through normal Bluetooth audio. Meta documents the audio route, not the locked-phone case."],
         ["Stop it from the glasses", tag("test"),
          "Stop on the phone always works. A temple tap or “Hey Meta, stop” is likely to pause the full adhan, but nothing documents it for our app."],
         ["A card on the lens when you ask for it", tag("beta"), "Documented. Meta Ray-Ban Display only."],
         ["A card that appears by itself at prayer time", tag("test"),
          "Not documented with the phone locked. Android may manage it; iPhone only while the app is running."],
         ["Phone notifications mirrored on the lens", tag("soon", "Announced"),
          "Meta announced it on 23 September as coming soon. When it arrives, our prayer notification should show with no extra work."],
         ["“Hey Meta, start MuslimSalat” and hear the next prayer", tag("beta", "Experimental"),
          "Meta can only start an app by name. We then speak the answer ourselves. Experimental features cannot be published."],
         ["“Hey Meta, when is Maghrib?”", tag("no"),
          "Third-party apps get no free questions. Meta AI Connectors (developer preview) might allow it later, through our server."],
         ["Qibla pointer on the glasses", tag("no"),
          "No documented compass heading. We show the bearing in degrees; the phone keeps the compass."],
         ["Publish the lens features to all users", tag("soon"),
          "Meta says submission is coming “soon”. Its iOS guide says App Store publishing is not supported yet."],
         ["A separate MuslimSalat app in a glasses store", tag("no"),
          "There is no such thing for phone-connected features: they live inside the iPhone and Android apps."]],
        "minmax(0,5fr) 150px minmax(0,7fr)"), gap=14)

    shape = card(h("So this is a module, not a new app", 22),
                 t("This folder (<b>apps/meta-glasses</b>) will hold a Swift package for iPhone and a Kotlin library for Android, each with its own tests and a tiny demo host. "
                   "The iPhone and Android app sessions add them later, only with your OK. The module reads the phone app’s saved times and alert settings, so local mosque matching, offline use, "
                   "method and Asr stay exactly as on the phone. It never uses the glasses’ camera or microphones."))

    body = col(layers, possible, shape, gap=20)
    return page("MuslimSalat for Meta glasses", "Design for your approval · 6 December 2026 · no app code written yet", body, 1280)


def alerts():
    def step(icon, title, text):
        return col(row(svg(icon, 18, GOLD), t(title, 14, INK, 700), gap=8, align="center"), t(text, 13, MUTED), gap=4,
                   extra=f"flex:1;min-width:0;background:#FAF8F2;border:1px solid {LINE};border-radius:12px;padding:14px")

    arrow = lambda: f'<div style="display:flex;align-items:center">{svg("chev", 18, MUTED)}</div>'

    def flow(name, state, a, b, c, foot):
        return card(row(h(name, 20), state, gap=12, align="center"), row(a, arrow(), b, arrow(), c, gap=8), t(foot, 13, MUTED), gap=12)

    android = flow("Android: sound", tag("test"),
                   step("clock", "Exact alarm", "Set earlier from the saved month of times. No network needed."),
                   step("phone", "Phone app’s adhan service", "Sees that your chosen glasses are connected and picks the glasses sound."),
                   step("speaker", "Glasses speakers", "Alarm audio over Bluetooth, with a Stop action on the notification."),
                   "Android 17 allows this background audio with the exact-alarm permission and alarm-type audio. Android may then use the phone speaker too; “glasses only” has to be tried on a real phone.")
    iphone = flow("iPhone: sound", tag("test"),
                  step("clock", "Notification scheduled ahead", "With an 18 second adhan clip or a chime, as the iPhone app already does."),
                  step("phone", "iPhone rings it", "iOS plays it on the current audio output. No code of ours runs at that moment."),
                  step("speaker", "Glasses speakers", "The full adhan plays only after you tap the notification and open the app."),
                  "iPhone cannot choose a sound at the moment of the alert. To give the glasses their own sound we use a “Wearing my glasses” switch (can be flipped automatically by a one-time Shortcuts automation).")
    cardflow = flow("Lens card at prayer time (Meta Ray-Ban Display)", tag("beta"),
                    step("clock", "Prayer time", "Android: the same alarm. iPhone: only if the app happens to be running."),
                    step("phone", "Toolkit display session", "Opens a session to the glasses and sends one card."),
                    step("glasses", "Card on the lens", "Dims after 20 s, sleeps at 25 s. Stop and Dismiss buttons."),
                    "Meta’s guide says a user must explicitly start a display session. We treat your “Card at prayer time” switch as that request, and confirm with Meta before any public release.")
    mirrored = flow("Later: Meta’s mirrored phone notifications", tag("soon", "Announced"),
                    step("bell", "Our normal notification", "“Asr · 1:37 pm” and “Times: Regent’s Park Mosque”."),
                    step("phone", "Meta AI app", "Mirrors it, if you leave MuslimSalat switched on there."),
                    step("glasses", "Shown on the lens", "Meta’s own notification view. Works with iPhone only if Meta supports it."),
                    "Nothing to build beyond keeping our notification title and text short. We will not promise it until Meta ships it.")

    rules = card(h("Rules the glasses follow (same as the phone)", 20), table(
        ["Situation", "What you get in the glasses"],
        [["Prayer set to Adhan", "Your glasses sound (adhan opening by default)"],
         ["Prayer set to Chime", "Chime, then the spoken prayer name"],
         ["Vibrate only · Silent notification · Off", "Nothing. Sunrise never makes a sound"],
         ["Suhoor reminder, Imsak, reminder before a prayer", "Chime and a spoken line. Never the adhan"],
         ["Iftar", "The one Maghrib alert, relabelled “Iftar — Maghrib”. Never twice"],
         ["Imsak equals Fajr (London, Karachi, New York…)", "One alert at Fajr: “Suhoor has ended”"],
         ["Phone on silent, Do Not Disturb or Focus", "Quiet. Android only: an opt-in “still sound in my glasses”, off by default"],
         ["Glasses folded, off or out of reach", "The phone alerts as it normally would"],
         ["No internet", "No change: times come from the month saved on the phone"],
         ["More than 5 minutes late (phone was off)", "No sound or card; the phone lists what passed"]],
        "minmax(0,5fr) minmax(0,7fr)"), gap=12)

    return page("How a prayer alert reaches your glasses", "The alert always starts on the phone. The glasses are its speakers and, on Display, its window.",
                col(android, iphone, cardflow, mirrored, rules, gap=16), 1280)


def features():
    def block(title, state, lines):
        return card(row(h(title, 19), state, gap=10, align="center"), col(*[t(f"· {x}", 14) for x in lines], gap=3), gap=10, extra="flex:1;min-width:0")

    feats = row(
        block("A · For everyone", tag("yes", "Store releases"), [
            "Adhan or chime in the glasses at prayer time, following each prayer’s alert mode",
            "Glasses sound: adhan opening (18 s) or chime; full adhan on Android",
            "Spoken prayer name after the chime, in the phone’s language where a voice exists",
            "Ramadan: Suhoor reminder and Imsak as chimes; Iftar once, with Maghrib",
            "Android: choose which Bluetooth device is your glasses; glasses and phone, or glasses only",
            "Settings → Glasses on the phone, with a test button",
            "Works offline from the phone’s saved times",
            "Notification wording that reads well if Meta mirrors it"]),
        block("B · Lens and voice", tag("beta"), [
            "Connect once through the Meta AI app",
            "Next-prayer card with countdown and “Times: …”",
            "Today card: five prayers, sunrise, Qibla bearing",
            "Prayer-time card with Stop and Dismiss; Jumu’ah",
            "Ramadan cards: day count, Suhoor, Imsak, Iftar",
            "“Show on glasses” button on the phone",
            "“Hey Meta, start MuslimSalat”: speaks and shows the next prayer",
            "Clear messages for folded glasses, old firmware, not connected",
            "Meta’s toolkit analytics switched off"]),
        block("C · Glance web page", tag("test", "Optional"), [
            "Next prayer, countdown and today on the lens",
            "Place from the paired phone; local mosque matching",
            "Keeps the month saved for offline opening",
            "Ramadan rows",
            "Update and server notices",
            "No alerts when closed"]),
        gap=16)

    nots = card(h("Not included", 19), t("A separate glasses store app · free-form voice questions · a Qibla pointer · any use of camera or microphones · "
                                           "Support or tips on the glasses (they stay in the phone app) · accounts, ads or analytics. App updates and server notices come through the phone app."))

    d = [("1", "Build it as a module that the iPhone and Android apps include, in this folder, added by those sessions only with your OK.", "Yes"),
         ("2", "Layer A (glasses sound) goes into the phone apps’ normal store releases.", "Yes"),
         ("3", "Layer B is built now behind a switch, for testers only, and left out of store builds until Meta opens publishing.", "Yes"),
         ("4", "Build Layer C, the optional glance web page. Putting it online (for example muslimsalat.com/glasses) is a separate step for you and the website.", "Yes, build; publish later"),
         ("5", "Default glasses sound: the 18 second adhan opening. The open-ear speakers can be heard by people near you.", "Adhan opening"),
         ("6", "Offer the full adhan (3½ minutes) in the glasses on Android.", "Offer, off by default"),
         ("7", "Speak the prayer name after the chime.", "On"),
         ("8", "iPhone: a separate glasses sound through a “Wearing my glasses” switch and optional Shortcuts automation. Otherwise the glasses always hear the iPhone’s own sound.", "Include the switch"),
         ("9", "Android: when glasses are connected, sound on both, with “glasses only” as a choice.", "Both"),
         ("10", "Android: an opt-in to sound in the glasses while the phone is silent or on Do Not Disturb.", "Offer, off by default"),
         ("11", "Lens card at prayer time without a fresh tap (your switch counts as the request), subject to testing and Meta’s rules.", "Yes, testers only"),
         ("12", "Where Imsak equals Fajr, one alert only (already approved for iPhone, Mac and Wear OS).", "Yes"),
         ("13", "Qibla: only the bearing in degrees on the Today card.", "Yes")]
    decisions = card(h("Decisions for you", 22), table(["#", "Question", "I recommend"], [[n, q, f"<b>{r}</b>"] for n, q, r in d],
                                                     "28px minmax(0,1fr) 200px"), gap=12)

    yours = card(h("Things only you can answer or do", 20), col(
        t("· Do you own Meta glasses, and which: Ray-Ban Meta, Oakley Meta or Meta Ray-Ban Display? And an iPhone, an Android phone, or both?"),
        t("· For Layer B on real glasses: a Meta developer account in the Wearables Developer Center. <b>From 9 December 2026</b> it must pass business or identity verification and have a test account. Registering, verifying and signing in are yours."),
        t("· Meta requires a privacy policy; muslimsalat.com has no privacy page yet (found by the Quest session)."),
        gap=4), gap=10)

    return page("Feature list and decisions", "Reply with “approve” to accept every recommendation, or name the numbers you want changed.",
                col(feats, nots, decisions, yours, gap=16), 1280)


def tests():
    mac = card(h("Can be tested now, without any glasses", 21), table(
        ["What", "How"],
        [["Alert rules: which sound for which prayer, Ramadan, Iftar once, Imsak = Fajr, Isha after midnight, late alerts", "Unit tests on both platforms (swift test, Gradle)"],
         ["Times read in the place’s time zone, Hijri adjustment, countdown text, spoken lines", "Unit tests with saved API answers (London, Jakarta, Ramadan)"],
         ["Every lens card: content and order", "Unit tests on the card model, then Meta’s Mock Device Kit: its simulated Meta Ray-Ban Display, previewed inside the app or in Chrome"],
         ["Stop and Dismiss buttons, pause, fold, disconnect, update needed", "Mock Device Kit (simulated clicks and device states) on the iOS Simulator and Android emulator"],
         ["Connecting through Meta AI, and “Hey Meta, start MuslimSalat”", "Mock Device Kit’s simulated registration and voice launch"],
         ["Settings and setup screens", "Screenshot tests in the demo hosts"],
         ["Glance web page", "Chrome at 600×600, and Meta’s “Meta Ray-Ban Display Simulator” Chrome extension"]],
        "minmax(0,1fr) minmax(0,1fr)"), gap=12)

    proxy = card(h("Partly: a real phone and any Bluetooth headphones", 21),
                 t("The glasses are Bluetooth audio to the phone, so headphones are a fair stand-in for: sound with the phone locked, silent switch and Focus / Do Not Disturb, "
                   "Android 17 background audio, “glasses only” routing, and the Shortcuts automation. It is evidence, not proof. The simulator and emulator cannot show this."))

    real = card(h("Needs real glasses", 21), table(
        ["Check", "Glasses", "Also needs"],
        [["Adhan and chime heard at prayer time, phone locked, overnight for Fajr", "Any pair", "iPhone and Android phone"],
         ["Loudness, and what people nearby hear", "Any pair", "—"],
         ["Temple tap and “Hey Meta, stop” during the full adhan", "Any pair", "—"],
         ["Does sending a card wake the lens? Does it arrive with the phone locked?", "Display", "Verified developer account, Developer Mode"],
         ["Readability indoors and outside; Neural Band and touchpad on Stop", "Display", "Same"],
         ["“Hey Meta, start MuslimSalat” with the phone locked; is the answer heard?", "Per Meta’s support", "Experimental feature enabled"],
         ["Mirrored notifications, once Meta ships them", "Display", "—"],
         ["Web page added by QR code without Developer Mode; location accuracy", "Display", "Page hosted over HTTPS"]],
        "minmax(0,6fr) minmax(0,2fr) minmax(0,3fr)"), gap=12)

    acct = card(h("Test builds for other people", 21),
                t("Meta’s private “Beta” channel: up to 100 invited testers aged 18 or over, with Meta accounts. Public release needs Meta’s review, which is not open for new submissions yet. "
                  "I will not submit or publish anything without your confirmation."))

    return page("Test plan", "What I can prove on this Mac, and what only hardware can show.", col(mac, proxy, real, acct, gap=16), 1280)


def research():
    base = "https://wearables.developer.meta.com/llms.txt?product=all&amp;version=1.1&amp;document=products/dat/sections/guides/"

    def a(url, label):
        return f'<a href="{url}" target="_blank" rel="noopener">{label}</a>'

    findings = [
        ["<b>The toolkit.</b> Wearables Device Access Toolkit 1.0 arrived at Connect 2026 (rolling out from 30 September); 1.1.0 on 20 November. It goes inside an iOS 17.2+ or Android 10+ app. The 1.1.0 release needs Meta AI app v292 and glasses software v130. The GitHub pages still call it a developer preview.",
         a("https://developers.meta.com/blog/meta-connect-recap-ai-glasses/", "Connect recap") + "<br>" + a("https://github.com/meta/meta-wearables-dat-ios", "iOS SDK") + " · " + a("https://github.com/meta/meta-wearables-dat-android", "Android SDK") + "<br>" + a(base + "version-dependencies", "Versions")],
        ["<b>Glasses covered.</b> Ray-Ban Meta (Gen 1, Gen 2, Optics), Meta glasses, Oakley Meta HSTN and Vanguard, Meta Ray-Ban Display.",
         a("https://developers.meta.com/wearables/faq/", "FAQ")],
        ["<b>Publishing.</b> The FAQ says submitting to be published is coming soon. Today: one private invite-only Beta channel. The iOS guide says App Store publishing is not supported yet. One other page mentions a production channel without explaining it, so the Developer Center may show more once you sign in.",
         a("https://developers.meta.com/wearables/faq/", "FAQ") + "<br>" + a(base + "set-up-release-channels", "Release channels") + "<br>" + a(base + "build-integration-ios", "iOS guide")],
        ["<b>Terms.</b> An integration needs Meta’s review before general release, experimental features may not ship in production, and a privacy policy is required.",
         a("https://wearables.developer.meta.com/terms/", "Developer terms") + "<br>" + a("https://wearables.developer.meta.com/acceptable-use-policy/", "Acceptable use")],
        ["<b>Developer verification.</b> From 9 December 2026 an account needs business or identity verification and a test account before Developer Mode or test channels.",
         a("https://wearables.developer.meta.com/docs/develop/verification/", "Verification")],
        ["<b>Audio.</b> No toolkit call plays sound. Apps use the phone’s ordinary audio, which reaches the glasses over Bluetooth (A2DP). Playback with the app in the background is not documented.",
         a(base + "microphones-and-speakers", "Microphones and speakers")],
        ["<b>Lens.</b> 600×600. Meta’s own components: boxes, text (heading, body, meta), image, button, icon, video. Each send replaces the whole view. The lens dims after 20 s and sleeps at 25 s; the session survives. The user starts the session; calls and notifications may interrupt. Waking, background and locked-phone behaviour are not documented. No mosque icon.",
         a("https://wearables.developer.meta.com/docs/develop/dat/display-overview/", "Display overview") + "<br>" + a(base + "display-ios", "Display guide") + "<br>" + a(base + "display-icons", "Icons")],
        ["<b>Input.</b> Buttons on a card receive clicks. The richer input stream (swipes, band drag) is beta only. A two-finger tap on the temple goes back and ends the session.",
         a("https://wearables.developer.meta.com/docs/develop/dat/inputs/", "Inputs") + "<br>" + a(base + "lifecycle-events", "Session lifecycle")],
        ["<b>Voice.</b> “Hey Meta, start {app name}” starts the app, even if it was closed, and the app acknowledges once. That is all: no questions, no documented spoken reply. Experimental, so it cannot go to production.",
         a(base + "voice-invocations", "Voice invocations")],
        ["<b>Notifications.</b> Meta announced mirrored phone notifications for Ray-Ban Display as coming soon. I found nothing confirming it is live, and nothing about other apps’ notifications being read aloud on audio-only glasses.",
         a("https://www.meta.com/blog/meta-ray-ban-display-more-useful-more-people/", "Meta, 23 September 2026")],
        ["<b>Web apps (Display only).</b> A web page over HTTPS, added by a link or QR code that the wearer accepts, marked unverified. Location comes from the phone; short speech is possible; nothing runs when closed; a true compass heading is not promised. No page says clearly whether an ordinary wearer needs Developer Mode.",
         a("https://wearables.developer.meta.com/docs/develop/webapps", "Web apps") + "<br>" + a("https://wearables.developer.meta.com/docs/develop/webapps/build/sensors-and-location/", "Sensors") + "<br>" + a("https://wearables.developer.meta.com/docs/develop/webapps/build/text-to-speech/", "Speech")],
        ["<b>Meta AI Connectors.</b> Lets Meta AI call a service’s own functions when asked. Developer preview, early access by sign-up. It would be a website-side project, and says nothing about alerts.",
         a("https://developers.meta.com/wearables/faq/", "FAQ")],
        ["<b>Testing without glasses.</b> Mock Device Kit simulates glasses, registration, voice launch and, since 1.0, a Display preview (in the app, or in Chrome from the iOS Simulator or Android emulator). The FAQ still says it lacks Display; the newer release notes say otherwise. It does not simulate Bluetooth audio.",
         a(base + "display-simulation", "Display simulation") + "<br>" + a("https://wearables.developer.meta.com/docs/develop/dat/mock-device-kit/", "Mock Device Kit") + "<br>" + a("https://wearables.developer.meta.com/docs/develop/webapps/test/", "Web app testing")],
        ["<b>Android 17.</b> Background sound needs a foreground service; with the exact-alarm permission and alarm-type audio it is allowed from an alarm.",
         a("https://developer.android.com/about/versions/17/changes/bg-audio", "Android 17 audio")],
    ]
    return page("Research and sources", "Meta’s developer pages and others, read on 6 December 2026. These platforms are moving quickly.",
                card(table(["Finding", "Source"], findings, "minmax(0,1fr) 220px")), 1280)
