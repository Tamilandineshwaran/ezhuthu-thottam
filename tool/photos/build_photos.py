"""Bundle the chosen photos into the app.

Reads tool/photos/picks.tsv (the candidate chosen by eye for each word, or -
when none fits) and the photo-candidates branch's meta.json, crops each
chosen photo to a square, saves it as WebP in assets/photos, and writes
lib/data/word_photos.dart with each photo's author, licence and page.

Run from the repo root with the photo-candidates branch unpacked at DIR:
    python3 -I tool/photos/build_photos.py DIR
"""

import json
import os
import re
import sys

from PIL import Image

SIZE = 600
QUALITY = 70


def dart(s):
    return "'" + s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$") + "'"


def licence_name(c):
    lic = c["license"].strip()
    if re.fullmatch(r"(?i)cc0.*", lic):
        return "CC0"
    if re.fullmatch(r"(?i)(pd.*|public domain)", lic):
        return "Public domain"
    m = re.fullmatch(r"(?i)cc[- ]by(-sa)?[- ]([0-9.]+)(.*)", lic)
    if not m:
        raise SystemExit(f"unexpected licence {lic!r} for {c['title']}")
    return f"CC BY{'-SA' if m.group(1) else ''} {m.group(2)}{m.group(3)}".strip()


def main():
    src = sys.argv[1]
    meta = {r["index"]: r for r in json.load(open(os.path.join(src, "meta.json"), encoding="utf-8"))}
    os.makedirs("assets/photos", exist_ok=True)
    for f in os.listdir("assets/photos"):
        if f.endswith(".webp"):
            os.remove(os.path.join("assets/photos", f))
    entries = []
    for line in open("tool/photos/picks.tsv", encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        idx, tamil, english, pick = line.rstrip("\n").split("\t")[:4]
        if pick == "-":
            continue
        r = meta[int(idx)]
        assert r["tamil"] == tamil, (idx, tamil, r["tamil"])
        c = r["candidates"][int(pick)]
        big = os.path.join(src, "picked", f"{int(idx):03d}.jpg")
        im = Image.open(big if os.path.exists(big) else os.path.join(src, c["file"])).convert("RGB")
        w, h = im.size
        side = min(w, h)
        left, top = (w - side) // 2, (h - side) // 2
        im = im.crop((left, top, left + side, top + side)).resize((SIZE, SIZE), Image.LANCZOS) \
            if side >= SIZE else im.crop((left, top, left + side, top + side))
        name = f"{int(idx):03d}_" + re.sub(r"[^a-z0-9]+", "_", english.lower()).strip("_")
        im.save(f"assets/photos/{name}.webp", "WEBP", quality=QUALITY, method=6)
        artist = re.sub(r"\s+", " ", c["artist"]).strip() or "Unknown author"
        entries.append((tamil, name, artist, licence_name(c), c["page"]))
    out = open("lib/data/word_photos.dart", encoding="utf-8").read()
    head = out[: out.index("const Map<String, WordPhoto> wordPhotos")]
    tail = out[out.index("/// Every photo's credit"):]
    body = "const Map<String, WordPhoto> wordPhotos = {\n" + "".join(
        f"  {dart(t)}: WordPhoto(\n    {dart(n)},\n    {dart(a)},\n    {dart(l)},\n    {dart(p)},\n  ),\n"
        for t, n, a, l, p in entries) + "};\n\n"
    open("lib/data/word_photos.dart", "w", encoding="utf-8").write(head + body + tail)
    total = sum(os.path.getsize(os.path.join("assets/photos", f)) for f in os.listdir("assets/photos"))
    print(f"{len(entries)} photos, {total // 1024} KB")


if __name__ == "__main__":
    main()
