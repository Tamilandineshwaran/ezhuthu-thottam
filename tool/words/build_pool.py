"""Builds lib/data/word_pool.dart and tool/words/word_pool_review.csv from
tool/words/word_pool.txt, the word games' word pool.

Each word is checked: every letter must be one of the app's 247 letters (no
Grantha letters such as ஜ or ஸ), it must have 2 to 6 letters, and it must not
repeat. The English spelling in Roman letters is worked out from the Tamil.

Run from the repo root: python3 -I tool/words/build_pool.py
"""

import csv
import os
import sys

SRC = "tool/words/word_pool.txt"
DART = "lib/data/word_pool.dart"
REVIEW = "tool/words/word_pool_review.csv"

UYIR = list("அஆஇஈஉஊஎஏஐஒஓஔ")
UYIR_ROMAN = ["a", "aa", "i", "ee", "u", "oo", "e", "ae", "ai", "o", "oa", "au"]
SIGNS = ["", "ா", "ி", "ீ", "ு", "ூ", "ெ", "ே", "ை", "ொ", "ோ", "ௌ"]
BASES = list("கஙசஞடணதநபமயரலவழளறன")
PULLI = "்"

LETTERS = set(UYIR) | {"ஃ"}
for b in BASES:
    LETTERS.add(b + PULLI)
    for s in SIGNS:
        LETTERS.add(b + s)


def split_letters(word):
    out, buf = [], ""
    for ch in word:
        o = ord(ch)
        combining = 0x0BBE <= o <= 0x0BCD or o == 0x0BD7
        if buf and not combining:
            out.append(buf)
            buf = ""
        buf += ch
    if buf:
        out.append(buf)
    return out


def parts(letter):
    """(consonant or None, vowel index or None) for one letter."""
    if letter in UYIR:
        return None, UYIR.index(letter)
    if letter == "ஃ":
        return "ஃ", None
    base, rest = letter[0], letter[1:]
    if rest == PULLI:
        return base, None
    return base, SIGNS.index(rest)


HARD = {"க": "k", "ச": "ch", "ட": "t", "த": "th", "ப": "p", "ற": "R"}


def roman(word):
    """A plain Roman spelling, the way the app's other words are spelt."""
    ls = [parts(l) for l in split_letters(word)]
    out = []
    for i, (c, v) in enumerate(ls):
        prev = ls[i - 1] if i else None
        nxt = ls[i + 1] if i + 1 < len(ls) else None
        prev_c = prev[0] if prev and prev[1] is None else None  # a pulli letter
        pulli = c is not None and v is None
        if c == "ஃ":
            out.append("akh")
            continue
        if c is not None:
            if pulli and nxt and nxt[0] == c and c in HARD:
                sound = "" if c == "ச" else HARD[c]
            elif prev_c == c and c in HARD:
                sound = HARD[c]
            elif pulli and nxt and (c, nxt[0]) in (("ங", "க"), ("ஞ", "ச")):
                sound = "n"
            elif c == "க":
                sound = "k" if i == 0 or (prev_c and prev_c != "ங") else "g"
            elif c == "ச":
                sound = "j" if prev_c == "ஞ" else ("ch" if prev_c in ("ட", "ற") else "s")
            elif c == "ட":
                sound = "t" if i == 0 else "d"
            elif c == "ப":
                sound = "b" if prev_c == "ம" else "p"
            else:
                sound = {"ங": "ng", "ஞ": "nj", "ண": "N", "த": "th", "ந": "n",
                         "ம": "m", "ய": "y", "ர": "r", "ல": "l", "வ": "v",
                         "ழ": "zh", "ள": "L", "ற": "R", "ன": "n"}[c]
            out.append(sound)
        if v is not None:
            out.append(UYIR_ROMAN[v])
    return "".join(out)


def main():
    words, seen, problems = [], set(), []
    theme = ""
    with open(SRC, encoding="utf-8") as f:
        for n, raw in enumerate(f, 1):
            line = raw.strip()
            if not line:
                continue
            if line.startswith("## "):
                theme = line[3:]
                continue
            if line.startswith("#"):
                continue
            bits = line.split("|")
            if len(bits) != 3:
                problems.append(f"line {n}: needs tamil|english|emoji: {line}")
                continue
            tamil, english, emoji = (b.strip() for b in bits)
            letters = split_letters(tamil)
            bad = [l for l in letters if l not in LETTERS]
            if bad:
                problems.append(f"line {n}: {tamil} has letters outside the app: {bad}")
                continue
            if not 2 <= len(letters) <= 6:
                problems.append(f"line {n}: {tamil} has {len(letters)} letters")
                continue
            if tamil in seen:
                problems.append(f"line {n}: {tamil} is listed twice")
                continue
            if "\u200d" in emoji and not os.path.exists(os.path.join(
                    "assets", "pictures",
                    "-".join("%x" % ord(c) for c in emoji if c != "\ufe0f") + ".webp")):
                # The emoji font can't join emoji; a bundled 3D picture can.
                problems.append(f"line {n}: {tamil} emoji joins several emoji")
                continue
            seen.add(tamil)
            words.append((tamil, roman(tamil), english, emoji, theme, len(letters)))

    for p in problems:
        print(p)

    def q(s):
        return "'" + s.replace("\\", "\\\\").replace("'", "\\'") + "'"

    lines = [
        "// Made by tool/words/build_pool.py from tool/words/word_pool.txt.",
        "// Edit that file, not this one.",
        "",
        "/// More words for the word games, each as (tamil, roman, english,",
        "/// emoji), the emoji empty when there is no fitting picture.",
        "library;",
        "",
        "const List<(String, String, String, String)> wordPool = [",
    ]
    for t, r, e, p, _, _ in words:
        lines.append(f"  ({q(t)}, {q(r)}, {q(e)}, {q(p)}),")
    lines.append("];")
    lines += [
        "",
        "/// The theme each word sits under in word_pool.txt, in the file's order.",
        "/// The picture word sections are built from these groups.",
        "const Map<String, List<String>> wordPoolThemes = {",
    ]
    themes = {}
    for t, _, _, _, th, _ in words:
        themes.setdefault(th, []).append(t)
    for th, ts in themes.items():
        lines.append(f"  {q(th)}: [")
        for t in ts:
            lines.append(f"    {q(t)},")
        lines.append("  ],")
    lines.append("};")
    with open(DART, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

    with open(REVIEW, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        w.writerow(["number", "tamil", "roman", "english", "picture", "theme",
                    "letters", "spelling ok? (write a fix)"])
        for i, (t, r, e, p, th, n) in enumerate(words, 1):
            w.writerow([i, t, r, e, p, th, n, ""])

    pictured = sum(1 for w in words if w[3])
    print(f"{len(words)} words, {pictured} with a picture, {len(problems)} problems")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
