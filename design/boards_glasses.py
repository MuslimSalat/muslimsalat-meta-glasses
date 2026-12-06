"""What the wearer hears and sees, and the optional web page."""
import json

from common import *

MOSQUE = "Times: Regent’s Park Mosque (London Central Mosque)"

# (title, when, sound: 'adhan' | 'chime' | 'voice', shown line, text for the browser voice)
SOUNDS = [
    ("Prayer set to Adhan", "Dhuhr, 11:57 am. The default.", "adhan", "The adhan opening, 18 seconds. Nothing is spoken over it.", ""),
    ("Prayer set to Chime", "Asr, 1:37 pm.", "chime", "“It’s time for Asr.”", "It's time for Asr."),
    ("Friday midday", "Dhuhr on a Friday.", "chime", "“It’s time for Jumu’ah.”", "It's time for Jumu'ah."),
    ("Reminder before a prayer", "15 minutes before Maghrib.", "chime", "“Maghrib in 15 minutes.”", "Maghrib in 15 minutes."),
    ("Ramadan: Suhoor reminder", "Jakarta, 30 minutes before Imsak. Never an adhan.", "chime",
     "“Suhoor reminder. Imsak is in 30 minutes, at 4:31.”", "Suhoor reminder. Imsak is in 30 minutes, at 4 31."),
    ("Ramadan: Imsak", "Jakarta, where Imsak is before Fajr. Never an adhan.", "chime",
     "“Imsak. Stop eating soon. Fajr ends suhoor at 4:41.”", "Imsak. Stop eating soon. Fajr ends suhoor at 4 41."),
    ("Ramadan: Fajr where Imsak is the same minute", "London. One alert only. With Adhan: the adhan. With Chime:", "chime",
     "“It’s time for Fajr. Suhoor has ended.”", "It's time for Fajr. Suhoor has ended."),
    ("Ramadan: Iftar", "The Maghrib alert, once. With Adhan: the adhan. With Chime:", "chime",
     "“Iftar. It’s time for Maghrib.”", "Iftar. It's time for Maghrib."),
    ("“Hey Meta, start MuslimSalat”", "Testers only. Our app answers in its own words.", "voice",
     "“Next prayer is Asr at 1:37, in 42 minutes. Times from Regent’s Park Mosque.”",
     "Next prayer is Asr at 1 37, in 42 minutes. Times from Regent's Park Mosque."),
    ("The same, in Ramadan", "Testers only.", "voice", "“Iftar is at 5:25, in 1 hour 5 minutes.”", "Iftar is at 5 25, in 1 hour 5 minutes."),
    ("Test button in settings", "To check that the glasses are the ones you hear.", "chime",
     "“MuslimSalat. Your prayer alerts will sound here.”", "Muslim Salat. Your prayer alerts will sound here."),
]


def hear():
    rows_ = []
    for i, (title, when, kind, line, _) in enumerate(SOUNDS):
        what = {"adhan": "Adhan", "chime": "Chime + voice", "voice": "Voice"}[kind]
        button = (f'<button onClick="{{{{ p{i} }}}}" aria-label="Play: {title.strip("“”")}" style="width:48px;height:48px;border-radius:24px;border:0;'
                  f'background:{GOLD};color:#fff;display:flex;align-items:center;justify-content:center;flex:none;cursor:pointer">{svg("play", 20, "#fff")}</button>')
        rows_.append(row(button, col(t(title, 15, INK, 700), t(when, 13, MUTED), gap=2, extra="width:320px;flex:none"),
                         col(t(what.upper(), 11, GOLDTXT, 700, "letter-spacing:.07em"), t(line, 15), gap=2, extra="flex:1;min-width:0"),
                         gap=16, align="center", extra=f"padding:12px 0;border-bottom:1px solid {LINE}"))
    stop = (f'<button onClick="{{{{ stop }}}}" style="align-self:flex-start;font:600 14px {SANS};border:1px solid {LINE};background:{CARD};'
            f'border-radius:999px;padding:12px 22px;min-height:44px;cursor:pointer">Stop</button>')
    listen = card(row(h("Press play", 21), stop, gap=16, align="center", justify="space-between"), col(*rows_, gap=0),
                  t("The adhan and chime are the recordings the phone apps use. The voice here is your browser’s stand-in; on the phone it is the phone’s own voice, in your language where one exists. "
                    "On iPhone the spoken line has to be made into the alert sound ahead of time; if that does not work on a real iPhone, the iPhone gets the chime alone.", 13, MUTED), gap=8)

    def stopbox(icon, title, text, state):
        return card(row(svg(icon, 18, GOLD), t(title, 14, INK, 700), gap=8, align="center"), t(text, 13, MUTED), row(state), gap=8, extra="flex:1;min-width:0")

    stops = row(stopbox("phone", "Stop on the phone", "The notification’s Stop action, any tap on it, or opening the app. On Android, a volume key too.", tag("yes")),
                stopbox("glasses", "Tap the temple", "While the full adhan plays, a tap should send “pause”; the app treats pause as Stop.", tag("test")),
                stopbox("mic", "“Hey Meta, stop”", "Meta’s own command for what is playing. Not documented for our app.", tag("test")),
                stopbox("glasses", "Lens card", "Select the Stop button with the Neural Band or the touchpad.", tag("beta")),
                gap=14)
    note = t("Short sounds (chime, the 18 second iPhone clip) simply end. If the glasses are folded or off, the phone rings as usual.", 14)
    return page("What you hear", "Short, quiet, easy to stop. The glasses have open speakers, so people beside you may hear them.",
                col(listen, h("Stopping it", 21), stops, note, gap=16), 1100)


def hear_script():
    lines = json.dumps([[s[2], s[4]] for s in SOUNDS])
    handlers = ", ".join(f"p{i}: () => this.play({i})" for i in range(len(SOUNDS)))
    return f"""
class Component extends DCLogic {{
  halt() {{
    if (this.audio) {{ this.audio.onended = null; this.audio.pause(); this.audio = null; }}
    if (window.speechSynthesis) window.speechSynthesis.cancel();
  }}
  say(text) {{
    if (!text || !window.speechSynthesis) return;
    const u = new SpeechSynthesisUtterance(text);
    u.lang = 'en-GB';
    window.speechSynthesis.speak(u);
  }}
  play(i) {{
    const item = {lines}[i];
    this.halt();
    if (item[0] === 'voice') {{ this.say(item[1]); return; }}
    this.audio = new Audio(item[0] === 'adhan' ? '{ADHAN}' : '{CHIME}');
    this.audio.onended = () => this.say(item[1]);
    this.audio.play();
  }}
  componentWillUnmount() {{ this.halt(); }}
  renderVals() {{ return {{ {handlers}, stop: () => this.halt() }}; }}
}}
"""


W = "#FFFFFF"
DIM = "#B9C0CC"
FAINT = "#8A93A3"


def lens(title, panel, caption):
    """A 600x600 lens view drawn at 60%. Black is see-through on the real glasses, so the world shows around the card."""
    view = (f'<div style="width:360px;height:360px;box-sizing:border-box;border-radius:28px;background:#4D5963;display:flex;'
            f'align-items:center;justify-content:center;padding:18px;font-family:{SANS}">{panel}</div>')
    return col(t(title, 15, INK, 700), view, t(caption, 13, MUTED), gap=8, extra="width:360px")


def panel(*kids, gap=8):
    return col(*kids, gap=gap, extra="width:100%;box-sizing:border-box;background:rgba(8,10,14,.86);border-radius:20px;padding:18px 20px")


def meta(icon, text):
    return row(svg(icon, 17, DIM), t(text, 12, DIM, 700, "letter-spacing:.07em;text-transform:uppercase"), gap=8, align="center")


def lbtns(primary, other):
    def b(label, on):
        bg, fg = (W, "#0B0E13") if on else ("rgba(255,255,255,.14)", W)
        ring = "box-shadow:0 0 0 2px rgba(255,255,255,.55);" if on else ""
        return f'<div style="flex:1;text-align:center;font-size:14px;font-weight:600;padding:10px;border-radius:999px;background:{bg};color:{fg};{ring}">{label}</div>'
    return row(b(primary, True), b(other, False), gap=10, extra="margin-top:6px")


def big(text, size=34):
    return t(text, size, W, 700, "line-height:1.15")


def line(name, time, state="", note=""):
    color = FAINT if state == "past" else W
    weight = 700 if state == "next" else 500
    mark = "background:rgba(255,255,255,.16);" if state == "next" else ""
    label = name + (f' <span style="font-size:11px;color:{DIM};font-weight:500">{note}</span>' if note else "")
    return row(t(label, 15, color, weight, "line-height:1.2"), t(time, 15, color, weight, "line-height:1.2;white-space:nowrap"),
               gap=8, justify="space-between", align="center", extra=f"padding:5px 8px;border-radius:8px;{mark}")


def display():
    glance = panel(meta("clock", "Next prayer"), big("Asr  1:37 pm"), t("in 42 min", 20, W), t(MOSQUE, 12, DIM), lbtns("All today", "Close"))
    today = panel(meta("clock", "Today · London"),
                  col(line("Fajr", "6:05 am", "past"), line("Sunrise", "7:47 am", "past"), line("Dhuhr", "11:57 am", "past"),
                      line("Asr", "1:37 pm", "next", "next"), line("Maghrib", "3:55 pm"), line("Isha", "5:33 pm"), gap=1),
                  row(svg("compass", 15, DIM), t("Qibla 119° from north", 12, DIM), gap=6, align="center"), gap=6)
    alert = panel(meta("bell", "Time to pray"), big("Asr", 44), t("1:37 pm", 22, W), t(MOSQUE, 12, DIM), lbtns("Stop", "Dismiss"))
    jumuah = panel(meta("bell", "Time to pray · Friday"), big("Jumu’ah", 40), t("11:57 am", 22, W), t(MOSQUE, 12, DIM), lbtns("Stop", "Dismiss"))
    soon = panel(meta("clock", "Reminder"), big("Maghrib in 15 min", 28), t("3:55 pm", 20, W), t(MOSQUE, 12, DIM), lbtns("OK", "All today"))

    rnext = panel(meta("moon", "Ramadan 12"), big("Iftar  5:25 pm"), t("in 1 h 05 min", 20, W), t("Maghrib · " + MOSQUE, 12, DIM), lbtns("All today", "Close"))
    rtoday = panel(meta("moon", "Ramadan 12 · Jakarta"),
                   col(line("Imsak", "4:31 am", "past", "stop eating soon"), line("Fajr", "4:41 am", "past", "ends suhoor"),
                       line("Dhuhr", "12:10 pm", "past"), line("Asr", "3:20 pm", "past"), line("Iftar — Maghrib", "6:18 pm", "next"),
                       line("Isha", "7:28 pm"), gap=1),
                   t("Times: Kemenag Indonesia", 12, DIM), gap=6)
    suhoor = panel(meta("moon", "Suhoor reminder"), big("Imsak in 30 min", 30), t("Imsak 4:31 am · Fajr 4:41 am", 17, W), t("Times: Kemenag Indonesia", 12, DIM), lbtns("OK", "All today"))
    imsak = panel(meta("moon", "Imsak"), big("Stop eating soon", 30), t("Fajr ends suhoor at 4:41 am", 17, W), t("Times: Kemenag Indonesia", 12, DIM), lbtns("OK", "All today"))
    iftar = panel(meta("moon", "Ramadan 12"), big("Iftar — Maghrib", 30), t("5:25 pm", 22, W), t(MOSQUE, 12, DIM), lbtns("Stop", "Dismiss"))
    fajrsame = panel(meta("moon", "Ramadan 12"), big("Fajr", 44), t("5:27 am · suhoor has ended", 17, W), t(MOSQUE, 12, DIM), lbtns("Stop", "Dismiss"))

    nodata = panel(meta("clock", "MuslimSalat"), big("No times yet", 28), t("Open MuslimSalat on your phone once to choose a place.", 15, W), lbtns("Close", "Retry"))

    ordinary = row(lens("1 · Next prayer", glance, "From “Show on glasses” or the voice launch. The countdown is in minutes, refreshed when the card is sent again."),
                   lens("2 · Today", today, "Scrolls if needed. Past prayers dimmed, next one marked."),
                   lens("3 · Prayer time", alert, "Appears with the sound. Stop ends the sound and the card."), gap=20)
    more = row(lens("4 · Friday", jumuah, "Dhuhr reads Jumu’ah on Fridays."),
               lens("5 · Reminder before", soon, "Only if you set a reminder. Never an adhan."),
               lens("6 · Nothing saved", nodata, "Offline is fine once a month of times is saved."), gap=20)
    ram1 = row(lens("7 · Ramadan, next", rnext, "Day counter; Maghrib is named Iftar."),
               lens("8 · Ramadan, today", rtoday, "Imsak and Fajr both shown where they differ."),
               lens("9 · Suhoor reminder", suhoor, "30 minutes before Imsak by default. Chime only."), gap=20)
    ram2 = row(lens("10 · Imsak", imsak, "Chime only."),
               lens("11 · Iftar", iftar, "The one Maghrib alert."),
               lens("12 · Fajr, London in Ramadan", fajrsame, "Imsak and Fajr are the same minute: one card."), gap=20)

    how = card(h("Seeing it off", 20), table(["You do", "What happens"],
               [["Select <b>Stop</b> or <b>Dismiss</b> (Neural Band, or double tap on the temple touchpad)", "Sound stops, card closes"],
                ["Two-finger tap on the temple (Back)", "Meta ends the display session; the card goes"],
                ["Nothing", "The lens dims after 20 s and sleeps at 25 s. We end the session after the adhan, or after 1 minute for a silent card"],
                ["Single tap, or tap and hold, when a card has no buttons", "Meta’s own pause and stop of the session"],
                ["A call or another notification arrives", "Meta may interrupt our card"]],
               "minmax(0,1fr) minmax(0,1fr)"), gap=12)

    note = card(t("<b>How exact are these?</b> Meta draws lens cards with its own parts and type, so the real fonts, spacing and button shapes will differ: no Fraunces or gold there. "
                  "Words and order are ours. Black is see-through on the lens; the grey stands for the world behind it. Whether a card can wake a sleeping lens is not documented.", 14))

    return page("What you see on Meta Ray-Ban Display", "600×600 lens, shown at 60%. Sample times: London on 6 December 2026; Ramadan 12 (19 February 2027), London and Jakarta.",
                col(h("Every day", 22), ordinary, more, h("Ramadan", 22), ram1, ram2, how, note, gap=18), 1216)


def webapp():
    def view(*kids):
        return (f'<div style="width:360px;height:360px;box-sizing:border-box;border-radius:28px;background:#4D5963;padding:14px;display:flex">'
                f'<div style="flex:1;background:rgba(0,0,0,.9);border-radius:20px;padding:20px;display:flex;flex-direction:column;justify-content:center;gap:6px;font-family:{SANS}">{"".join(kids)}</div></div>')

    def frame(title, v, caption):
        return col(t(title, 15, INK, 700), v, t(caption, 13, MUTED), gap=8, extra="width:360px")

    def serif(text, size, color=W):
        return t(text, size, color, 600, f"font-family:{SERIF};line-height:1.1")

    def wline(name, time, state=""):
        color = {"past": "#7F8798", "next": NGOLD}.get(state, W)
        return row(t(name, 16, color, 600 if state == "next" else 500, "line-height:1.2"), t(time, 16, color, 600, "line-height:1.2"), justify="space-between", extra="padding:5px 2px")

    a = view(t("ASR", 13, NGOLD, 700, "letter-spacing:.12em"), serif("0:42", 96), t("at 1:37 pm", 18, W), t(MOSQUE, 12, DIM),
             row(t("Today →", 14, NGOLD, 700), justify="flex-end", extra="margin-top:8px"))
    b = view(t("TODAY · LONDON", 12, NGOLD, 700, "letter-spacing:.1em"), wline("Fajr", "6:05 am", "past"), wline("Sunrise", "7:47 am", "past"),
             wline("Dhuhr", "11:57 am", "past"), wline("Asr", "1:37 pm", "next"), wline("Maghrib", "3:55 pm"), wline("Isha", "5:33 pm"), t("Qibla 119° from north", 12, DIM))
    c = view(t("RAMADAN 12", 13, NGOLD, 700, "letter-spacing:.12em"), serif("1:05", 96), t("to Iftar — Maghrib, 5:25 pm", 17, W), t("Fajr was 5:27 am · suhoor ended", 12, DIM), t(MOSQUE, 12, DIM))

    boards = row(frame("Open it: next prayer", a, "Hours and minutes in Fraunces, gold on black (black is see-through)."),
                 frame("Today", b, "Move with the Neural Band or touchpad."),
                 frame("In Ramadan", c, "Same rules as the phone."), gap=20)

    howto = card(h("How someone adds it", 20), col(
        t("1. The website shows a button and a QR code for “MuslimSalat on Meta Ray-Ban Display”."),
        t("2. The wearer scans it with the phone; the Meta AI app asks to add the web app and marks it unverified."),
        t("3. It appears among the glasses’ apps. The first time, it asks to use location (from the phone); or pick a city."),
        t("Whether step 2 works for people who have not turned on Developer Mode is not stated clearly by Meta. It must be tried on real glasses.", 14, MUTED), gap=4), gap=10)

    limits = card(h("Honest limits", 20), col(
        t("· It cannot call you: nothing runs once it is closed. Alerts stay with the phone."),
        t("· It does not share settings with the phone app. Method and Asr stay automatic (your local mosque) unless chosen here."),
        t("· It needs hosting on HTTPS. I would build it here; putting it on muslimsalat.com is a website change that needs your OK."),
        t("· It uses the Meta glasses API key."), gap=4), gap=10)

    return page("Optional: a glance page for Meta Ray-Ban Display", "Layer C. The one way a lens view might reach ordinary wearers before Meta opens publishing.",
                col(boards, howto, limits, gap=16), 1216)
