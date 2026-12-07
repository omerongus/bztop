@tool
class_name TutorialActions
## What a tutorial step can do when it starts (by name): spawn target hulls
## (empty enemy tanks to shoot), an enemy raid, an empty enemy tank to steal,
## weaken the enemy Foundry, or grant scrap.

## Every action a step may use (&"" = none).
const ACTIONS: Array[StringName] = [&"", &"spawn_targets", &"spawn_raiders", &"spawn_prize",
	&"weaken_enemy_foundry", &"grant_scrap"]
## Group of the units a step wants destroyed (targets, raiders).
const TARGET_GROUP := "tutorial_targets"
## Group of the empty tank to steal (spawn_prize).
const PRIZE_GROUP := "tutorial_prize"
## Scene of targets, raiders and the prize.
const TARGET_SCENE := "res://units/tank.tscn"
## Distance (px) between spawned units.
const TARGET_SPACING := 80.0
## Raiders fight like Factory-built Light Tanks (their AI profile).
const RAIDER_BUILDABLE := "res://data/buildables/light_tank.tres"


static func run(director: TutorialDirector, step: TutorialStep) -> void:
	var tree := director.get_tree()
	var team := Visibility.player_team(tree)
	match step.action:
		&"":
			return
		&"spawn_targets":
			for unit in _spawn(director, step, UnitFactory.ControllerKind.NONE):
				unit.add_to_group(TARGET_GROUP)
		&"spawn_raiders":
			var destination := director.marker_named(step.marker)
			for unit in _spawn(director, step, UnitFactory.ControllerKind.AI):
				unit.add_to_group(TARGET_GROUP)
				var ai := unit.controller as UnitAIController
				if ai and destination.is_finite():
					ai.give_order(MoveOrder.new(destination))
		&"spawn_prize":
			for unit in _spawn(director, step, UnitFactory.ControllerKind.NONE):
				unit.add_to_group(PRIZE_GROUP)
		&"weaken_enemy_foundry":
			var foundry := Foundry.of_team(tree, Team.Id.RED)
			if foundry:
				foundry.health.current = minf(foundry.health.current, step.action_count)
		&"grant_scrap":
			var economy := Economy.of(tree)
			if economy:
				economy.deposit(team, step.action_count)
		_:
			push_error("TutorialActions: unknown action '%s'" % step.action)


## Spawns action_count RED tanks in a column at the step's action_marker.
static func _spawn(director: TutorialDirector, step: TutorialStep, kind: UnitFactory.ControllerKind) -> Array[Unit]:
	var tree := director.get_tree()
	var at := director.marker_named(step.action_marker)
	var scene := load(TARGET_SCENE) as PackedScene
	var units: Array[Unit] = []
	for i in maxi(step.action_count, 1):
		var offset := Vector2(0, (i - (step.action_count - 1) * 0.5) * TARGET_SPACING)
		var profile: AIProfile = null
		if kind == UnitFactory.ControllerKind.AI:
			profile = (load(RAIDER_BUILDABLE) as BuildableData).ai_profile
		units.append(UnitFactory.spawn(scene, Team.Id.RED, at + offset, SpawnLayers.units(tree), kind, profile))
	return units
