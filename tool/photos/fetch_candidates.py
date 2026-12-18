"""Find free photo candidates for picture words on Wikimedia Commons.

Reads tool/photos/queries.tsv, searches Commons for each word, keeps only
photos whose licence allows use in a commercial app (CC0, public domain,
CC BY, CC BY-SA; never NC or ND), and saves up to 3 candidates per word as
small JPEGs with their licence and author in meta.json, plus contact sheets
for choosing by eye.

Run by .github/workflows/photos.yml (GitHub's runners can reach Commons).
"""

import html
import json
import os
import re
import sys
import time
import urllib.parse
import urllib.request

from PIL import Image, ImageDraw

API = "https://commons.wikimedia.org/w/api.php"
UA = "TamilKidsWordPictures/1.0 (educational kids app; GitHub Actions)"
OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
PER_WORD = 3
OK_LICENSE = re.compile(r"^(cc0|pd.*|public domain|cc[- ]by(-sa)?[- ][0-9.]+.*)$", re.I)


def get(params):
    params = dict(params, format="json", formatversion="2")
    url = API + "?" + urllib.parse.urlencode(params)
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=40) as r:
                return json.load(r)
        except Exception as e:  # noqa: BLE001
            print("retry", attempt, e, file=sys.stderr)
            time.sleep(2 + attempt * 3)
    return {}


def search(q, extra=""):
    d = get({
        "action": "query", "list": "search", "srnamespace": "6",
        "srsearch": f"{q} filetype:bitmap {extra}".strip(), "srlimit": "15",
    })
    return [s["title"] for s in d.get("query", {}).get("search", [])]


def info(titles):
    if not titles:
        return []
    d = get({
        "action": "query", "titles": "|".join(titles), "prop": "imageinfo",
        "iiprop": "url|size|mime|extmetadata", "iiurlwidth": "480",
    })
    pages = {p["title"]: p for p in d.get("query", {}).get("pages", [])}
    out = []
    for t in titles:
        p = pages.get(t)
        if not p or "imageinfo" not in p:
            continue
        ii = p["imageinfo"][0]
        meta = {k: v.get("value", "") for k, v in ii.get("extmetadata", {}).items()}
        lic = (meta.get("License") or meta.get("LicenseShortName") or "").strip()
        short = meta.get("LicenseShortName", "")
        if not OK_LICENSE.match(lic) and not OK_LICENSE.match(short):
            continue
        if re.search(r"\b(nc|nd)\b", (lic + " " + short).lower()):
            continue
        if str(meta.get("NonFree", "")).lower() == "true":
            continue
        if ii.get("mime") not in ("image/jpeg", "image/png", "image/webp"):
            continue
        w, h = ii.get("width", 0), ii.get("height", 0)
        if w < 600 or h < 400 or not 0.6 <= w / max(h, 1) <= 2.0:
            continue
        artist = html.unescape(re.sub("<[^>]+>", "", meta.get("Artist", ""))).strip()
        out.append({
            "title": t,
            "license": short or lic,
            "license_url": meta.get("LicenseUrl", ""),
            "artist": artist[:200],
            "page": ii.get("descriptionurl", ""),
            "thumb": ii.get("thumburl", ""),
            "restrictions": meta.get("Restrictions", ""),
        })
    return out


def download(url, path):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=60) as r, open(path, "wb") as f:
        f.write(r.read())
    im = Image.open(path).convert("RGB")
    im.thumbnail((480, 480))
    im.save(path, "JPEG", quality=82)


def main():
    os.makedirs(os.path.join(OUT, "c"), exist_ok=True)
    rows = []
    for line in open("tool/photos/queries.tsv", encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        tamil, english, section, q = line.rstrip("\n").split("\t")
        rows.append({"tamil": tamil, "english": english, "section": section, "query": q})
    for i, r in enumerate(rows):
        r["index"] = i
        titles = search(r["query"], 'incategory:"Quality images"')
        titles += [t for t in search(r["query"]) if t not in titles]
        cands = info(titles[:20])[:PER_WORD]
        r["candidates"] = []
        for k, c in enumerate(cands):
            path = os.path.join(OUT, "c", f"{i:03d}_{k}.jpg")
            try:
                download(c["thumb"], path)
            except Exception as e:  # noqa: BLE001
                print("download failed", c["title"], e, file=sys.stderr)
                continue
            c["file"] = f"c/{i:03d}_{k}.jpg"
            r["candidates"].append(c)
        print(i, r["english"], len(r["candidates"]), flush=True)
        time.sleep(0.3)
    json.dump(rows, open(os.path.join(OUT, "meta.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    sheets(rows)


def sheets(rows, per=12, cell=220):
    os.makedirs(os.path.join(OUT, "sheets"), exist_ok=True)
    for s in range(0, len(rows), per):
        part = rows[s:s + per]
        sheet = Image.new("RGB", (cell * PER_WORD + 160, len(part) * (cell * 3 // 4 + 6)), "white")
        dr = ImageDraw.Draw(sheet)
        for j, r in enumerate(part):
            y = j * (cell * 3 // 4 + 6)
            dr.text((4, y + 4), f"{r['index']}\n{r['english'][:22]}", fill="black")
            for k, c in enumerate(r["candidates"]):
                im = Image.open(os.path.join(OUT, c["file"]))
                im.thumbnail((cell - 4, cell * 3 // 4 - 4))
                sheet.paste(im, (160 + k * cell, y))
                dr.text((162 + k * cell, y + 2), str(k), fill="red")
        sheet.save(os.path.join(OUT, "sheets", f"{s // per:02d}.jpg"), quality=80)


if __name__ == "__main__":
    main()
