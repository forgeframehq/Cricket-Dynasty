# Trailer kit

Makes a store / YouTube trailer straight from the game, with no screen recorder and no paid tools.

```bash
tools/trailer/capture.sh /tmp/trailer "Gujarat Gladiators"      # ~8 min: plays dev/trailer.gd, records raw.avi + cues.json
python3 tools/trailer/make_trailer.py --plan tools/trailer/cricket_boss_plan.json \
    --rec /tmp/trailer --out /tmp/trailer/CricketBoss_Trailer.mp4  # ~2 min: voice, cuts, captions, music, mix
```

## How it works

1. **Capture.** `dev/trailer.gd` drives the game like a player (new career, auction, a match, DRS, awards) and marks
   each shot by frame number. Godot's Movie Maker (`--write-movie --fixed-fps 30`) renders every frame, so the
   footage is smooth even on a slow machine with no GPU. The lookalike star names are switched off during the
   capture (and a few famous surnames swapped), so everything on screen is made up: safe for a store video.
2. **Plan.** `cricket_boss_plan.json` lists the sections: voice line, caption, and which shots for how long. Edit
   lines or swap shots there; a section stretches if its line runs longer than its shots.
3. **Voice.** By default each line is spoken by **Kokoro** (open model, Apache-2.0, commercial use allowed; British
   male voice `bm_george`). Setup: `pip install kokoro-onnx soundfile scipy`, model files from
   github.com/thewh1teagle/kokoro-onnx releases (`model-files-v1.0`: `kokoro-v1.0.onnx`, `voices-v1.0.bin`) into
   `/tmp/kok` or `KOKORO_DIR`. Other voices: `bm_fable`, `bm_lewis`, `bm_daniel`, `am_michael`, `am_fenrir`, `af_heart`.
   To use better takes, put `s01.wav` ... `s10.wav` (section numbers, the studio card is `s00`) in a folder and pass
   `--vo-dir`. Those can come from VoiceStudio (below), a real person, anything.
4. **Music.** By default an original drum/bass/pad bed is made in code (nothing to licence). `--music song.mp3`
   uses any track instead (looped or trimmed, ducked under the voice). The mix is levelled to -14 LUFS for YouTube.

## Free tools that fit (from Sudhi's list of open-source apps, 2026-12-21)

- **VoiceStudio** (github.com/debpalash/VoiceStudio): a free, local ElevenLabs. Runs on your own PC (Windows/Mac/
  Linux, also Android), voice design from a text description, cloning, dubbing. The app is AGPL-3.0, so using it
  for our trailers is fine. **But the model weights have their own licences:** the default *OmniVoice* weights are
  CC-BY-NC (non-commercial), so do not use them for anything we sell or advertise. In its Model Manager, pick a
  model marked for commercial use (Kokoro is Apache-2.0). Never clone a real person's voice (no commentator
  soundalikes) unless that person agreed in writing.
- **Cap** (cap.so, github.com/CapSoftware/Cap): a free Loom. Good for recording the game on a PC with your own
  voice or face cam, or for YouTuber walkthroughs. Not needed for this kit, which records inside Godot.
- Later, once games are live: **Chatwoot** (one support inbox for player emails) and **OpenSEO** (game websites).
