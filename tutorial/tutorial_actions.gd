@tool
class_name TutorialActions
## What a tutorial step can do when it starts (by name): spawn target hulls
## (empty enemy tanks to shoot) or grant scrap.

## Every action a step may use (&"" = none).
const ACTIONS: Array[StringName] = [&"", &"spawn_targets", &"grant_scrap"]
## Group of the target hulls spawned by spawn_targets.
const TARGET_GROUP := "tutorial_targets"
## Scene of a target hull.
const TARGET_SCENE := "res://units/tank.tscn"
## Distance (px) between targets.
const TARGET_SPACING := 80.0


static func run(director: TutorialDirector, step: TutorialStep) -> void:
	var tree := director.get_tree()
	var team := Visibility.player_team(tree)
	match step.action:
		&"":
			return
		&"spawn_targets":
			var at := director.marker_named(step.action_marker)
			var scene := load(TARGET_SCENE) as PackedScene
			for i in step.action_count:
				var offset := Vector2(0, (i - (step.action_count - 1) * 0.5) * TARGET_SPACING)
				var target := UnitFactory.spawn(scene, Team.Id.RED, at + offset, SpawnLayers.units(tree))
				target.add_to_group(TARGET_GROUP)
		&"grant_scrap":
			var economy := Economy.of(tree)
			if economy:
				economy.deposit(team, step.action_count)
		_:
			push_error("TutorialActions: unknown action '%s'" % step.action)
