class_name SoundSynth
## Renders a SoundRecipe into a 16-bit mono AudioStreamWAV (cached per recipe).

const MIX_RATE := 22050
## Seconds of crossfade at a loop's seam.
const LOOP_FADE := 0.15

static var _cache := {}


## The recipe's sound, rendered once.
static func stream(recipe: SoundRecipe) -> AudioStreamWAV:
	var key := recipe.get_instance_id()
	if not _cache.has(key):
		_cache[key] = render(recipe, 1)
	return _cache[key]


## Samples of `recipe` in -1..1 (`seed` keeps the noise repeatable).
static func samples(recipe: SoundRecipe, seed_value: int) -> PackedFloat32Array:
	var count := maxi(int(recipe.duration * MIX_RATE), 1)
	# A loop renders a little past its end and crossfades that tail into its
	# start, so the jump from the last sample back to the first doesn't click.
	var fade := mini(int(LOOP_FADE * MIX_RATE), count / 2) if recipe.loop else 0
	var out := PackedFloat32Array()
	out.resize(count + fade)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var phase := 0.0
	var noise := 0.0
	var ratio := recipe.tone_to_hz / maxf(recipe.tone_from_hz, 1.0)
	var pulses := maxi(recipe.pulses, 1)
	for i in count + fade:
		var t := minf(float(i) / count, 1.0)
		var seconds := float(i) / MIX_RATE
		var freq := recipe.tone_from_hz * pow(ratio, t)
		if recipe.vibrato_hz > 0.0:
			freq *= 1.0 + recipe.vibrato_depth * sin(TAU * recipe.vibrato_hz * seconds)
		phase = fmod(phase + freq / MIX_RATE, 1.0)
		var value := _wave(recipe.wave, phase) * recipe.tone_level
		if recipe.noise_level > 0.0:
			var brightness := lerpf(recipe.noise_from, recipe.noise_to, t)
			noise += (rng.randf_range(-1.0, 1.0) - noise) * brightness  # one-pole low-pass
			value += noise * recipe.noise_level / sqrt(maxf(brightness, 0.02)) * 0.5
		if recipe.crackle > 0.0 and rng.randf() < recipe.crackle:
			value += rng.randf_range(-0.8, 0.8)
		out[i] = tanh(value * _envelope(recipe, t, seconds, pulses))  # soft saturation: punchy, never clips
	for i in fade:
		out[i] = lerpf(out[count + i], out[i], float(i) / fade)
	out.resize(count)
	return out


static func render(recipe: SoundRecipe, seed_value: int) -> AudioStreamWAV:
	var data := samples(recipe, seed_value)
	var bytes := PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(i * 2, int(data[i] * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	if recipe.loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = data.size()
	return wav


static func _wave(wave: SoundRecipe.Wave, phase: float) -> float:
	match wave:
		SoundRecipe.Wave.SINE:
			return sin(TAU * phase)
		SoundRecipe.Wave.SQUARE:
			return 0.6 if phase < 0.5 else -0.6
		SoundRecipe.Wave.SAW:
			return (phase * 2.0 - 1.0) * 0.7
		SoundRecipe.Wave.TRIANGLE:
			return 1.0 - 4.0 * absf(phase - 0.5)
	return 0.0


static func _envelope(recipe: SoundRecipe, t: float, seconds: float, pulses: int) -> float:
	if recipe.loop:
		return 1.0
	var level := pow(1.0 - t, recipe.decay) if recipe.decay > 0.0 else 1.0
	if recipe.attack > 0.0:
		level *= minf(seconds / recipe.attack, 1.0)
	if pulses > 1:  # beeps: each pulse on for 70% of its slot, with short ramps
		var slot := fmod(t * pulses, 1.0)
		level *= clampf(minf(slot, 0.7 - slot) * 40.0, 0.0, 1.0)
	return level
