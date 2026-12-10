class_name TutorialDirector
extends Node
## Plays the chosen mission of the tutorial (TutorialCatalog) or, with `campaign`, of the campaign (CampaignCatalog):
## runs its steps in order, starting each one's action (TutorialActions) and
## moving on when its goal holds (TutorialChecks). The tutorial panel shows
## the current step; CommandOverlayVisual draws its objective marker; the
## MissionCompleteScreen listens to mission_completed.
## The mission fails when the player's last Foundry dies (mission_failed).

## Emitted when a new step starts.
signal step_changed(step: TutorialStep)
## Emitted once when the last step is done.
signal mission_completed(mission: TutorialMission)
## Emitted once when the player loses the mission (their last Foundry died).
signal mission_failed(mission: TutorialMission)

const GROUP := "tutorial_director"
## Plays a campaign mission (CampaignCatalog) instead of a tutorial one. Set on campaign maps.
@export var campaign := false

## The mission being played.
var mission: TutorialMission
## Its index in its catalog (TutorialCatalog or CampaignCatalog).
var index := 0
## Index of the current step.
var step_index := 0
## Seconds since the current step started.
var step_time := 0.0
## Set when every step is done.
var finished := false
## Set when the mission is lost.
var failed := false


static func of(tree: SceneTree) -> TutorialDirector:
	return tree.get_first_node_in_group(GROUP) as TutorialDirector if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	if campaign:
		index = CampaignCatalog.current_index()
		var scene_root := get_tree().current_scene
		var here := CampaignCatalog.index_of_map(scene_root.scene_file_path if scene_root else "")
		if here >= 0 and CampaignCatalog.mission(index).map != scene_root.scene_file_path:
			index = here  # the map was opened directly: play its own mission
		mission = CampaignCatalog.mission(index)
	else:
		index = TutorialCatalog.current_index()
		mission = TutorialCatalog.mission(index)
	var economy := Economy.of(get_tree())
	if economy and mission.starting_scrap >= 0:
		economy.starting_scrap = mission.starting_scrap
	EventBus.match_ended.connect(_on_match_ended)
	_start_step.call_deferred()


func current_step() -> TutorialStep:
	if finished or failed or mission == null or step_index >= mission.steps.size():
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


## Number of missions in this mission's catalog.
func mission_count() -> int:
	return CampaignCatalog.MISSIONS.size() if campaign else TutorialCatalog.MISSIONS.size()


## "FIRST CONTACT 2/4" or "TRAINING 2/4".
func mission_label() -> String:
	return "%s %d/%d" % [CampaignCatalog.TITLE.to_upper() if campaign else "TRAINING", index + 1, mission_count()]


## The mission `i` of this catalog.
func mission_at(i: int) -> TutorialMission:
	return CampaignCatalog.mission(i) if campaign else TutorialCatalog.mission(i)


## Starts mission `i` of this catalog.
func start_mission(i: int) -> void:
	if campaign:
		CampaignCatalog.start(get_tree(), i)
	else:
		TutorialCatalog.start(get_tree(), i)


func _on_match_ended(_winner: Team.Id, loser: Team.Id) -> void:
	if finished or failed or loser != Visibility.player_team(get_tree()):
		return
	failed = true
	mission_failed.emit(mission)


func _physics_process(delta: float) -> void:
	var step := current_step()
	if step == null:
		return
	step_time += delta
	if TutorialChecks.done(self, step):
		step_index += 1
		if step_index >= mission.steps.size():
			finished = true
			if campaign:
				CampaignCatalog.mark_done(index)
			else:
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
