class_name TutorialDirector
extends Node
## Plays the chosen tutorial mission (TutorialCatalog) on the tutorial map:
## runs its steps in order, starting each one's action (TutorialActions) and
## moving on when its goal holds (TutorialChecks). The tutorial panel shows
## the current step; CommandOverlayVisual draws its objective marker; the
## MissionCompleteScreen listens to mission_completed.

## Emitted when a new step starts.
signal step_changed(step: TutorialStep)
## Emitted once when the last step is done.
signal mission_completed(mission: TutorialMission)

const GROUP := "tutorial_director"

## The mission being played.
var mission: TutorialMission
## Its index in TutorialCatalog.MISSIONS.
var index := 0
## Index of the current step.
var step_index := 0
## Seconds since the current step started.
var step_time := 0.0
## Set when every step is done.
var finished := false


static func of(tree: SceneTree) -> TutorialDirector:
	return tree.get_first_node_in_group(GROUP) as TutorialDirector if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	index = TutorialCatalog.current_index()
	mission = TutorialCatalog.mission(index)
	var economy := Economy.of(get_tree())
	if economy and mission.starting_scrap >= 0:
		economy.starting_scrap = mission.starting_scrap
	_start_step.call_deferred()


func current_step() -> TutorialStep:
	if finished or mission == null or step_index >= mission.steps.size():
		return null
	return mission.steps[step_index]


## Position of the current step's marker, or Vector2.INF.
func marker_position() -> Vector2:
	var step := current_step()
	return marker_named(step.marker) if step else Vector2.INF


## Position of the map's marker `marker_name` (under "Markers"), or Vector2.INF.
func marker_named(marker_name: String) -> Vector2:
	if marker_name == "":
		return Vector2.INF
	var scene := get_tree().current_scene
	var node := scene.get_node_or_null("Markers/" + marker_name) as Node2D if scene else null
	return node.global_position if node else Vector2.INF


func _physics_process(delta: float) -> void:
	var step := current_step()
	if step == null:
		return
	step_time += delta
	if TutorialChecks.done(self, step):
		step_index += 1
		if step_index >= mission.steps.size():
			finished = true
			TutorialCatalog.mark_done(index)
			mission_completed.emit(mission)
		else:
			_start_step()


func _start_step() -> void:
	step_time = 0.0
	var step := current_step()
	if step == null:
		return
	TutorialActions.run(self, step)
	step_changed.emit(step)
