"""Listens to the single-letter clips with free Tamil speech recognition.

A one-letter prompt can be misread by the voice (ஒ came out as "oda"), and a
length or loudness check can't hear that. This transcribes each letter clip
with two recognisers and writes tool/voice/asr_letters.csv: the letter, what
each recogniser heard, and a flag when neither heard just that letter.
Recognisers are not perfect on single sounds, so a flag means "listen to
this one", not "this one is wrong".

  python tool/voice/asr_check.py [--extra path=letter ...]

Models (Hugging Face, run only on GitHub Actions; nothing ships in the app):
  openai/whisper-small (MIT) and Harveenchadha/vakyansh-wav2vec2-tamil-tam-250.
"""

import argparse
import csv
import re
import subprocess
import sys

RATE = 16000
WHISPER = "openai/whisper-small"
WAV2VEC = "Harveenchadha/vakyansh-wav2vec2-tamil-tam-250"


def load(path):
    import numpy as np
    pcm = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-f", "s16le", "-ac", "1", "-ar", str(RATE), "-"],
        check=True, capture_output=True,
    ).stdout
    wav = np.frombuffer(pcm, dtype=np.int16).astype(np.float32) / 32768
    pad = np.zeros(int(0.3 * RATE), dtype=np.float32)
    return np.concatenate([pad, wav, pad])


def clean(text):
    return re.sub(r"[^\u0B80-\u0BFF]", "", text or "")


# Recognisers can't hear these apart on a lone syllable (letters that sound the
# same, or nearly, and long and short vowels), so scoring treats each group as
# one. What's left to catch is an extra or a wrong sound, like "oda" for ஒ.
SAME = str.maketrans({
    "ண": "ந", "ன": "ந", "ள": "ல", "ழ": "ர", "ற": "ர",
    "ீ": "ி", "ூ": "ு", "ே": "ெ", "ோ": "ொ",
    "ஈ": "இ", "ஊ": "உ", "ஏ": "எ", "ஓ": "ஒ",
})


def norm(text):
    """Spellings recognisers use for the same sound: ai heard as aay, e/ai glides."""
    t = clean(text)
    for a, b in (("ாயி", "ை"), ("ாய்", "ை"), ("அயி", "ஐ"), ("அய்", "ஐ")):
        t = t.replace(a, b)
    t = t.translate(SAME)
    return t.rstrip("்ய").rstrip("்") if len(t) > 1 else t


def distance(a, b):
    """Edit distance between two strings, by character."""
    row = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        prev, row[0] = row[0], i
        for j, y in enumerate(b, 1):
            prev, row[j] = row[j], min(row[j] + 1, row[j - 1] + 1, prev + (x != y))
    return row[-1]


def score(letter, heard):
    """0 when a recogniser heard the letter; grows with extra or wrong sounds."""
    target = norm(letter)
    heard = [norm(h) for h in heard if clean(h)]
    if not heard:  # neither recogniser heard anything: no evidence it is right
        return 9
    return min(distance(h, target) for h in heard)


def load_recognisers():
    import torch
    from transformers import (AutoModelForCTC, AutoProcessor,
                              WhisperForConditionalGeneration, WhisperProcessor)

    recognisers = []
    try:
        wp = WhisperProcessor.from_pretrained(WHISPER)
        wm = WhisperForConditionalGeneration.from_pretrained(WHISPER).eval()

        def whisper(wav):
            feats = wp(wav, sampling_rate=RATE, return_tensors="pt").input_features
            with torch.inference_mode():
                ids = wm.generate(feats, language="ta", task="transcribe", max_new_tokens=20)
            return wp.batch_decode(ids, skip_special_tokens=True)[0]
        recognisers.append(("whisper", whisper))
    except Exception as e:  # keep going with the other one
        print("whisper not loaded:", e, flush=True)
    try:
        cp = AutoProcessor.from_pretrained(WAV2VEC)
        cm = AutoModelForCTC.from_pretrained(WAV2VEC).eval()

        def wav2vec(wav):
            x = cp(wav, sampling_rate=RATE, return_tensors="pt").input_values
            with torch.inference_mode():
                ids = cm(x).logits.argmax(-1)
            return cp.batch_decode(ids)[0]
        recognisers.append(("wav2vec", wav2vec))
    except Exception as e:
        print("wav2vec not loaded:", e, flush=True)
    return recognisers



def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--out", default="tool/voice/asr_letters.csv")
    ap.add_argument("--extra", nargs="*", default=[], help="path=letter, e.g. an old clip to compare")
    args = ap.parse_args()

    with open(args.manifest, newline="", encoding="utf-8") as f:
        items = [(n, r["file"], r["say_this_tamil"]) for n, r in enumerate(csv.DictReader(f), 1)
                 if r["kind"] == "letter" and len(r["say_this_tamil"]) <= 3]
    for e in args.extra:
        path, letter = e.split("=", 1)
        items.append((0, path, letter))

    recognisers = load_recognisers()
    if not recognisers:
        print("no recogniser could be loaded")
        return 1

    names = [n for n, _ in recognisers]
    out = [["row", "file", "letter"] + names + ["flag"]]
    flagged = 0
    for n, path, letter in items:
        wav = load(path)
        heard = [clean(fn(wav)) for _, fn in recognisers]
        ok = score(letter, heard) == 0
        longer = all(len(norm(h)) > len(norm(letter)) + 1 for h in heard)
        flag = "" if ok else ("extra sound?" if longer else "listen")
        flagged += bool(flag)
        out.append([n, path, letter] + heard + [flag])
        print(n, path, letter, heard, flag, flush=True)
    with open(args.out, "w", newline="", encoding="utf-8") as f:
        csv.writer(f).writerows(out)
    print(f"{len(items)} clips, {flagged} flagged")
    return 0


if __name__ == "__main__":
    sys.exit(main())
