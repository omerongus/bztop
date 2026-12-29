@tool
class_name RadioLine
extends Resource
## A radio line of a mission (TutorialMission.radio_lines) said once, without
## stopping the current step: some seconds after a step began or, with a
## marker, when the player's tank comes near it (from that moment on).

@export_multiline var text := ""
## The step (1 = the first) and the seconds after it began. If the step is over
## by then, the line is said all the same.
@export var step := 1
@export var after := 0.0
## Marker the player's tank must be near, named as in TutorialStep.marker;
## "" = anywhere.
@export var marker := ""
## Distance (px) to the marker that counts as near.
@export var radius := 300.0
