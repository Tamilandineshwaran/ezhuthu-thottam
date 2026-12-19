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
import urllib.error
import urllib.parse
import urllib.request

from PIL import Image, ImageDraw

API = "https://commons.wikimedia.org/w/api.php"
UA = "TamilKidsWordPictures/1.0 (educational kids app; GitHub Actions)"
OUT = next((a for a in sys.argv[1:] if not a.startswith("--")), "out")
PER_WORD = 4
OK_LICENSE = re.compile(r"^(cc0|pd.*|public domain|cc[- ]by(-sa)?[- ][0-9.]+.*)$", re.I)


def fetch(url, timeout=40):
    """Fetch url, waiting and trying again when Commons asks us to slow down."""
    last = None
    for attempt in range(7):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=timeout) as r:
                return r.read()
        except urllib.error.HTTPError as e:
            last = e
            wait = e.headers.get("Retry-After") if e.headers else None
            delay = int(wait) if wait and wait.isdigit() else 5 * (attempt + 1)
            print("retry", attempt, e.code, url[:90], file=sys.stderr)
            time.sleep(min(delay, 60))
        except Exception as e:  # noqa: BLE001
            last = e
            print("retry", attempt, e, file=sys.stderr)
            time.sleep(3 * (attempt + 1))
    raise RuntimeError(f"gave up: {last}")


def get(params):
    """Ask the API, waiting and asking again when Commons is busy, so a busy
    moment doesn't leave a word with no candidates."""
    params = dict(params, format="json", formatversion="2")
    for attempt in range(5):
        try:
            d = json.loads(fetch(API + "?" + urllib.parse.urlencode(params)))
            if "query" in d or "error" not in d:
                return d
            print("api error", d.get("error"), file=sys.stderr)
        except Exception as e:  # noqa: BLE001
            print("api failed", e, file=sys.stderr)
        time.sleep(15 * (attempt + 1))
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
        "iiprop": "url|size|mime|extmetadata", "iiurlwidth": "960",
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
    with open(path, "wb") as f:
        f.write(fetch(url, timeout=60))
    im = Image.open(path).convert("RGB")
    im.thumbnail((960, 960))
    im.save(path, "JPEG", quality=82)


SHARD = int(os.environ.get("SHARD", "0"))
SHARDS = int(os.environ.get("SHARDS", "1"))


def combine():
    """Merge the shards' meta-N.json into meta.json, then make the sheets."""
    rows = json.load(open(os.path.join(OUT, "meta.json"), encoding="utf-8")) \
        if os.path.exists(os.path.join(OUT, "meta.json")) else []
    by = {}
    for name in sorted(os.listdir(OUT)):
        if name.startswith("meta-") and name.endswith(".json"):
            for r in json.load(open(os.path.join(OUT, name), encoding="utf-8")):
                if r.get("candidates") or r["index"] not in by:
                    by[r["index"]] = r
            os.remove(os.path.join(OUT, name))
    if by:
        rows = [by[i] for i in sorted(by)]
    json.dump(rows, open(os.path.join(OUT, "meta.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    sheets(rows)
    picked(rows)


def main():
    if "--combine" in sys.argv:
        return combine()
    os.makedirs(os.path.join(OUT, "c"), exist_ok=True)
    rows = []
    for line in open("tool/photos/queries.tsv", encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        tamil, english, section, q = line.rstrip("\n").split("\t")
        rows.append({"tamil": tamil, "english": english, "section": section, "query": q})
    # Keep what an earlier run already found (the workflow puts it in OUT).
    done = {}
    old = os.path.join(OUT, "meta.json")
    if os.path.exists(old):
        for r in json.load(open(old, encoding="utf-8")):
            if r.get("candidates"):
                done[r["tamil"]] = r
    for i, r in enumerate(rows):
        r["index"] = i
        prev = done.get(r["tamil"])
        if prev and prev.get("index") == i and prev.get("query") == r["query"]:
            r["candidates"] = prev["candidates"]
            continue
        if i % SHARDS != SHARD:
            r["candidates"] = []
            continue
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
            time.sleep(1)
        print(i, r["english"], len(r["candidates"]), flush=True)
        time.sleep(3)
    if SHARDS > 1:
        mine = [r for r in rows if r["index"] % SHARDS == SHARD]
        json.dump(mine, open(os.path.join(OUT, f"meta-{SHARD}.json"), "w", encoding="utf-8"),
                  ensure_ascii=False, indent=1)
        return
    json.dump(rows, open(os.path.join(OUT, "meta.json"), "w", encoding="utf-8"),
              ensure_ascii=False, indent=1)
    sheets(rows)
    picked(rows)


def picked(rows):
    """Fetch the photos chosen by eye (tool/photos/picks.tsv) at a size fit
    for the app, as picked/NNN.jpg."""
    if not os.path.exists("tool/photos/picks.tsv"):
        return
    os.makedirs(os.path.join(OUT, "picked"), exist_ok=True)
    for line in open("tool/photos/picks.tsv", encoding="utf-8"):
        if line.startswith("#") or not line.strip():
            continue
        idx, tamil, _english, pick = line.rstrip("\n").split("\t")[:4]
        r = rows[int(idx)]
        if pick == "-" or r["tamil"] != tamil or int(pick) >= len(r["candidates"]):
            continue
        c = r["candidates"][int(pick)]
        path = os.path.join(OUT, "picked", f"{int(idx):03d}.jpg")
        if os.path.exists(path) and open(path + ".src").read() == c["title"]:
            continue
        url = re.sub(r"/\d+px-", "/960px-", c["thumb"])
        try:
            with open(path, "wb") as f:
                f.write(fetch(url, timeout=60))
            im = Image.open(path).convert("RGB")
            im.save(path, "JPEG", quality=90)
            open(path + ".src", "w").write(c["title"])
        except Exception as e:  # noqa: BLE001
            print("picked failed", c["title"], e, file=sys.stderr)
            if os.path.exists(path):
                os.remove(path)
        time.sleep(1)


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
