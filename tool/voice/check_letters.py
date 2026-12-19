"""Checks that every single-letter clip says its letter once.

Decodes each clip in assets/audio/letters with ffmpeg and counts its loud
stretches (the same test parler_synth.py uses while speaking). A letter said
two or three times shows two or three. Prints every clip that looks wrong and
exits 1 if any do.

  python tool/voice/check_letters.py [repo folder]
"""

import csv
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from parler_synth import LETTER_SECONDS, bursts  # noqa: E402

RATE = 22050


def load(path):
    import numpy as np
    pcm = subprocess.run(
        ["ffmpeg", "-v", "quiet", "-i", path, "-f", "s16le", "-ac", "1", "-ar", str(RATE), "-"],
        check=True, capture_output=True,
    ).stdout
    return np.frombuffer(pcm, dtype=np.int16).astype(np.float32) / 32768


def main():
    root = sys.argv[1] if len(sys.argv) > 1 else "."
    lo, hi, _ = LETTER_SECONDS
    bad = []
    with open(os.path.join(root, "tool/audio_manifest.csv"), newline="", encoding="utf-8") as f:
        # Single letters only (the aytham row is the two-word name of the letter).
        files = [os.path.join(root, r["file"]) for r in csv.DictReader(f)
                 if r["kind"] == "letter" and len(r["say_this_tamil"]) <= 3]
    for path in files:
        wav = load(path)
        # The clip carries 0.06 s of lead-in and 0.12 s of padding from make_clips.py.
        speech = len(wav) / RATE - 0.18
        n = bursts(wav, RATE)
        if n != 1 or not (lo - 0.05 <= speech <= hi + 0.1):
            bad.append((os.path.basename(path), n, speech))
    for name, n, speech in bad:
        print(f"{name}: {n} loud parts, {speech:.2f} s of speech")
    print(f"{len(files)} letter clips, {len(bad)} look wrong")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
