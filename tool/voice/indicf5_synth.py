"""Speaks lines of tool/audio_manifest.csv with AI4Bharat's IndicF5.

Voice: ai4bharat/IndicF5 on Hugging Face (licence MIT). The model is gated, so
the Voice clips workflow passes the repo owner's read token as HF_TOKEN, and
the owner must accept the model's conditions on Hugging Face first.

IndicF5 speaks in the voice of a short reference recording. The recording
lives in tool/voice/reference/: speaker.wav (6 to 10 seconds, mono) and
speaker.txt (exactly the words spoken in it). The model's terms allow only
voices whose owner has given permission, and the speaker has agreed to their
voice being used in this app. See assets/audio/VOICE_CREDITS.md.

  python tool/voice/indicf5_synth.py --out /tmp/raw [--rows 1,62,...] \
      [--shard 0 --shards 8]

It writes one WAV per manifest row, named <row number>.wav (rows counted from
1), resampled to 22.05 kHz for make_clips.py --raw-dir.
"""

import argparse
import csv
import os
import sys
import traceback

MODEL = "ai4bharat/IndicF5"
MODEL_RATE = 24000
RATE = 22050
# IndicF5 guesses a line's length from its number of characters, which gives
# a single letter about a tenth of a second. Short lines get at least this.
MIN_SECONDS = 1.1
REFERENCE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "reference")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--out", required=True)
    ap.add_argument("--ref-audio", default=os.path.join(REFERENCE, "speaker.wav"))
    ap.add_argument("--ref-text", default=os.path.join(REFERENCE, "speaker.txt"))
    ap.add_argument("--speaker", default="", help="ignored; kept so the workflow can call every voice alike")
    ap.add_argument("--steps", type=int, default=16,
                    help="sampling steps; 16 takes half the time of the model's 32")
    ap.add_argument("--rows", default="", help="only these row numbers, comma separated")
    ap.add_argument("--shard", type=int, default=0)
    ap.add_argument("--shards", type=int, default=1)
    args = ap.parse_args()

    import numpy as np
    import soundfile as sf
    import torch
    from scipy.signal import resample_poly
    from transformers import AutoModel

    with open(args.ref_text, encoding="utf-8") as f:
        ref_text = " ".join(f.read().split())
    if not ref_text or not os.path.exists(args.ref_audio):
        print("The reference recording or its words are missing", file=sys.stderr)
        return 1

    with open(args.manifest, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    wanted = {int(x) for x in args.rows.split(",") if x.strip()}
    todo = [
        (n, row) for n, row in enumerate(rows, 1)
        if (not wanted or n in wanted) and (n - 1) % args.shards == args.shard
    ]

    torch.set_num_threads(os.cpu_count() or 2)
    model = AutoModel.from_pretrained(MODEL, trust_remote_code=True)

    # The model's own call takes no length or step count, so they are set
    # where it hands each line to F5-TTS's sampler.
    import f5_tts.infer.utils_infer as ui
    sample = ui.infer_batch_process
    calls = {"n": 0}

    def sample_with_length(ref_audio, ref_text, batches, *a, **kw):
        calls["n"] += 1
        audio, sr = ref_audio
        ref_seconds = audio.shape[-1] / sr
        guess = ref_seconds / len(ref_text.encode("utf-8")) * len("".join(batches).encode("utf-8"))
        if guess < MIN_SECONDS:
            kw["fix_duration"] = ref_seconds + MIN_SECONDS
        kw["nfe_step"] = args.steps
        return sample(ref_audio, ref_text, batches, *a, **kw)

    ui.infer_batch_process = sample_with_length
    print(f"{len(todo)} lines to speak", flush=True)

    os.makedirs(args.out, exist_ok=True)
    failed = 0
    for i, (n, row) in enumerate(todo, 1):
        text = row["say_this_tamil"]
        kind = row["kind"]
        try:
            torch.manual_seed(n)  # same line, same take
            with torch.inference_mode():
                audio = model(text, ref_audio_path=args.ref_audio, ref_text=ref_text)
            wav = np.asarray(audio)
            if wav.dtype == np.int16:
                wav = wav.astype(np.float32) / 32768.0
            wav = wav.astype(np.float32).squeeze()
            if wav.size == 0:
                raise RuntimeError("empty audio")
            g = np.gcd(MODEL_RATE, RATE)
            wav = resample_poly(wav, RATE // g, MODEL_RATE // g).astype(np.float32)
            sf.write(os.path.join(args.out, f"{n}.wav"), wav, RATE, subtype="PCM_16")
            print(f"{i}/{len(todo)} row {n} {kind} {len(wav) / RATE:.2f}s {text}", flush=True)
            if i == 1 and calls["n"] == 0:
                print("warning: short lines are not lengthened, the model bypassed F5-TTS's sampler", flush=True)
        except Exception:
            failed += 1
            print(f"row {n} failed: {text}", flush=True)
            traceback.print_exc()

    print(f"{len(todo) - failed} spoken, {failed} failed")
    return 1 if failed > max(1, len(todo) // 20) else 0


if __name__ == "__main__":
    sys.exit(main())
