class_name Respawner
extends Marker2D
## Keeps one unit alive at this point: spawns it, and respawns it after a delay
## when it is destroyed. Used for the player and for test opponents until the
## Foundry can build units.
## A player on foot whose vehicle is gone can call a new one after RECALL_SECONDS
## (Crew.hop), instead of walking for ever.

## Scene to spawn; its root must be a Unit.
@export var unit_scene: PackedScene
## Team of the spawned unit.
@export var team: Team.Id = Team.Id.BLUE
## Who drives the spawned unit: nobody (target dummy), the player, or the AI.
@export var controller_kind := UnitFactory.ControllerKind.NONE
## Behaviour profile when controller_kind is AI.
@export var ai_profile: AIProfile
## Seconds between the unit's death and its respawn.
@export var respawn_delay := 3.0
## Spawn at start. Disable to keep the marker without spawning.
@export var enabled := true
## Respawn after death. Off = a one-off starting unit. For the player's tank a
## mission turns it off (TutorialMission.fatal).
@export var respawn := true
## Share of the spawned unit's value its wreck leaves (Unit.salvage_factor).
## Only the first one: a respawned unit is free, so its wreck leaves nothing
## (else dying would create scrap). ENDLESS sets 0 for the first one too.
@export_range(0.0, 1.0, 0.05) var wreck_salvage := 1.0

## Group of the Respawner that spawns the player's tank (the HUD reads its countdown).
const PLAYER_GROUP := "player_respawner"

## Group of the Respawners that keep a player alive (this one or the online guest).
const PILOT_GROUP := "pilot_respawner"
## Seconds on foot, without a vehicle of its own, before the pilot can call a new one.
const RECALL_SECONDS := 15.0

## The last vehicle the player drove (may be freed).
var _vehicle: Unit
## Seconds the player has been on foot without it.
var _stranded := 0.0
## The currently alive unit, or null while waiting to respawn.
var unit: Unit
## Running respawn countdown, or null.
var _timer: SceneTreeTimer


func _ready() -> void:
	if controller_kind == UnitFactory.ControllerKind.PLAYER:
		add_to_group(PLAYER_GROUP)
	if controller_kind in [UnitFactory.ControllerKind.PLAYER, UnitFactory.ControllerKind.REMOTE]:
		EventBus.pilot_changed.connect(_on_player_body_changed)
		add_to_group(PILOT_GROUP)
	if enabled:
		spawn.call_deferred()


## The Respawner that keeps the player in `body` alive, or null.
static func following(body: Unit) -> Respawner:
	for node in body.get_tree().get_nodes_in_group(PILOT_GROUP):
		if (node as Respawner).unit == body:
			return node
	return null


func _physics_process(delta: float) -> void:
	if not _is_stranded():
		_stranded = 0.0
		return
	var before := recall_left()
	_stranded += delta
	if before > 0.0 and recall_left() <= 0.0:
		PlayerController.tell(unit, "A new tank is ready %s: {hop_out} to take it" % place_name(), Vector2.INF, false)


## Whether the player is on foot and can't go back to the vehicle they left:
## it was destroyed or somebody else drives it.
func _is_stranded() -> bool:
	return respawn and is_instance_valid(unit) and unit.stats.on_foot and not unit.health.is_dead \
		and (not is_instance_valid(_vehicle) or _vehicle.health.is_dead or not _vehicle.cockpit.is_empty())


## Seconds until the pilot can call a new vehicle, INF when they need none.
func recall_left() -> float:
	return maxf(RECALL_SECONDS - _stranded, 0.0) if _is_stranded() else INF


## Where the new vehicle appears, for the player.
func place_name() -> String:
	return "at your base" if Foundry.of_team(get_tree(), team) else "where you started"


## Puts the pilot in a new vehicle here. Returns it.
func recall() -> Unit:
	var pilot := unit
	var body := UnitFactory.spawn(unit_scene, team, global_position, SpawnLayers.units(get_tree()))
	body.salvage_factor = salvage_of(true)
	Crew.board(pilot, body)
	return body


## Spawns the unit; `free` = a respawn that nobody paid for.
func spawn(free := false) -> void:
	if NetSession.is_guest(get_tree()):
		return  # online, the host spawns everything (NetSync)
	var body := UnitFactory.spawn(unit_scene, team, global_position, SpawnLayers.units(get_tree()),
		controller_kind, ai_profile)
	body.salvage_factor = salvage_of(free)
	body.placed_by = name
	_watch(body)


## Share of its value the wreck of a unit leaves: nothing when it was `free`.
func salvage_of(free: bool) -> float:
	return 0.0 if free else wreck_salvage


## Tracks `body` as the unit kept alive (replacing the previous one).
func _watch(body: Unit) -> void:
	if is_instance_valid(unit) and unit != body and unit.destroyed.is_connected(_on_unit_destroyed):
		unit.destroyed.disconnect(_on_unit_destroyed)
	unit = body
	if not unit.stats.on_foot:
		_vehicle = unit
	if not unit.destroyed.is_connected(_on_unit_destroyed):
		unit.destroyed.connect(_on_unit_destroyed)


## The player got out of (or into) a vehicle: the player is alive as long as
## their current body is, so a respawn only follows the pilot's death.
func _on_player_body_changed(body: Node) -> void:
	var unit_body := body as Unit
	var player := unit_body.controller as PlayerController if unit_body else null
	if player and is_my_pilot(unit_body.team, player.is_local()):
		_watch(unit_body)


## Whether a body driven by a player of `body_team` is the pilot this
## Respawner keeps alive. `local`: this machine's player drives it (else the
## online guest). In co-op both players are Blue, so the team alone would
## make each Respawner follow the other player too (and respawn twice).
func is_my_pilot(body_team: Team.Id, local: bool) -> bool:
	return body_team == team and local == (controller_kind == UnitFactory.ControllerKind.PLAYER)


func _on_unit_destroyed(_unit: Unit) -> void:
	unit = null
	if not respawn:
		return
	_timer = get_tree().create_timer(respawn_delay)
	await _timer.timeout
	_timer = null
	spawn(true)


## Seconds until the unit respawns (0 when it is alive or won't respawn).
func time_left() -> float:
	return _timer.time_left if _timer else 0.0
