"""Speaks lines of tool/audio_manifest.csv with AI4Bharat's Indic Parler-TTS.

Voice: ai4bharat/indic-parler-tts on Hugging Face (licence Apache-2.0), using
"Jaya", the speaker its model card recommends for Tamil. The model is gated
(access is approved automatically), so the Voice clips workflow passes the
repo owner's read token as HF_TOKEN. See assets/audio/VOICE_CREDITS.md.

Parler-TTS is told how to speak with a written description. The descriptions
below aim for a warm, clear, unhurried voice a small child can follow. A single
letter is spoken once. The model sometimes clips or drifts on a one-character
line, so a letter take is spoken again (up to LETTER_TRIES times) until it is
one sound of a sensible length; the best take is kept. (Asking for the letter
three times and cutting out one take left two or three repeats in many clips,
because the takes often ran together without a clear pause.) Any other line
far from its expected length is spoken again (up to three times).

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
LETTER_TRIES = 8          # retakes for a single letter until it is one clean sound
LETTER_SECONDS = (0.3, 0.95, 0.6)  # shortest, longest, ideal letter length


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


def bursts(wav, rate):
    """How many separate loud stretches (syllable nuclei) a clip has.

    One letter said once has one; a letter said twice or three times has two
    or three, even when the takes run together with no silent gap between.
    """
    import numpy as np
    hop = rate // 100
    e = np.array([np.sqrt((wav[i:i + hop] ** 2).mean()) for i in range(0, len(wav) - hop, hop)])
    if e.size == 0 or e.max() <= 0:
        return 0
    top = e.max()
    # Stretches split by 60 ms of quiet; a repeat is a stretch at least 0.1 s
    # long and at least 40% as loud as the loudest (a consonant's burst or a
    # breath is shorter or quieter).
    on = np.where(e > max(top * 0.08, 1e-3))[0]
    parts, start, last = 0, None, None
    for f in list(on) + [None]:
        if f is not None and start is not None and f - last <= 6:
            last = f
            continue
        if start is not None and last - start >= 10 and e[start:last + 1].max() >= 0.4 * top:
            parts += 1
        start = last = f
    smooth = np.convolve(e, np.ones(5) / 5, "same")
    peak, count, high = smooth.max(), 0, False
    for v in smooth:
        if not high and v > 0.5 * peak:
            count, high = count + 1, True
        elif high and v < 0.25 * peak:
            high = False
    return max(count, parts)


def letter_score(wav, rate):
    """Lower is better: 0 for one burst inside the length window."""
    import numpy as np
    lo, hi, ideal = LETTER_SECONDS
    secs = len(wav) / rate
    n = bursts(wav, rate)
    off = abs(np.log(max(secs, 0.05) / ideal))
    good = n == 1 and lo <= secs <= hi
    return (0 if good else 1, abs(n - 1), off), good


# A one-letter line can be misread (ஒ came out as "oda"), so a retake tries
# the letter alone, with a full stop, with an exclamation and with a comma.
VARIANT_PROMPTS = ["{t}", "{t}.", "{t}!", "{t},"]
VARIANT_SEEDS = [0, 1, 2]


def speak_variants(args, todo, model, tok, desc_tok, src_rate):
    import numpy as np
    import soundfile as sf
    import torch
    from scipy.signal import resample_poly
    g = np.gcd(src_rate, RATE)
    for n, row in todo:
        text, kind = row["say_this_tamil"], row["kind"]
        d = desc_tok(DESCRIPTION[kind].replace("Jaya", args.speaker, 1) + QUALITY, return_tensors="pt")
        k = 0
        for form in VARIANT_PROMPTS:
            p = tok(form.format(t=text), return_tensors="pt")
            for seed in VARIANT_SEEDS:
                k += 1
                torch.manual_seed(n + 1000 * seed + 7)
                with torch.inference_mode():
                    audio = model.generate(
                        input_ids=d.input_ids, attention_mask=d.attention_mask,
                        prompt_input_ids=p.input_ids, prompt_attention_mask=p.attention_mask,
                    )
                raw = np.atleast_1d(audio.cpu().numpy().squeeze()).astype(np.float32)
                cut = trim(raw, src_rate)
                wav = resample_poly(cut, RATE // g, src_rate // g).astype(np.float32)
                sf.write(os.path.join(args.out, f"{n}_{k}.wav"), wav, RATE, subtype="PCM_16")
                print(f"row {n} take {k} prompt {form.format(t=text)!r} seed {seed}: "
                      f"{len(wav) / RATE:.2f}s bursts {bursts(wav, RATE)}", flush=True)
    return 0


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--out", required=True)
    ap.add_argument("--speaker", default="Jaya", help="Jaya or Kavitha, the Tamil speakers")
    ap.add_argument("--rows", default="", help="only these row numbers, comma separated")
    ap.add_argument("--kind", default="", help="only rows of this kind, e.g. letter")
    ap.add_argument("--variants", action="store_true",
                    help="for each row, write several takes (different wording and seed) as"
                         " <row>_<k>.wav to listen to and pick from")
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
        if (not wanted or n in wanted) and (not args.kind or row["kind"] == args.kind)
    ]
    todo = [x for i, x in enumerate(todo) if i % args.shards == args.shard]

    torch.set_num_threads(os.cpu_count() or 2)
    model = ParlerTTSForConditionalGeneration.from_pretrained(MODEL).eval()
    tok = AutoTokenizer.from_pretrained(MODEL)
    desc_tok = AutoTokenizer.from_pretrained(model.config.text_encoder._name_or_path)
    src_rate = model.config.sampling_rate
    print(f"model rate {src_rate} Hz, {len(todo)} lines to speak", flush=True)

    os.makedirs(args.out, exist_ok=True)
    if args.variants:
        return speak_variants(args, todo, model, tok, desc_tok, src_rate)
    failed = 0
    for i, (n, row) in enumerate(todo, 1):
        text = row["say_this_tamil"]
        kind = row["kind"]
        letter = kind == "letter" and len(text) <= 3
        prompt = f"{text}." if letter else text
        want = expected_seconds(text)
        try:
            d = desc_tok(DESCRIPTION[kind].replace("Jaya", args.speaker, 1) + QUALITY, return_tensors="pt")
            p = tok(prompt, return_tensors="pt")
            best = None
            for t in range(LETTER_TRIES if letter else TRIES):
                torch.manual_seed(n + 100000 * t)  # same line, same take
                with torch.inference_mode():
                    audio = model.generate(
                        input_ids=d.input_ids, attention_mask=d.attention_mask,
                        prompt_input_ids=p.input_ids, prompt_attention_mask=p.attention_mask,
                    )
                raw = np.atleast_1d(audio.cpu().numpy().squeeze()).astype(np.float32)
                if raw.size < src_rate // 10:  # nothing or a click: speak again
                    continue
                cut = trim(raw, src_rate)
                secs = len(cut) / src_rate
                if letter:
                    off, done = letter_score(cut, src_rate)
                else:
                    off = abs(np.log(max(secs, 0.05) / want))
                    done = 0.5 * want <= secs <= 2.0 * want
                if best is None or off < best[0]:
                    best = (off, cut, t)
                if done:
                    break
            if best is None:
                raise RuntimeError("empty audio")
            wav = best[1]
            if src_rate != RATE:
                g = np.gcd(src_rate, RATE)
                wav = resample_poly(wav, RATE // g, src_rate // g).astype(np.float32)
            sf.write(os.path.join(args.out, f"{n}.wav"), wav, RATE, subtype="PCM_16")
            note = f" bursts {bursts(wav, RATE)}" if letter else ""
            print(f"{i}/{len(todo)} row {n} {kind} {len(wav) / RATE:.2f}s take {best[2] + 1}{note} {text}", flush=True)
        except Exception:
            failed += 1
            print(f"row {n} failed: {text}", flush=True)
            traceback.print_exc()

    print(f"{len(todo) - failed} spoken, {failed} failed")
    return 1 if failed > max(1, len(todo) // 20) else 0


if __name__ == "__main__":
    sys.exit(main())
