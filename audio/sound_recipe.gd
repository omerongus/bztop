class_name SoundRecipe
extends Resource
## How to synthesize one sound effect (SoundSynth renders it once into an
## AudioStreamWAV). No audio files: every sound is a tone sweep plus filtered
## noise under an envelope, which suits the game's retro-military style.
## Recipes live in audio/sound_library.tres (SoundLibrary), keyed by name.

enum Wave { NONE, SINE, SQUARE, SAW, TRIANGLE }

## Length in seconds (one loop for looping sounds).
@export var duration := 0.3
@export_group("Tone")
@export var wave := Wave.SINE
## Pitch at the start and at the end (exponential sweep), Hz.
@export var tone_from_hz := 220.0
@export var tone_to_hz := 220.0
@export_range(0.0, 1.0) var tone_level := 0.6
## Pitch wobble: rate (Hz) and depth (fraction of the pitch).
@export var vibrato_hz := 0.0
@export var vibrato_depth := 0.0
@export_group("Noise")
@export_range(0.0, 1.0) var noise_level := 0.0
## Noise brightness at the start and at the end: 1 = white, toward 0 = rumble.
@export_range(0.001, 1.0) var noise_from := 0.5
@export_range(0.001, 1.0) var noise_to := 0.5
## Chance per sample of a crackle spike (explosions, debris).
@export var crackle := 0.0
@export_group("Envelope")
## Seconds to fade in.
@export var attack := 0.003
## Shape of the fade out: amplitude (1 - t)^decay (0 = flat).
@export var decay := 2.0
## Splits the sound into this many beeps (1 = one).
@export var pulses := 1
## Loops seamlessly (engines): no fade in or out.
@export var loop := false
@export_group("Playback")
@export var volume_db := 0.0
## Random pitch change per play (fraction), so repeats don't sound identical.
@export var pitch_jitter := 0.05
## Minimum seconds between two plays (rapid fire stays readable).
@export var min_interval := 0.03
