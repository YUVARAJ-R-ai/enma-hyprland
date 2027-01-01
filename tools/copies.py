"""Makes the small and full-size copies of what tools/pictures (in main) took: tools/copies.py PICTURES GALLERY. Then tools/page.py GALLERY."""
import concurrent.futures as cf, pathlib, shutil, sys
from PIL import Image
pics, out = map(pathlib.Path, sys.argv[1:])
def conv(f):
    t = out / "screenshots" / (f.stem + ".webp")
    if not t.exists() or t.stat().st_mtime < f.stat().st_mtime: Image.open(f).convert("RGB").save(t, quality=90, method=5)
    u = out / "screenshots/small" / t.name
    if not u.exists() or u.stat().st_mtime < f.stat().st_mtime: Image.open(f).convert("RGB").resize((900, 562), Image.LANCZOS).save(u, quality=84, method=5)
    return t.stat().st_size
(out / "screenshots/small").mkdir(parents=True, exist_ok=True); (out / "films").mkdir(exist_ok=True)
with cf.ThreadPoolExecutor(3) as p: n = sum(p.map(conv, sorted(pics.glob("*.png"))))
for f in pics.glob("*.avif"): shutil.copy(f, out / "films" / f.name.removeprefix("film-"))
print(f"{n/1e6:.1f} MB screenshots")
