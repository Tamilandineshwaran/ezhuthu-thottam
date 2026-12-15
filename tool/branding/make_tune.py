"""Writes assets/audio/sfx/tune.wav: a soft 8-second music-box loop that plays
under Kutti's singing. Made from sine waves, so there is no licence to track.
Run: python3 tool/branding/make_tune.py
"""
import math
import struct
import sys
import wave

RATE = 16000
BEAT = 0.5  # seconds
# A gentle pentatonic tune (C D E G A), two bars of eight beats, as MIDI notes.
MELODY = [72, 74, 76, 79, 76, 74, 72, 74,
          76, 79, 81, 79, 76, 74, 72, 0]
BASS = [48, 0, 55, 0, 52, 0, 55, 0, 48, 0, 55, 0, 53, 0, 55, 0]


def freq(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def tone(n, length, volume):
    out = [0.0] * int(RATE * length)
    if n == 0:
        return out
    f = freq(n)
    for i in range(len(out)):
        t = i / RATE
        env = math.exp(-t * 4.0) * min(1.0, t * 200)
        out[i] = volume * env * (math.sin(2 * math.pi * f * t)
                                 + 0.3 * math.sin(4 * math.pi * f * t))
    return out


def main(path):
    total = int(RATE * BEAT * len(MELODY))
    mix = [0.0] * total
    for k, (m, b) in enumerate(zip(MELODY, BASS)):
        start = int(RATE * BEAT * k)
        for part, vol in ((tone(m, BEAT * 1.6, 0.35), 1), (tone(b, BEAT * 2, 0.25), 1)):
            for i, v in enumerate(part):
                j = (start + i) % total  # wrap the tail so the loop is seamless
                mix[j] += v
    peak = max(abs(v) for v in mix) or 1
    with wave.open(path, 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b''.join(struct.pack('<h', int(v / peak * 0.8 * 32767)) for v in mix))


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else 'assets/audio/sfx/tune.wav')
