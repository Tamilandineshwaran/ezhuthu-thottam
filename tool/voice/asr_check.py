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


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--out", default="tool/voice/asr_letters.csv")
    ap.add_argument("--extra", nargs="*", default=[], help="path=letter, e.g. an old clip to compare")
    args = ap.parse_args()

    import torch
    from transformers import (AutoModelForCTC, AutoProcessor,
                              WhisperForConditionalGeneration, WhisperProcessor)

    with open(args.manifest, newline="", encoding="utf-8") as f:
        items = [(n, r["file"], r["say_this_tamil"]) for n, r in enumerate(csv.DictReader(f), 1)
                 if r["kind"] == "letter" and len(r["say_this_tamil"]) <= 3]
    for e in args.extra:
        path, letter = e.split("=", 1)
        items.append((0, path, letter))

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
    if not recognisers:
        print("no recogniser could be loaded")
        return 1

    names = [n for n, _ in recognisers]
    out = [["row", "file", "letter"] + names + ["flag"]]
    flagged = 0
    for n, path, letter in items:
        wav = load(path)
        heard = [clean(fn(wav)) for _, fn in recognisers]
        ok = any(h == letter for h in heard)
        longer = all(len(h) > len(letter) + 1 for h in heard)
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
