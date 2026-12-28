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
## A radio line said outside the steps (losses, kills).
signal radio(text: String)

const GROUP := "tutorial_director"
## Plays a campaign mission (CampaignCatalog) instead of a tutorial one. Set on campaign maps.
@export var campaign := false

## Start of a marker name that stands for one of the player's units (see TutorialStep.marker).
const UNIT_MARKER := "unit:"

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
## What the player may build now (see TutorialStep.build).
var _build := "all"
## Display names already mourned (their loss line was said).
var _lost_said := {}
## Display name -> kills seen.
var _kill_count := {}


static func of(tree: SceneTree) -> TutorialDirector:
	return tree.get_first_node_in_group(GROUP) as TutorialDirector if tree else null


## Whether the mission being played keeps `team` from building `item` now.
static func forbids(tree: SceneTree, team: Team.Id, item: BuildableData) -> bool:
	var director := of(tree)
	return director != null and team == Visibility.player_team(tree) and not allows(director._build, item.display_name)


## Whether `build` (see TutorialStep.build) lets the player build `display_name`.
static func allows(build: String, display_name: String) -> bool:
	return build == "all" or display_name in build.split("|")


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
	EventBus.unit_destroyed.connect(_on_unit_destroyed)
	_start_step.call_deferred()


func current_step() -> TutorialStep:
	if finished or failed or mission == null or step_index >= mission.steps.size():
		return null
	return mission.steps[step_index]


## Position of the current step's marker, or Vector2.INF.
func marker_position() -> Vector2:
	var step := current_step()
	return marker_named(step.marker) if step else Vector2.INF


## Position of the map's marker `marker_name` (under "Markers") or of the unit
## it stands for (UNIT_MARKER), or Vector2.INF.
func marker_named(marker_name: String) -> Vector2:
	if marker_name == "":
		return Vector2.INF
	if marker_name.begins_with(UNIT_MARKER):
		var unit := TutorialChecks.first_own(get_tree(), Visibility.player_team(get_tree()), marker_name.trim_prefix(UNIT_MARKER))
		return unit.global_position if unit else Vector2.INF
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


func _on_unit_destroyed(node: Node) -> void:
	if finished or failed or mission == null:
		return
	var unit := node as Unit
	if unit == null or unit.stats == null:
		return
	var unit_name := unit.stats.display_name
	var team := Visibility.player_team(get_tree())
	if unit.team == team:
		if mission.losses.has(unit_name) and not _lost_said.has(unit_name):
			_lost_said[unit_name] = true
			say(String(mission.losses[unit_name]), unit.global_position, true)
	elif mission.kills.has(unit_name):
		var lines := String(mission.kills[unit_name]).split("|")
		var k: int = _kill_count.get(unit_name, 0)
		_kill_count[unit_name] = k + 1
		if k < lines.size():
			say(lines[k], unit.global_position, false)


## Says a radio line: shown in the alert feed and emitted as `radio`.
func say(text: String, at: Vector2, urgent: bool) -> void:
	EventBus.alert_raised.emit(text, at, urgent)
	radio.emit(text)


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
	if step.build != "":
		_build = step.build
	TutorialActions.run(self, step)
	step_changed.emit(step)
