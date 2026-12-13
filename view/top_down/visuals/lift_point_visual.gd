class_name LiftPointVisual
extends Node2D
## Top-down look of the Lift Point (endless/lift_point.gd): a faint dashed
## ring while closed, an amber one once open, a green one with a progress
## arc during the lift-off.

## Drawing layer (z index): over the fog, so the ring stays readable.
const LAYER := 5
## Alpha of the dashed ring while the Lift Point is closed (0..1).
const CLOSED_ALPHA := 0.35
## Width (px) of the dashed ring while closed, and while open or lifting.
const CLOSED_WIDTH := 2.0
const RING_WIDTH := 3.0
## Width (px) of the lift-off progress arc.
const PROGRESS_WIDTH := 6.0
## Segments of the dashed ring; every other one is drawn.
const DASHES := 48
## Line segments drawn per dash and for the whole progress arc.
const DASH_POINTS := 4
const ARC_POINTS := 64


func _ready() -> void:
	z_index = LAYER


func _process(_delta: float) -> void:
	queue_redraw()  # the state changes and the arc grows


func _draw() -> void:
	var lift := get_parent() as LiftPoint
	if lift == null:
		return
	var color := HudTheme.DIM_COLOR
	color.a = CLOSED_ALPHA
	var width := CLOSED_WIDTH
	if lift.is_open:
		color = HudTheme.ACCENT
		width = RING_WIDTH
	if lift.countdown >= 0.0:
		color = HudTheme.PHOSPHOR
	_dashed_ring(color, width)
	var progress := lift.progress()
	if progress > 0.0:
		draw_arc(Vector2.ZERO, LiftPoint.RADIUS, -PI * 0.5, -PI * 0.5 + TAU * progress,
			ARC_POINTS, HudTheme.PHOSPHOR, PROGRESS_WIDTH)


## The ring drawn as dashes: every other one of DASHES segments.
func _dashed_ring(color: Color, width: float) -> void:
	for i in DASHES:
		if i % 2 == 0:
			draw_arc(Vector2.ZERO, LiftPoint.RADIUS, TAU * i / DASHES, TAU * (i + 1) / DASHES,
				DASH_POINTS, color, width)
