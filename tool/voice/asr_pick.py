"""Picks the best take of each suspect letter by what speech recognition hears.

Reads the takes parler_synth.py --variants wrote (<row>_<k>.wav), transcribes
each and the letter's current clip with asr_check.py's recognisers, and keeps a
take only when it scores better than the current clip (fewer extra or wrong
sounds), is one sound and is a sensible length. Kept takes are encoded into
the app's clip like make_clips.py does. Writes tool/voice/asr_pick.csv and an
MP3 of each new clip in voice-picks/ to listen to.

  python tool/voice/asr_pick.py --takes /tmp/takes
"""

import argparse
import csv
import glob
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import asr_check  # noqa: E402
import make_clips  # noqa: E402
from parler_synth import LETTER_SECONDS, bursts  # noqa: E402


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--takes", required=True)
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--out", default="tool/voice/asr_pick.csv")
    ap.add_argument("--mp3-dir", default="voice-picks")
    args = ap.parse_args()

    with open(args.manifest, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    recognisers = asr_check.load_recognisers()
    if not recognisers:
        print("no recogniser could be loaded")
        return 1

    def hear(path):
        wav = asr_check.load(path)
        return [asr_check.clean(fn(wav)) for _, fn in recognisers]

    takes = {}
    for path in glob.glob(os.path.join(args.takes, "*_*.wav")):
        n, k = os.path.basename(path)[:-4].split("_")
        takes.setdefault(int(n), []).append((int(k), path))

    os.makedirs(args.mp3_dir, exist_ok=True)
    lo, hi, _ = LETTER_SECONDS
    report = [["row", "letter", "old_heard", "old_score", "take", "new_heard", "new_score", "changed"]]
    changed = 0
    for n in sorted(takes):
        row = rows[n - 1]
        letter, clip = row["say_this_tamil"], row["file"]
        old_heard = hear(clip)
        old = asr_check.score(letter, old_heard)
        best = None
        for k, path in sorted(takes[n]):
            import numpy as np
            import soundfile as sf
            wav, rate = sf.read(path, dtype="float32")
            secs = len(wav) / rate
            if (np.abs(wav).max() < 0.02 or bursts(np.asarray(wav), rate) != 1
                    or not (lo - 0.08 <= secs <= hi + 0.1)):
                continue
            heard = hear(path)
            s = asr_check.score(letter, heard)
            print(n, letter, "take", k, heard, s, f"{secs:.2f}s", flush=True)
            if best is None or s < best[0]:
                best = (s, k, path, heard)
        use = best is not None and best[0] < old
        if use:
            make_clips.encode(best[2], clip, 1.0)
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", clip, "-af", "apad=pad_dur=0.3",
                            "-ac", "1", "-ar", "44100", "-b:a", "96k",
                            os.path.join(args.mp3_dir, f"{n}_{row['roman']}.mp3")], check=True)
            changed += 1
        report.append([n, letter, " / ".join(old_heard), old,
                       best[1] if best else "", " / ".join(best[3]) if best else "",
                       best[0] if best else "", "yes" if use else ""])
        print(n, letter, "old", old_heard, old, "->", (best[1], best[3], best[0]) if best else None,
              "CHANGED" if use else "kept", flush=True)
    with open(args.out, "w", newline="", encoding="utf-8") as f:
        csv.writer(f).writerows(report)
    print(f"{len(takes)} letters retaken, {changed} clips replaced")
    return 0


if __name__ == "__main__":
    sys.exit(main())
