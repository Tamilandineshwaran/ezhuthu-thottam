# Voice credits

The Tamil clips in `letters/`, `words/`, `phrases/`, `kutti/` and `rhymes/` were made with
the Tamil female text-to-speech voice (FastSpeech2 with a HiFi-GAN vocoder) from the
Fastspeech2_HS project of the Speech Technologies Lab (SMT), IIT Madras
(github.com/smtiitm/Fastspeech2_HS). The model files were downloaded from the project's own
Hugging Face copy, huggingface.co/smtiitm/Fastspeech2_HS (revision recorded in
`tool/voice/model_revision.txt`).

The project's README says: "This work is licensed under a Creative Commons Attribution 4.0
International License" (CC BY 4.0, https://creativecommons.org/licenses/by/4.0/), which allows
commercial use with credit. Its Hugging Face page carries the same cc-by-4.0 licence.

Changes: each clip was synthesised from the app's own Tamil text, then trimmed, evened in
loudness, slowed for letters and rhymes, and raised in pitch for Kutti's lines
(tool/voice/iitm_synth.py and tool/voice/make_clips.py).

The app shows this credit in the grown-up area under About.
