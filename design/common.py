"""Shared look and small building blocks for the design boards."""

ICON = "/_blob/3ae45cfa9bd57570c57307c6bddd4621"
ADHAN = "/_blob/8089189a7d15ab8e006322429e17c804"
CHIME = "/_blob/312542d204a12fcd7a6722b56580c36b"

# Page (cream boards, as the website and the iPhone design)
BG = "#EDE9DF"
CARD = "#FFFFFF"
INK = "#1F1D18"
MUTED = "#5E5A50"
LINE = "#E7E2D6"
GOLD = "#B8860B"
GOLDTXT = "#7A5A0C"
GREEN = "#1E5A2B"
RED = "#8A2B1D"
# Phone (navy app background)
NAVY = "#10172E"
NCARD = "#1B2444"
NLINE = "#2E395F"
NTXT = "#F4F1E8"
NMUTED = "#AEB6D0"
NGOLD = "#E8B83A"

SERIF = "Fraunces, Georgia, serif"
SANS = "Inter, system-ui, -apple-system, sans-serif"

FONTS = ('<link href="https://fonts.googleapis.com/css2?family=Fraunces:opsz,wght@9..144,500;9..144,600'
         '&amp;family=Inter:wght@400;500;600;700&amp;display=swap" rel="stylesheet">')


def svg(name, size=20, color="currentColor", stroke=1.8):
    paths = {
        "bell": '<path d="M6 16V11a6 6 0 1 1 12 0v5l1.6 2H4.4z"/><path d="M10 21h4"/>',
        "clock": '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3.2 2"/>',
        "moon": '<path d="M19 14.5A8 8 0 0 1 9.5 5a8 8 0 1 0 9.5 9.5z"/>',
        "compass": '<circle cx="12" cy="12" r="8.5"/><path d="M12 6l2.4 6h-4.8z" fill="currentColor"/><path d="M12 18l-2.4-6h4.8z"/>',
        "glasses": '<circle cx="6.5" cy="14" r="3.8"/><circle cx="17.5" cy="14" r="3.8"/><path d="M10.3 13c1-1 2.4-1 3.4 0M2.7 13.5L4.6 7M21.3 13.5L19.4 7"/>',
        "speaker": '<path d="M4 9.5v5h3.5L13 19V5L7.5 9.5z"/><path d="M16.5 9a4 4 0 0 1 0 6M19 6.5a8 8 0 0 1 0 11"/>',
        "check": '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
        "chev": '<path d="M9 5l7 7-7 7"/>',
        "back": '<path d="M15 5l-7 7 7 7"/>',
        "play": '<path d="M8 5.5v13l11-6.5z" fill="currentColor"/>',
        "stop": '<rect x="6.5" y="6.5" width="11" height="11" rx="2" fill="currentColor"/>',
        "info": '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.5M12 7.6v.2"/>',
        "phone": '<rect x="7" y="3" width="10" height="18" rx="2.5"/><path d="M11 18h2"/>',
        "mic": '<rect x="9" y="4" width="6" height="10" rx="3"/><path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21"/>',
    }
    return (f'<svg width="{size}" height="{size}" viewBox="0 0 24 24" fill="none" stroke="{color}" stroke-width="{stroke}" '
            f'stroke-linecap="round" stroke-linejoin="round" style="color:{color};flex:none" aria-hidden="true">{paths[name]}</svg>')


def row(*kids, gap=12, align="stretch", justify="flex-start", extra=""):
    return f'<div style="display:flex;flex-direction:row;gap:{gap}px;align-items:{align};justify-content:{justify};{extra}">{"".join(kids)}</div>'


def col(*kids, gap=12, extra=""):
    return f'<div style="display:flex;flex-direction:column;gap:{gap}px;{extra}">{"".join(kids)}</div>'


def t(text, size=15, color=INK, weight=400, extra=""):
    return f'<div style="font-size:{size}px;line-height:1.45;color:{color};font-weight:{weight};{extra}">{text}</div>'


def h(text, size=24, color=INK, extra=""):
    return f'<h2 style="margin:0;font-family:{SERIF};font-weight:600;font-size:{size}px;line-height:1.2;color:{color};{extra}">{text}</h2>'


def card(*kids, gap=10, pad=20, extra=""):
    return col(*kids, gap=gap, extra=f"background:{CARD};border:1px solid {LINE};border-radius:16px;padding:{pad}px;{extra}")


def tag(kind, label=None):
    colors = {"yes": ("#E2F0E4", GREEN, "Yes"), "test": ("#FBF0D3", GOLDTXT, "To prove on glasses"),
              "beta": ("#E4E8F6", "#28356B", "Testers only"), "soon": ("#EFEBE1", MUTED, "Not yet"),
              "no": ("#F6E3DF", RED, "No")}
    bg, fg, default = colors[kind]
    return (f'<span style="display:inline-block;background:{bg};color:{fg};font-size:12px;font-weight:700;border-radius:999px;'
            f'padding:3px 10px;white-space:nowrap">{label or default}</span>')


def table(head, rows, cols, size=14):
    grid = f"display:grid;grid-template-columns:{cols};column-gap:16px"
    out = [f'<div style="{grid};padding:0 0 8px;border-bottom:2px solid {LINE}">' +
           "".join(t(c, 12, MUTED, 700, "text-transform:uppercase;letter-spacing:.06em") for c in head) + "</div>"]
    for r in rows:
        out.append(f'<div style="{grid};padding:10px 0;border-bottom:1px solid {LINE};align-items:start">' +
                   "".join(f'<div style="font-size:{size}px;line-height:1.45">{c}</div>' for c in r) + "</div>")
    return col(*out, gap=0)


def page(title, sub, body, width):
    head = row(f'<img src="{ICON}" alt="" style="width:56px;height:56px;border-radius:14px">',
               col(f'<h1 style="margin:0;font-family:{SERIF};font-weight:600;font-size:36px;line-height:1.15">{title}</h1>',
                   t(sub, 16, MUTED), gap=4), gap=16, align="center")
    return (f'<div style="width:{width}px;box-sizing:border-box;padding:48px;background:{BG};color:{INK};font-family:{SANS};'
            f'display:flex;flex-direction:column;gap:28px">{head}{body}</div>')


def phone(title, *kids, caption="", back=None, android=False):
    radius = 26 if android else 44
    top = ""
    if back:
        top = row(svg("back", 18, NGOLD, 2.2), t(back, 14, NGOLD, 600), gap=4, align="center")
    screen = col(t("&#160;", 8), top, h(title, 26, NTXT), *kids, gap=10,
                 extra=f"width:300px;height:676px;box-sizing:border-box;padding:16px 14px;background:{NAVY};border:6px solid #07090F;"
                       f"border-radius:{radius}px;overflow:hidden")
    cap = t(caption, 13, MUTED) if caption else ""
    return col(screen, cap, gap=10, extra="width:300px")


def ncard(*rows_):
    return col(*rows_, gap=0, extra=f"background:{NCARD};border:1px solid {NLINE};border-radius:16px;overflow:hidden")


def nrow(label, sub="", right="", icon=None, first=False):
    left = col(t(label, 14, NTXT, 500), t(sub, 11.5, NMUTED) if sub else "", gap=1, extra="flex:1;min-width:0")
    border = "" if first else f"border-top:1px solid {NLINE};"
    ic = svg(icon, 17, NGOLD) if icon else ""
    return row(ic, left, right, gap=10, align="center", extra=f"padding:9px 12px;{border}")


def nval(text):
    return row(t(text, 13, NMUTED), svg("chev", 14, NMUTED), gap=4, align="center")


def toggle(on):
    bg = NGOLD if on else "#39446A"
    knob = "flex-end" if on else "flex-start"
    return (f'<div role="img" aria-label="{"On" if on else "Off"}" style="width:42px;height:24px;border-radius:12px;background:{bg};padding:2px;'
            f'box-sizing:border-box;display:flex;justify-content:{knob};flex:none"><div style="width:20px;height:20px;border-radius:10px;background:#fff"></div></div>')


def radio(on):
    return svg("check", 17, NGOLD, 2.4) if on else '<div style="width:17px;flex:none"></div>'


def seg(options, on):
    cells = []
    for o in options:
        sel = o == on
        cells.append(f'<div style="flex:1;text-align:center;font-size:12.5px;font-weight:600;padding:7px 4px;border-radius:9px;'
                     f'background:{NGOLD if sel else "transparent"};color:{NAVY if sel else NTXT}">{o}</div>')
    return row(*cells, gap=2, extra=f"background:{NCARD};border:1px solid {NLINE};border-radius:12px;padding:3px")


def nnote(text, warn=False):
    bg = "#33290F" if warn else "#171F3B"
    return row(svg("info", 15, NGOLD), t(text, 11.5, NTXT), gap=8, extra=f"background:{bg};border-radius:12px;padding:10px")


def nlabel(text):
    return t(text, 11, NMUTED, 700, "text-transform:uppercase;letter-spacing:.07em;padding:2px 4px 0")


def nbutton(text, primary=True):
    bg, fg, bd = (NGOLD, NAVY, NGOLD) if primary else (NCARD, NTXT, NLINE)
    return (f'<button style="font:600 14px {SANS};background:{bg};color:{fg};border:1px solid {bd};border-radius:999px;'
            f'padding:12px;width:100%;min-height:44px">{text}</button>')
