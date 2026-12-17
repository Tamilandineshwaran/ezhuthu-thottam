"""Speaks every line of tool/audio_manifest.csv with the IIT Madras Tamil voice.

Voice: the Tamil female FastSpeech2 + HiFi-GAN model from IIT Madras's
Fastspeech2_HS project (https://github.com/smtiitm/Fastspeech2_HS), which its
README releases under CC BY 4.0. The workflow downloads it from the same
project's Hugging Face copy (smtiitm/Fastspeech2_HS, licence cc-by-4.0). See assets/audio/VOICE_CREDITS.md.

The Voice clips workflow checks that project out, then runs, from inside it:
  python /path/to/repo/tool/voice/iitm_synth.py \
      --manifest /path/to/repo/tool/audio_manifest.csv --out /tmp/raw

It writes one 22.05 kHz WAV per manifest row, named <row number>.wav (rows
counted from 1), for make_clips.py --raw-dir to trim, level and encode.
"""

import argparse
import csv
import os
import sys
import traceback

# How slowly each kind is spoken (FastSpeech2 alpha: >1 is slower).
ALPHA = {
    "letter": 1.3,
    "word": 1.15,
    "game": 1.15,
    "kutti": 1.0,
    "sung": 1.35,
}


def load_vocoder(here, device):
    """The project's HiFi-GAN vocoder for Dravidian languages (Tamil's family)."""
    import json

    import torch
    from env import AttrDict
    from models import Generator

    folder = os.path.join(here, "vocoder", "female", "dravidian", "hifigan")
    with open(os.path.join(folder, "config.json")) as f:
        h = AttrDict(json.load(f))
    gen = Generator(h).to(device)
    state = torch.load(os.path.join(folder, "generator"), map_location=device)
    gen.load_state_dict(state["generator"])
    gen.eval()
    gen.remove_weight_norm()
    return gen


def teach_single_letters(pre, words, rows):
    """The project's word parser can't read a one-letter word it hasn't seen
    (such as ங or ஔ), so work out its sounds from a two-letter form it can
    read: ஙெ for ங (then e becomes a), and கௌ for ஔ (then k is dropped)."""
    pre.preprocess("அ", "tamil", "female", words)  # loads the word list
    known = words["tamil"]
    for row in rows:
        text = row["say_this_tamil"]
        if len(text) != 1 or text in known:
            continue
        if text == "ஔ":
            probe, fix = "கௌ", lambda v: v[1:] if v.startswith("k") else None
        else:
            probe, fix = text + "\u0bc6", lambda v: v[:-1] + "a" if v.endswith("e") else None
        pre.preprocess(probe, "tamil", "female", words)
        got = known.get(probe)
        sounds = fix(got) if got else None
        print(f"taught {text}: {probe} -> {got!r} gives {sounds!r}", flush=True)
        if sounds:
            known[text] = sounds


def load_model(here, device):
    """The project's Tamil female FastSpeech2 model, as its inference.py loads it."""
    import yaml
    from espnet2.bin.tts_inference import Text2Speech

    folder = os.path.join(here, "tamil", "female", "model")
    config = os.path.join(folder, "config.yaml")
    with open(config) as f:
        conf = yaml.safe_load(f)
    for key, name in (("normalize_conf", "feats_stats.npz"),
                      ("pitch_normalize_conf", "pitch_stats.npz"),
                      ("energy_normalize_conf", "energy_stats.npz")):
        conf[key]["stats_file"] = os.path.join(folder, name)
    with open(config, "w") as f:
        yaml.dump(conf, f)
    return Text2Speech(train_config=config,
                       model_file=os.path.join(folder, "model.pth"),
                       device=device)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--manifest", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--limit", type=int, default=0)
    args = ap.parse_args()

    here = os.getcwd()
    sys.path.insert(0, here)
    sys.path.insert(0, os.path.join(here, "hifigan"))

    import numpy as np
    import torch
    from scipy.io.wavfile import write

    from meldataset import MAX_WAV_VALUE as max_wav
    from text_preprocess_for_inference import TTSDurAlignPreprocessor

    device = "cpu"
    vocoder = load_vocoder(here, device)
    model = load_model(here, device)
    pre = TTSDurAlignPreprocessor()

    with open(args.manifest, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if args.limit:
        rows = rows[: args.limit]
    os.makedirs(args.out, exist_ok=True)

    words = {}  # the project's word-to-phones lists, filled on first use
    try:
        teach_single_letters(pre, words, rows)
    except Exception:
        traceback.print_exc()
    failed = []
    for n, row in enumerate(rows, 1):
        text = row["say_this_tamil"]
        try:
            phones, _ = pre.preprocess(text, "tamil", "female", words)
            phones = " ".join(phones)
            if not phones.strip():
                raise ValueError("the parser gave no sounds")
            if n <= 8 or n % 40 == 0:
                print(f"row {n}: {text} -> {phones}", flush=True)
            with torch.inference_mode():
                out = model(phones, decode_conf={"alpha": ALPHA[row["kind"]]})
                mel = out["feat_gen_denorm"].T.unsqueeze(0) * 2.3262
                wav = vocoder(mel).squeeze() * max_wav
            audio = wav.cpu().numpy().astype("int16")
            write(os.path.join(args.out, f"{n}.wav"), 22050, audio)
        except Exception:
            failed.append((n, row["file"], text))
            traceback.print_exc()
        if n % 25 == 0:
            print(f"{n}/{len(rows)} lines spoken", flush=True)

    print(f"{len(rows) - len(failed)} spoken, {len(failed)} failed")
    for n, path, text in failed:
        print(f"FAILED row {n}: {path} {text}")
    # A few lines the parser can't read keep their old clip; many means the
    # setup is wrong.
    return 1 if len(failed) > len(rows) // 20 else 0


if __name__ == "__main__":
    sys.exit(main())
