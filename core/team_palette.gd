class_name TeamPalette
## Turns one colour into the team paint of the sprites: a five-shade ramp
## (dark to light) and the bright and deep lights, mirroring how the art's
## own blue and red are built (shadows lean cool, highlights lean warm, the
## lightest shade is a pale tint). The two original teams keep their exact
## hand-picked values (PRESETS), so they look as they always did.

## Hand-picked paints: name -> {base, ramp (5), bright, deep}.
const PRESETS := {
	"blue": {base = Color8(0x2f, 0x6c, 0xcb),
		ramp = [Color8(0x10, 0x1c, 0x44), Color8(0x1c, 0x3c, 0x86), Color8(0x2f, 0x6c, 0xcb), Color8(0x5a, 0xa6, 0xf2), Color8(0xb4, 0xe2, 0xff)],
		bright = Color8(0x8f, 0xe0, 0xff), deep = Color8(0x3f, 0x9c, 0xff)},
	"red": {base = Color8(0xb2, 0x30, 0x22),
		ramp = [Color8(0x36, 0x0e, 0x18), Color8(0x70, 0x1a, 0x1c), Color8(0xb2, 0x30, 0x22), Color8(0xea, 0x5a, 0x38), Color8(0xff, 0xa8, 0x78)],
		bright = Color8(0xff, 0x9a, 0x7c), deep = Color8(0xff, 0x4a, 0x30)},
}
## Colours the player can pick: name and middle shade. The first two are the art's own.
const CHOICES := [
	{name = "Blue", color = Color8(0x2f, 0x6c, 0xcb)},
	{name = "Red", color = Color8(0xb2, 0x30, 0x22)},
	{name = "Green", color = Color8(0x4f, 0xb0, 0x4a)},
	{name = "Amber", color = Color8(0xe0, 0xa0, 0x20)},
	{name = "Violet", color = Color8(0x90, 0x40, 0xc0)},
	{name = "Teal", color = Color8(0x2a, 0xa8, 0xa0)},
	{name = "Grey", color = Color8(0xb0, 0xb4, 0xb8)},
]
## Two team colours closer than this (see `distance`) are too alike to tell apart.
const MIN_DISTANCE := 0.45
## Saturation and value of a colour picked with the hue slider.
const HUE_SATURATION := 0.75
const HUE_VALUE := 0.78
## Wear darkens team paint by this much (chipped paint, see the art's palette).
const WORN := 0.55
## Hue (degrees) the highlights lean towards.
const WARM_HUE := 60.0
## Hue shift (degrees) of each ramp level, towards warm when lighter.
const HUE_SHIFT := [-12.0, -6.0, 0.0, 8.0, 14.0]
## Saturation of each level relative to the base colour.
const SATURATION := [0.97, 1.0, 1.0, 0.85, 0.4]


## {ramp, worn, bright, deep} of the paint whose middle shade is `base`.
static func paint(base: Color) -> Dictionary:
	var key := base.to_rgba32()
	if not _cache.has(key):
		_cache[key] = _build(base)
	return _cache[key]


## Paints already built (by colour).
static var _cache := {}


static func _build(base: Color) -> Dictionary:
	for preset in PRESETS.values():
		if _same(preset.base, base):
			return _with_worn(preset.ramp, preset.bright, preset.deep)
	var mid_v := clampf(base.v, 0.6, 0.85)
	var ramp: Array[Color] = []
	var values := [0.30 * mid_v, 0.65 * mid_v, mid_v, lerpf(mid_v, 1.0, 0.65), 1.0]
	for i in 5:
		ramp.append(Color.from_hsv(_shift_hue(base.h, HUE_SHIFT[i]), clampf(base.s * SATURATION[i], 0.0, 1.0), values[i]))
	var bright := Color.from_hsv(_shift_hue(base.h, 12.0), clampf(base.s * 0.55, 0.0, 1.0), 1.0)
	var deep := Color.from_hsv(base.h, clampf(base.s, 0.0, 1.0), 1.0)
	return _with_worn(ramp, bright, deep)


## Names of the presets, then the generated ones come from `paint()`.
static func preset_color(preset: String) -> Color:
	return PRESETS[preset].base


static func _with_worn(ramp: Array, bright: Color, deep: Color) -> Dictionary:
	var worn: Array[Color] = []
	for c: Color in ramp:
		worn.append(Color(c.r * WORN, c.g * WORN, c.b * WORN))
	return {ramp = ramp, worn = worn, bright = bright, deep = deep}


static func _same(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.004 and absf(a.g - b.g) < 0.004 and absf(a.b - b.b) < 0.004


## `hue` (0-1) moved `degrees` towards warm (lighter levels) or cool (darker).
static func _shift_hue(hue: float, degrees: float) -> float:
	var h := hue * 360.0
	var toward := fposmod(WARM_HUE - h + 180.0, 360.0) - 180.0  # signed way to warm
	if absf(toward) < 30.0:  # already warm (yellows): shadows go towards orange, highlights towards yellow
		var shift := -absf(degrees) * 1.5 if degrees < 0.0 else minf(absf(degrees), absf(toward)) * signf(toward)
		return fposmod(h + shift, 360.0) / 360.0
	var step := absf(degrees) * signf(toward) * signf(degrees)
	return fposmod(h + step, 360.0) / 360.0


## How different two team colours look, 0 (same) to about 1: hue apart (most
## weight, none for greys; 60 degrees or more counts as fully different) plus lightness.
static func distance(a: Color, b: Color) -> float:
	var hue := minf(absf(fposmod(a.h - b.h + 0.5, 1.0) - 0.5) * 6.0, 1.0)
	var colourful := minf(a.s, b.s)
	return hue * colourful * 0.8 + absf(a.v - b.v) * 0.9 + absf(a.s - b.s) * 0.4


## The colour the other side gets against `mine`: the original red (blue if
## `mine` is a red), else the CHOICES entry that stands out most.
static func opponent_for(mine: Color) -> Color:
	for name in ["Red", "Blue"]:
		var color: Color = _choice(name)
		if distance(mine, color) >= MIN_DISTANCE:
			return color
	var best: Color = CHOICES[0].color
	for entry in CHOICES:
		if distance(mine, entry.color) > distance(mine, best):
			best = entry.color
	return best


## A colour for hue `hue` (0-1) on the slider.
static func hue_color(hue: float) -> Color:
	return Color.from_hsv(hue, HUE_SATURATION, HUE_VALUE)


## Index of the CHOICES entry equal to `color`, or -1.
static func choice_index(color: Color) -> int:
	for i in CHOICES.size():
		if _same(CHOICES[i].color, color):
			return i
	return -1


static func _choice(name: String) -> Color:
	for entry in CHOICES:
		if entry.name == name:
			return entry.color
	return CHOICES[0].color
