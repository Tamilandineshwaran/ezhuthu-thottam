"""Speaks lines of tool/audio_manifest.csv with AI4Bharat's Indic Parler-TTS.

Voice: ai4bharat/indic-parler-tts on Hugging Face (licence Apache-2.0), using
"Jaya", the speaker its model card recommends for Tamil. The model is gated
(access is approved automatically), so the Voice clips workflow passes the
repo owner's read token as HF_TOKEN. See assets/audio/VOICE_CREDITS.md.

Parler-TTS is told how to speak with a written description. The descriptions
below aim for a warm, clear, unhurried voice a small child can follow. A single
letter is spoken three times and the middle-length take is kept, because the
model drifts on a one-character line; any take far from the expected length is
spoken again (up to three times) and the closest one kept.

  python tool/voice/parler_synth.py --out /tmp/raw [--rows 1,62,...] \
      [--shard 0 --shards 8]

It writes one WAV per manifest row, named <row number>.wav (rows counted from
1), resampled to 22.05 kHz for make_clips.py --raw-dir.
"""

import argparse
import csv
import os
import sys
import traceback

MODEL = "ai4bharat/indic-parler-tts"
RATE = 22050

QUALITY = (
    " The recording is of very high quality, with the speaker's voice sounding"
    " clear and very close up, and no background noise."
)
# Patterns taken from recordings the app's owner shared (Dec 18 2026): his own
# Tamil reading speaks about 0.08 s per character with short pauses of 0.2 to
# 0.6 s between phrases and a lively pitch, and a children's alphabet deck says
# each letter once, crisply, in 0.4 to 0.9 s. One steady description for words
# and lines keeps every clip sounding like the same person on the same day.
DESCRIPTION = {
    "letter": "Jaya says one Tamil letter crisply and clearly in a warm, bright"
              " and slightly expressive voice at a moderate pitch, pausing after"
              " each letter, like a teacher teaching a child the alphabet.",
    "word": "Jaya speaks at a slightly slow pace in a warm, clear, bright and"
            " slightly expressive voice at a moderate pitch, with short natural"
            " pauses, like a mother teaching her child to read.",
    "sung": "Jaya speaks at a slightly slow pace in a gentle sing-song, warm and"
            " bright voice at a moderate pitch, like a mother singing a nursery"
            " rhyme to her child.",
}
DESCRIPTION["game"] = DESCRIPTION["word"]
DESCRIPTION["kutti"] = DESCRIPTION["word"]

SECONDS_PER_CHAR = 0.08   # the owner's own reading pace
TRIES = 3                 # a take far from the expected length is spoken again


def expected_seconds(text):
    return 0.35 + SECONDS_PER_CHAR * len(text)


def voiced_runs(wav, rate):
    """Stretches of speech (start, end) in samples, split at gaps of 0.12 s."""
    import numpy as np
    hop = rate // 100
    e = np.array([np.sqrt((wav[i:i + hop] ** 2).mean()) for i in range(0, len(wav) - hop, hop)])
    if e.size == 0 or e.max() <= 0:
        return []
    on = np.where(e > max(e.max() * 0.08, 1e-3))[0]
    runs, start, last = [], None, None
    for f in on:
        if start is None:
            start = last = f
        elif f - last > 12:
            runs.append((start, last))
            start = f
        last = f
    if start is not None:
        runs.append((start, last))
    runs = [(a, b) for a, b in runs if b - a >= 6]  # drop clicks under 60 ms
    return [(max(0, a * hop - 2 * hop), min(len(wav), (b + 1) * hop + 4 * hop)) for a, b in runs]


def trim(wav, rate):
    runs = voiced_runs(wav, rate)
    if not runs:
        return wav
    return wav[runs[0][0]:runs[-1][1]]


def pick_letter(wav, rate):
    """The letter is spoken three times; keep the take nearest the middle length."""
    import numpy as np
    runs = voiced_runs(wav, rate)
    if len(runs) < 2:
        return trim(wav, rate)
    lens = [b - a for a, b in runs]
    mid = float(np.median(lens))
    a, b = min(runs, key=lambda r: abs((r[1] - r[0]) - mid))
    return wav[a:b]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--out", required=True)
    ap.add_argument("--speaker", default="Jaya", help="Jaya or Kavitha, the Tamil speakers")
    ap.add_argument("--rows", default="", help="only these row numbers, comma separated")
    ap.add_argument("--shard", type=int, default=0)
    ap.add_argument("--shards", type=int, default=1)
    args = ap.parse_args()

    import numpy as np
    import soundfile as sf
    import torch
    from parler_tts import ParlerTTSForConditionalGeneration
    from scipy.signal import resample_poly
    from transformers import AutoTokenizer

    with open(args.manifest, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    wanted = {int(x) for x in args.rows.split(",") if x.strip()}
    todo = [
        (n, row) for n, row in enumerate(rows, 1)
        if (not wanted or n in wanted) and (n - 1) % args.shards == args.shard
    ]

    torch.set_num_threads(os.cpu_count() or 2)
    model = ParlerTTSForConditionalGeneration.from_pretrained(MODEL).eval()
    tok = AutoTokenizer.from_pretrained(MODEL)
    desc_tok = AutoTokenizer.from_pretrained(model.config.text_encoder._name_or_path)
    src_rate = model.config.sampling_rate
    print(f"model rate {src_rate} Hz, {len(todo)} lines to speak", flush=True)

    os.makedirs(args.out, exist_ok=True)
    failed = 0
    for i, (n, row) in enumerate(todo, 1):
        text = row["say_this_tamil"]
        kind = row["kind"]
        letter = kind == "letter" and len(text) <= 3
        prompt = f"{text}. {text}. {text}." if letter else text
        want = 0.75 if letter else expected_seconds(text)
        try:
            d = desc_tok(DESCRIPTION[kind].replace("Jaya", args.speaker, 1) + QUALITY, return_tensors="pt")
            p = tok(prompt, return_tensors="pt")
            best = None
            for t in range(TRIES):
                torch.manual_seed(n + 100000 * t)  # same line, same take
                with torch.inference_mode():
                    audio = model.generate(
                        input_ids=d.input_ids, attention_mask=d.attention_mask,
                        prompt_input_ids=p.input_ids, prompt_attention_mask=p.attention_mask,
                    )
                raw = np.atleast_1d(audio.cpu().numpy().squeeze()).astype(np.float32)
                if raw.size < src_rate // 10:  # nothing or a click: speak again
                    continue
                cut = pick_letter(raw, src_rate) if letter else trim(raw, src_rate)
                secs = len(cut) / src_rate
                off = abs(np.log(max(secs, 0.05) / want))
                if best is None or off < best[0]:
                    best = (off, cut, t)
                if 0.5 * want <= secs <= 2.0 * want:
                    break
            if best is None:
                raise RuntimeError("empty audio")
            wav = best[1]
            if src_rate != RATE:
                g = np.gcd(src_rate, RATE)
                wav = resample_poly(wav, RATE // g, src_rate // g).astype(np.float32)
            sf.write(os.path.join(args.out, f"{n}.wav"), wav, RATE, subtype="PCM_16")
            print(f"{i}/{len(todo)} row {n} {kind} {len(wav) / RATE:.2f}s take {best[2] + 1} {text}", flush=True)
        except Exception:
            failed += 1
            print(f"row {n} failed: {text}", flush=True)
            traceback.print_exc()

    print(f"{len(todo) - failed} spoken, {failed} failed")
    return 1 if failed > max(1, len(todo) // 20) else 0


if __name__ == "__main__":
    sys.exit(main())
