class_name ExplosionVisual
## Top-down effect (WorldView.EFFECT_EXPLOSION): a pixel burst sized by the
## blast radius (a hit spark, a small or a large explosion) with its light.
## Fire is never in team colours.

## Blasts under this radius (px) are only a hit; from LARGE_FROM on, large.
const SMALL_FROM := 16.0
const LARGE_FROM := 40.0


static func key_for(radius: float) -> String:
	if radius < SMALL_FROM:
		return "hit"
	return "explosion_large" if radius >= LARGE_FROM else "explosion_small"


static func spawn(parent: Node, at: Vector2, radius: float) -> PixelBurst:
	return PixelBurst.spawn(parent, key_for(radius), at, 0.0, maxf(radius * 1.8, 24.0))
