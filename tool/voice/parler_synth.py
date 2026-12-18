"""Speaks lines of tool/audio_manifest.csv with AI4Bharat's Indic Parler-TTS.

Voice: ai4bharat/indic-parler-tts on Hugging Face (licence Apache-2.0), using
"Jaya", the speaker its model card recommends for Tamil. The model is gated
(access is approved automatically), so the Voice clips workflow passes the
repo owner's read token as HF_TOKEN. See assets/audio/VOICE_CREDITS.md.

Parler-TTS is told how to speak with a written description. The descriptions
below aim for a warm, clear, unhurried voice a small child can follow.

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
DESCRIPTION = {
    "letter": "Jaya speaks very slowly in a cheerful, warm and very expressive"
              " voice, like a happy storyteller saying one letter to a small child.",
    "word": "Jaya speaks very slowly in a cheerful, warm and very expressive"
            " voice, like a happy storyteller reading a word to a small child.",
    "game": "Jaya speaks very slowly in a cheerful, warm and very expressive"
            " voice, like a happy storyteller reading a word to a small child.",
    "kutti": "Jaya speaks slowly in a bright, cheerful and very expressive voice,"
             " like a happy storyteller telling a story to a small child.",
    "sung": "Jaya speaks slowly in a sing-song, cheerful and very expressive"
            " voice, like a happy storyteller reciting a children's rhyme with a"
            " gentle rhythm.",
}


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
        try:
            torch.manual_seed(n)  # same line, same take
            d = desc_tok(DESCRIPTION[kind].replace("Jaya", args.speaker, 1) + QUALITY, return_tensors="pt")
            p = tok(text, return_tensors="pt")
            with torch.inference_mode():
                audio = model.generate(
                    input_ids=d.input_ids, attention_mask=d.attention_mask,
                    prompt_input_ids=p.input_ids, prompt_attention_mask=p.attention_mask,
                )
            wav = audio.cpu().numpy().squeeze().astype(np.float32)
            if wav.size == 0:
                raise RuntimeError("empty audio")
            if src_rate != RATE:
                g = np.gcd(src_rate, RATE)
                wav = resample_poly(wav, RATE // g, src_rate // g).astype(np.float32)
            sf.write(os.path.join(args.out, f"{n}.wav"), wav, RATE, subtype="PCM_16")
            print(f"{i}/{len(todo)} row {n} {kind} {len(wav) / RATE:.2f}s {text}", flush=True)
        except Exception:
            failed += 1
            print(f"row {n} failed: {text}", flush=True)
            traceback.print_exc()

    print(f"{len(todo) - failed} spoken, {failed} failed")
    return 1 if failed > max(1, len(todo) // 20) else 0


if __name__ == "__main__":
    sys.exit(main())
