"""Render khung HTML -> PNG 1080x1350 bằng Chrome headless (chạy cục bộ).

    python render.py <file.html | thư mục> [...] [--out THƯ_MỤC]

Mặc định ảnh ra nằm ở thư mục `out/` cạnh thư mục chứa file HTML
(vd. promo/posts/a.html -> promo/out/a.png).
"""
import argparse
import pathlib
import subprocess

CHROMES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]

ap = argparse.ArgumentParser()
ap.add_argument("inputs", nargs="+")
ap.add_argument("--out")
ap.add_argument("--size", default="1080,1350")
a = ap.parse_args()

chrome = next((c for c in CHROMES if pathlib.Path(c).exists()), None)
if not chrome:
    raise SystemExit("Không thấy Chrome/Edge")

files = []
for i in a.inputs:
    p = pathlib.Path(i).resolve()
    files += sorted(p.glob("*.html")) if p.is_dir() else [p]

for f in files:
    out = pathlib.Path(a.out).resolve() if a.out else f.parent.parent / "out"
    out.mkdir(parents=True, exist_ok=True)
    png = out / (f.stem + ".png")
    subprocess.run([chrome, "--headless=new", "--disable-gpu", "--hide-scrollbars",
                    "--force-device-scale-factor=1", f"--window-size={a.size}",
                    "--virtual-time-budget=2000", f"--screenshot={png}", f.as_uri()],
                   check=True, capture_output=True)
    print("->", png)
