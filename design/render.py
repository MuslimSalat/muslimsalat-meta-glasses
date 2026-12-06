#!/usr/bin/env python3
"""Renders the plain HTML copies of the boards with headless Chrome.

  python3 -B design/render.py            measure heights into design/heights.json and write PNGs to design/out/png
  python3 -B design/render.py docs/design   also write the PNGs there (the README record, after approval)
"""
import json
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT))
from gen import BOARDS  # noqa: E402


def chrome(profile, *args, done):
    for attempt in range(3):
        try:
            return chrome_once(profile, *args, done=done)
        except SystemExit:
            if attempt == 2:
                raise


def chrome_once(profile, *args, done):
    """Runs headless Chrome until done(stdout_text) is true. This Chrome often stays alive after its work, so it is then stopped."""
    cmd = [CHROME, "--headless=new", "--disable-gpu", "--no-first-run", "--no-default-browser-check", "--use-mock-keychain",
           "--disable-background-networking", "--disable-component-update", "--disable-sync", "--hide-scrollbars",
           "--allow-file-access-from-files", f"--user-data-dir={profile}", "--virtual-time-budget=6000", *args]
    with tempfile.TemporaryFile("w+") as log:
        proc = subprocess.Popen(cmd, stdout=log, stderr=subprocess.DEVNULL)
        try:
            deadline = time.time() + 40
            while time.time() < deadline:
                log.seek(0)
                text = log.read()
                if done(text):
                    return text
                time.sleep(0.4)
            raise SystemExit("Chrome did not finish: " + " ".join(args))
        finally:
            proc.terminate()
            try:
                proc.wait(10)
            except subprocess.TimeoutExpired:
                proc.kill()


def written(path):
    """True once the file exists and has stopped growing."""
    last = [-1]

    def check(_):
        size = path.stat().st_size if path.exists() else 0
        same = size > 0 and size == last[0]
        last[0] = size
        return same
    return check


def main():
    subprocess.run([sys.executable, "-B", str(ROOT / "gen.py")], check=True, capture_output=True)
    out = ROOT / "out" / "png"
    out.mkdir(parents=True, exist_ok=True)
    heights = {}
    probe = ("<script>document.fonts.ready.then(()=>{const r=document.body.firstElementChild;"
             "const over=[...r.querySelectorAll('div')].filter(e=>getComputedStyle(e).overflow==='hidden'&&e.scrollHeight>e.clientHeight+1)"
             ".map(e=>e.textContent.slice(0,40)+' +'+(e.scrollHeight-e.clientHeight));"
             "document.title='M'+JSON.stringify({h:Math.ceil(r.getBoundingClientRect().height),w:r.scrollWidth,over})+'M';})</script>")
    with tempfile.TemporaryDirectory() as profile:
        for name, _, width, *_ in BOARDS:
            src = ROOT / "out" / "preview" / f"{name}.html"
            measured = src.with_name(f"_{name}.html")
            measured.write_text(src.read_text().replace("</body>", probe + "</body>"))
            dom = chrome(profile, f"--window-size={width},900", "--dump-dom", measured.as_uri(), done=lambda text: "</html>" in text)
            measured.unlink()
            found = re.search(r"<title>M(\{.*?\})M</title>", dom, re.S)
            info = json.loads(found.group(1).replace("&amp;", "&"))
            heights[name] = info["h"] + 24
            print(name, "width", info["w"], "of", width, "height", info["h"], "clipped:", info["over"])
            shot = out / (name + ".png")
            shot.unlink(missing_ok=True)
            chrome(profile, f"--window-size={width},{info['h']}", f"--screenshot={shot}", src.as_uri(), done=written(shot))
    (ROOT / "heights.json").write_text(json.dumps(heights, indent=1) + "\n")
    subprocess.run([sys.executable, "-B", str(ROOT / "gen.py")], check=True, capture_output=True)
    if len(sys.argv) > 1:
        dest = ROOT.parent / sys.argv[1]
        dest.mkdir(parents=True, exist_ok=True)
        for png in out.glob("*.png"):
            shutil.copy(png, dest / png.name)


if __name__ == "__main__":
    main()
