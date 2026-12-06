#!/usr/bin/env python3
"""Builds the design canvas boards (design/out/project) and plain HTML copies for rendering (design/out/preview)."""
import datetime
import json
import pathlib
import re
import sys

sys.dont_write_bytecode = True
ROOT = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT))

from common import FONTS, BG  # noqa: E402
import boards_glasses, boards_phone, boards_plan  # noqa: E402

OUT = ROOT / "out"
LOGIC = "class Component extends DCLogic { renderVals() { return {}; } }"

# file, title, width, builder, script, interactive
BOARDS = [
    ("Main", "Overview: what is possible", 1280, boards_plan.overview, LOGIC, False),
    ("Features", "Feature list and decisions", 1280, boards_plan.features, LOGIC, False),
    ("Alerts", "How an alert reaches the glasses", 1280, boards_plan.alerts, LOGIC, False),
    ("Hear", "What you hear (press play)", 1100, boards_glasses.hear, boards_glasses.hear_script(), True),
    ("Display", "What you see on Ray-Ban Display", 1216, boards_glasses.display, LOGIC, False),
    ("WebPage", "Optional glance web page", 1216, boards_glasses.webapp, LOGIC, False),
    ("Settings", "Glasses settings on the phone", 1708, boards_phone.settings, LOGIC, False),
    ("Setup", "Setup and pairing", 1380, boards_phone.setup, LOGIC, False),
    ("Tests", "Test plan", 1280, boards_plan.tests, LOGIC, False),
    ("Research", "Research and sources", 1280, boards_plan.research, LOGIC, False),
]
ROWS = [["Main", "Features", "Alerts"], ["Hear", "Display", "WebPage"], ["Settings", "Setup"], ["Tests", "Research"]]
STYLE = "body{margin:0}a{color:#7A5A0C}a:hover{color:#B8860B}"


def dc(name, title, width, height, body, script):
    props = json.dumps({"$preview": {"width": width, "height": height}})
    return (f'<!doctype html>\n<html lang="en">\n<head>\n<meta charset="utf-8">\n<title>{title}</title>\n<script src="./support.js"></script>\n</head>\n'
            f'<body>\n<x-dc>\n<helmet>\n{FONTS}\n<style>{STYLE}</style>\n</helmet>\n{body}\n</x-dc>\n'
            f"<script type=\"text/x-dc\" data-dc-script data-props='{props}'>\n{script}\n</script>\n</body>\n</html>\n")


def main():
    heights = {}
    hfile = ROOT / "heights.json"
    if hfile.exists():
        heights = json.loads(hfile.read_text())
    (OUT / "project").mkdir(parents=True, exist_ok=True)
    (OUT / "preview").mkdir(parents=True, exist_ok=True)
    meta = {}
    for name, title, width, builder, script, interactive in BOARDS:
        body = builder()
        height = heights.get(name, 1600)
        # Fill the frame so a board never shows a bare strip under its content.
        body = body.replace(f"background:{BG};", f"background:{BG};min-height:{height}px;", 1)
        (OUT / "project" / f"{name}.dc.html").write_text(dc(name, title, width, height, body, script))
        preview = re.sub(r"min-height:\d+px;", "", body, count=1).replace("/_blob/3ae45cfa9bd57570c57307c6bddd4621", "../../assets/icon-192.png")
        (OUT / "preview" / f"{name}.html").write_text(
            f'<!doctype html><html lang="en"><head><meta charset="utf-8">{FONTS}<style>{STYLE}</style></head><body>{preview}</body></html>')
        meta[name] = (title, width, height, interactive)
    boards, order, y = {}, [], 0
    for names in ROWS:
        x = 0
        for name in names:
            title, width, height, interactive = meta[name]
            entry = {"x": x, "y": y, "w": width, "h": height, "title": title}
            if interactive:
                entry["is_interactive"] = True
            boards[f"{name}.dc.html"] = entry
            order.append(f"{name}.dc.html")
            x += width + 80
        y += max(meta[n][2] for n in names) + 160
    canvas = {"v": 3, "createdOnFiles": {"v": 1, "at": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")},
              "title": "MuslimSalat for Meta glasses — design", "launch": {"view": "canvas"}, "pages": [],
              "boards": boards, "order": order, "notes": {}, "designSystems": []}
    (OUT / "project" / "canvas.json").write_text(json.dumps(canvas, indent=1))
    print(json.dumps({n: (m[1], m[2]) for n, m in meta.items()}))


if __name__ == "__main__":
    main()
