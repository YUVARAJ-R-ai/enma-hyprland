"""Google Lens for a part of the screen: choose it, and a Chrome window shows what Google finds.
Only the chosen part is sent, straight from your Chrome to Google. Escape while choosing sends nothing.

args: chrome, background colour, text colour"""
import base64
import html
import os
import pathlib
import struct
import subprocess
import sys
import time

KEEP = 30   # seconds the page stays, for a Chrome that has to start first


def page(png, ground, paper, now):
    size = "%d,%d" % struct.unpack(">II", png[16:24])
    look = html.escape(f"background:{ground};color:{paper}")
    return f"""<!doctype html><meta charset="utf-8"><title>Lens</title>
<body style="{look};font:18px sans-serif;display:grid;place-items:center;height:95vh">Asking Google Lens
<form hidden method="post" enctype="multipart/form-data" action="https://lens.google.com/v3/upload?ep=ccm&amp;s=&amp;st={int(now * 1000)}">
<input type="file" name="encoded_image"><input name="processed_image_dimensions" value="{size}"></form>
<script>
const f = document.forms[0], t = new DataTransfer()
t.items.add(new File([Uint8Array.from(atob("{base64.b64encode(png).decode()}"), c => c.charCodeAt(0))], "image.png", {{ type: "image/png" }}))
f[0].files = t.files
f.submit()
</script>"""


def main(chrome, ground, paper):
    time.sleep(0.6)   # the dock leaves the screen first
    place = subprocess.run(["slurp"], capture_output=True, text=True)
    if place.returncode or not place.stdout.strip():
        return
    png = subprocess.run(["grim", "-g", place.stdout.strip(), "-"], capture_output=True, check=True).stdout
    folder = pathlib.Path(os.environ["XDG_RUNTIME_DIR"]) / "os-rise"   # in memory, only this user can read it
    folder.mkdir(mode=0o700, exist_ok=True)
    f = folder / f"lens-{os.getpid()}.html"
    try:
        with open(os.open(f, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as out:
            out.write(page(png, ground, paper, time.time()))
        subprocess.Popen([chrome, f"--app=file://{f}"], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(float(os.environ.get("OS_RISE_LENS_KEEP", KEEP)))
    finally:
        f.unlink(missing_ok=True)


if __name__ == "__main__":
    main(*sys.argv[1:4])
