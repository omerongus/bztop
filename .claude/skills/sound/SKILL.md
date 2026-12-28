---
name: sound
description: Make and tune the sound effects of BZTOP, which are synthesized from recipes, not recorded - new sounds, loudness, character, which event plays what. Use it whenever a sound is missing, too loud, dull or annoying, or a new weapon or event needs one - even if they only say "the cannon sounds weak".
---

# BZTOP sound

You cannot hear. You measure, compare with sounds the owner likes, and let the owner listen: every change of character is the owner's choice.

```bash
S="uv run -q --with numpy --with pillow python .claude/skills/sound/scripts/sounds.py"
$S list                                              # loudness, brightness, what is odd
$S check cannon --set cannon.decay=3 --picture build/cannon.png
$S used                                              # where each sound is played
$S apply cannon.decay=3                              # after the owner's choice
```

## How it works

- A recipe (`audio/sound_recipe.gd`: a tone that slides, noise, an envelope) is rendered once by `audio/sound_synth.gd`. All are in `audio/sound_library.tres`, one block each.
- Weapons name theirs in `fire_sound` of `weapons/data/*.tres`. Everything else is played by `audio/audio_director.gd`.
- Placed sounds get quieter with distance and are skipped far off the screen. `min_interval` keeps fast fire apart.
- Buses must exist in `default_bus_layout.tres`: one made while playing silences the web version (`kb/gotchas/web-build-no-sound.md`).

## What the numbers do

| Wish | Try |
|---|---|
| More punch | start pitch 2 to 4 times the end pitch, `attack` under 0.005, `decay` up |
| Heavier | lower pitches, longer, `noise_to` near 0.03 |
| Sharper, closer | `noise_from` up |
| Less tiring | shorter, less above 2 kHz (`bright` down), more `pitch_jitter` |
| Like a machine | `wave` square or saw, a little vibrato |
| A warning | two or three `pulses`, 800 to 1500 Hz: it stays audible in a fight |

## Loudness

- `loud` is in dB(A), as played. What matters most is loudest: explosions, then your own weapon, then others. What repeats often is quieter. The engine runs all the time and must stay at the bottom, so its warning is right.
- Lower the volume instead of making it saturate; over 10 % saturated sounds harsh.
- Twenty of them at once in a battle add up. Say so when you propose something louder.

## The loop

1. `check` the sound and two that should be near it in weight.
2. Make two or three versions that differ in character. In the studio use `ask_owner`, each option with `show`: `{"sound": "cannon", "changes": {"decay": 3}}`: the owner hears it with one click.
3. `apply` the choice, `tools/run_tests.sh --suite=sound`.
4. Say that nobody has heard it in a match yet, unless the owner did.

A new sound: a new block in the library, its name in the dictionary at the end of the file, and somebody who plays it. Music does not exist yet (`TODO.md`).

Tests: `uv run --with pytest --with numpy --with pillow pytest .claude/skills/sound/tests`.
