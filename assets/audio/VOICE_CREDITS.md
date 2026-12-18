# Voice credits

The Tamil clips in `letters/`, `words/`, `phrases/`, `kutti/` and `rhymes/` were made with
"Jaya", a Tamil female voice of Indic Parler-TTS by AI4Bharat, IIT Madras
(huggingface.co/ai4bharat/indic-parler-tts, revision recorded in
`tool/voice/model_revision.txt`).

The model is released under the Apache License 2.0
(https://www.apache.org/licenses/LICENSE-2.0), which allows commercial use with this notice.

Changes: each clip was synthesised from the app's own Tamil text with a written description of
the speaking style (tool/voice/parler_synth.py). Single letters were spoken three times and the
middle-length take kept; takes of an odd length were spoken again. Each clip was then trimmed and
evened in loudness (tool/voice/make_clips.py).

The app shows this credit in the grown-up area under About.
