class_name TutorialDirector
extends Node
## Plays the chosen mission of the tutorial (TutorialCatalog) or, with `campaign`, of the campaign (CampaignCatalog):
## runs its steps in order, starting each one's action (TutorialActions) and
## moving on when its goal holds (TutorialChecks). The tutorial panel shows
## the current step; CommandOverlayVisual draws its objective marker; the
## MissionCompleteScreen listens to mission_completed.
## Beside the steps run the mission's side goals (SideGoal) and its radio lines
## (RadioLine); neither holds up the steps.
## The mission fails (mission_failed) when the player's last Foundry dies, when
## something in TutorialMission.fatal does, or when a time limit runs out.
## Neither side needs a Foundry.

## Emitted when a new step starts.
signal step_changed(step: TutorialStep)
## Emitted once when the last step is done.
signal mission_completed(mission: TutorialMission)
## Emitted once when the player loses the mission (see fail_reason).
signal mission_failed(mission: TutorialMission)
## A radio line said outside the steps (see say).
signal radio(text: String)

const GROUP := "tutorial_director"
## Plays a campaign mission (CampaignCatalog) instead of a tutorial one. Set on campaign maps.
@export var campaign := false

## Start of a marker name that stands for one of the player's units (see TutorialStep.marker).
const UNIT_MARKER := "unit:"
## Key of TutorialMission.fatal that stands for the player and their tank.
const PLAYER := "player"
## Key of TutorialMission.fatal with the reason for the last Foundry, and the reason without it.
const FOUNDRY := "Foundry"
const FOUNDRY_LOST := "Your Foundry was destroyed."
## A radio line is given this long: words a second in a fight (assumed, as in
## the campaign tool), and at least these seconds.
const WORDS_PER_SECOND := 2.5
const LINE_SECONDS := 4.0

## The mission being played.
var mission: TutorialMission
## Its index in its catalog (TutorialCatalog or CampaignCatalog).
var index := 0
## Index of the current step.
var step_index := 0
## Seconds since the current step started.
var step_time := 0.0
## Seconds since the mission started.
var mission_time := 0.0
## Set when every step is done.
var finished := false
## Set when the mission is lost.
var failed := false
## Why it is lost, for the failed screen.
var fail_reason := ""
## The last vehicle the player drove (may be freed).
var _vehicle: Unit
## What the player may build now (see TutorialStep.build).
var _build := "all"
## Display names already mourned (their loss line was said).
var _lost_said := {}
## Display name -> kills seen.
var _kill_count := {}
## Side goals that are done, in the order they were.
var side_done: Array[SideGoal] = []
## For every step so far: mission_time when it began, and the scrap delivered by then.
var _began: Array[float] = []
var _scrap_then: Array[int] = []
## Radio lines of the mission already set off.
var _lines_said: Array[RadioLine] = []
## Lines that wait for the one being read: [{text, at, urgent}].
var _radio_queue: Array[Dictionary] = []
## Seconds until the next line may be said.
var _radio_busy := 0.0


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
	EventBus.player_unit_changed.connect(_on_player_unit_changed)
	_begin.call_deferred()


func _begin() -> void:
	var respawner := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
	if respawner and mission.fatal.has(PLAYER):
		respawner.respawn = false
	_start_step()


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


## Seconds until a time limit of the step or the mission runs out, INF without one.
func time_left() -> float:
	var step := current_step()
	var left := INF
	if step and step.time_limit > 0.0:
		left = step.time_limit - step_time
	if step and mission.time_limit > 0.0:
		left = minf(left, mission.time_limit - mission_time)
	return left


## Side goals that have appeared so far.
func side_goals() -> Array[SideGoal]:
	return mission.side_goals.filter(func(goal: SideGoal) -> bool: return goal.from_step <= _began.size())


## Seconds since `step` started (the current one), or since a side goal appeared.
func time_in(step: TutorialStep) -> float:
	return mission_time - _began[(step as SideGoal).from_step - 1] if step is SideGoal else step_time


## Scrap delivered in the match before `goal` appeared.
func scrap_before(goal: SideGoal) -> int:
	return _scrap_then[goal.from_step - 1]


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
	if loser == Visibility.player_team(get_tree()):
		_fail(mission.fatal.get(FOUNDRY, FOUNDRY_LOST))


func _fail(reason: String) -> void:
	if finished or failed:
		return
	failed = true
	fail_reason = reason
	mission_failed.emit(mission)


func _on_player_unit_changed(body: Node) -> void:
	if not (body as Unit).stats.on_foot:
		_vehicle = body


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
		for key: String in [unit_name, unit.name, unit.placed_by, PLAYER if _is_player(unit) else ""]:
			if mission.fatal.has(key):
				_fail(mission.fatal[key])
	elif mission.kills.has(unit_name):
		var lines := String(mission.kills[unit_name]).split("|")
		var k: int = _kill_count.get(unit_name, 0)
		_kill_count[unit_name] = k + 1
		if k < lines.size():
			say(lines[k], unit.global_position, false)


## Whether `unit`, just destroyed, is the player's: their pilot, or the last
## vehicle they drove (the pilot has left it by now, see Cockpit.eject).
func _is_player(unit: Unit) -> bool:
	return unit == _vehicle or AlertMonitor.is_you(unit)


## Says a radio line: shown in the alert feed and emitted as `radio`. While the
## line before is being read it waits, so that both can be.
func say(text: String, at: Vector2, urgent: bool) -> void:
	_radio_queue.append({text = text, at = at, urgent = urgent})
	_say_next()


func _say_next() -> void:
	if _radio_busy > 0.0 or _radio_queue.is_empty():
		return
	var line: Dictionary = _radio_queue.pop_front()
	_radio_busy = reading_time(line.text)
	EventBus.alert_raised.emit(line.text, line.at, line.urgent)
	radio.emit(line.text)


## Seconds a player needs to read `text` while they play.
static func reading_time(text: String) -> float:
	return maxf(text.split(" ", false).size() / WORDS_PER_SECOND, LINE_SECONDS)


func _physics_process(delta: float) -> void:
	_radio_busy -= delta
	_say_next()
	var step := current_step()
	if step == null:
		return
	step_time += delta
	mission_time += delta
	_check_side_goals()  # before the step: the last one ends the mission
	_check_radio_lines()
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
	elif time_left() <= 0.0:
		var step_ran_out := step.time_limit > 0.0 and step_time >= step.time_limit
		_fail(step.time_up if step_ran_out and step.time_up != "" else mission.time_up)


func _check_side_goals() -> void:
	for goal in side_goals():
		if goal in side_done or not TutorialChecks.done(self, goal):
			continue
		side_done.append(goal)
		if goal.reward:
			TutorialActions.run(self, goal.reward)
		if goal.done_line != "":
			say(goal.done_line, marker_named(goal.marker), false)


func _check_radio_lines() -> void:
	for line in mission.radio_lines:
		if not line in _lines_said and _is_due(line):
			_lines_said.append(line)
			say(line.text, marker_named(line.marker), false)


func _is_due(line: RadioLine) -> bool:
	if line.step > _began.size() or mission_time - _began[line.step - 1] < line.after:
		return false
	var body := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	return line.marker == "" \
		or body != null and TutorialChecks.reached(body.global_position, marker_named(line.marker), line.radius)


func _start_step() -> void:
	step_time = 0.0
	var step := current_step()
	if step == null:
		return
	if step.build != "":
		_build = step.build
	_began.append(mission_time)
	_scrap_then.append(TutorialChecks.scrap_delivered(get_tree(), Visibility.player_team(get_tree())))
	TutorialActions.run(self, step)
	for goal in mission.side_goals:
		if goal.from_step == step_index + 1:
			TutorialActions.run(self, goal)
	step_changed.emit(step)
