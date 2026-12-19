"""Makes the bundled Tamil voice clips listed in tool/audio_manifest.csv.

The clips are spoken by the IIT Madras Tamil female voice (CC BY 4.0), made
by iitm_synth.py into a folder of WAVs. The older Piper "Rasa female" voice
(CC BY 4.0) still works with --model. See assets/audio/VOICE_CREDITS.md.

Run from the repo root (the Voice clips workflow does this):
  python tool/voice/make_clips.py --raw-dir /tmp/raw
  python tool/voice/make_clips.py --model ta_IN-rasa_female-medium.onnx

Then ffmpeg trims silence, evens the loudness (peak at -1.5 dB), raises the pitch for Kutti, and
saves mono Ogg Vorbis at 22.05 kHz.
"""

import argparse
import csv
import os
import subprocess
import sys
import tempfile
import wave

# How slowly each kind is spoken (Piper length_scale: >1 is slower) and how
# much its pitch is raised afterwards (1.0 keeps it).
STYLE = {
    "letter": (1.35, 1.0),
    "word": (1.2, 1.0),
    "game": (1.2, 1.0),
    "kutti": (1.05, 1.12),
    "sung": (1.4, 1.0),
}

# Clips outside these lengths (seconds) are listed as suspect in the report.
LIMITS = {
    "letter": (0.2, 3.0),
    "word": (0.3, 3.5),
    "game": (0.3, 3.5),
    "kutti": (0.3, 9.0),
    "sung": (0.6, 7.0),
}


def load_voice(model):
    from piper import PiperVoice

    return PiperVoice.load(model)


def synth(voice, text, length_scale, path):
    with wave.open(path, "wb") as wav:
        try:
            from piper import SynthesisConfig

            voice.synthesize_wav(
                text, wav, syn_config=SynthesisConfig(length_scale=length_scale)
            )
        except ImportError:
            voice.synthesize(text, wav, length_scale=length_scale)


def run_ffmpeg(src, dst, chain, *codec):
    subprocess.run(
        ["ffmpeg", "-loglevel", "error", "-y", "-i", src, "-af", ",".join(chain),
         "-ac", "1", "-ar", "22050", *codec, dst],
        check=True,
    )


def peak_db(path):
    out = subprocess.run(
        ["ffmpeg", "-nostats", "-i", path, "-af", "volumedetect", "-f", "null", "-"],
        check=True, capture_output=True, text=True,
    ).stderr
    for line in out.splitlines():
        if "max_volume:" in line:
            return float(line.split("max_volume:")[1].split()[0])
    return 0.0


def rms_db(path):
    out = subprocess.run(
        ["ffmpeg", "-nostats", "-i", path, "-af", "astats=measure_perchannel=none", "-f", "null", "-"],
        check=True, capture_output=True, text=True,
    ).stderr
    for line in out.splitlines():
        if "RMS level dB:" in line:
            try:
                return float(line.split("RMS level dB:")[1].split()[0])
            except ValueError:
                pass
    return None


def encode(src, dst, pitch):
    trim = (
        "silenceremove=start_periods=1:start_threshold=-50dB,"
        "areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse"
    )
    chain = [trim]
    if pitch != 1.0:
        chain.append(
            f"asetrate=22050*{pitch},aresample=22050,atempo={1 / pitch:.4f}"
        )
    chain.append("aresample=22050")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    mid = dst + ".wav"
    run_ffmpeg(src, mid, chain)
    # Bring every clip to the same average loudness (-20 dB RMS over the
    # trimmed speech), so all clips sound as loud as each other, without
    # letting the loudest point go above -1.5 dB (loudnorm can't measure clips
    # this short).
    peak_gain = -1.5 - peak_db(mid)
    rms = rms_db(mid)
    gain = peak_gain if rms is None else min(-20.0 - rms, peak_gain)
    run_ffmpeg(mid, dst,
               [f"volume={gain:.2f}dB", "adelay=60:all=1", "apad=pad_dur=0.12"],
               "-c:a", "libvorbis", "-q:a", "2")
    os.remove(mid)


def duration(path):
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", path],
        check=True, capture_output=True, text=True,
    ).stdout.strip()
    return float(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--model", help="a Piper voice, to speak with Piper")
    ap.add_argument("--raw-dir", help="WAVs from iitm_synth.py or parler_synth.py, by row number")
    ap.add_argument("--keep-pitch", action="store_true",
                    help="don't raise Kutti's pitch (for voices told how to sound)")
    ap.add_argument("--manifest", default="tool/audio_manifest.csv")
    ap.add_argument("--report", default="tool/voice/report.csv")
    ap.add_argument("--kind", default="",
                    help="remake only rows of this kind (e.g. letter); other clips and"
                         " their report rows stay as they are")
    ap.add_argument("--rows", default="",
                    help="remake only these row numbers, comma separated; other clips"
                         " and their report rows stay as they are")
    args = ap.parse_args()
    only = {int(x) for x in args.rows.split(",") if x.strip()}

    with open(args.manifest, newline="", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    if bool(args.model) == bool(args.raw_dir):
        ap.error("give one of --model or --raw-dir")
    voice = load_voice(args.model) if args.model else None

    report = [("file", "kind", "seconds", "bytes", "suspect")]
    suspect = 0
    missing = []
    with tempfile.TemporaryDirectory() as tmp:
        for n, row in enumerate(rows, 1):
            kind = row["kind"]
            if args.kind and kind != args.kind:
                continue
            if only and n not in only:
                continue
            text = row["say_this_tamil"]
            speed, pitch = STYLE[kind]
            if args.keep_pitch:
                pitch = 1.0
            if voice:
                raw = os.path.join(tmp, "raw.wav")
                synth(voice, text, speed, raw)
            else:
                raw = os.path.join(args.raw_dir, f"{n}.wav")
                if not os.path.exists(raw):
                    # A word-game word with no clip is read by the phone's voice;
                    # any other line must have one, so the run fails below.
                    missing.append((n, kind, text))
                    print(f"row {n} has no recording: {text}", flush=True)
                    continue
            encode(raw, row["file"], pitch)
            secs = duration(row["file"])
            lo, hi = LIMITS[kind]
            bad = not (lo <= secs <= hi)
            suspect += bad
            report.append(
                (row["file"], kind, f"{secs:.2f}", os.path.getsize(row["file"]),
                 "yes" if bad else "")
            )
            if n % 50 == 0:
                print(f"{n}/{len(rows)} clips", flush=True)

    if (args.kind or only) and os.path.exists(args.report):
        # Keep the other rows from the last full run, in manifest order.
        with open(args.report, newline="", encoding="utf-8") as f:
            old = {r[0]: r for r in list(csv.reader(f))[1:]}
        new = {r[0]: r for r in report[1:]}
        merged = [new.get(row["file"]) or old.get(row["file"]) for row in rows]
        report = report[:1] + [r for r in merged if r]
    with open(args.report, "w", newline="", encoding="utf-8") as f:
        csv.writer(f).writerows(report)
    total = sum(int(r[3]) for r in report[1:])
    print(f"{len(report) - 1} clips, {total / 1e6:.2f} MB, {suspect} suspect lengths, "
          f"{len(missing)} rows with no recording")
    must_have = [m for m in missing if m[1] != "game"]
    if must_have:
        print(f"{len(must_have)} letter, word, Kutti or rhyme rows have no recording")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
