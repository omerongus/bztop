class_name SpawnLayers
## Where runtime-spawned nodes go. Levels put a node in the matching group;
## otherwise we fall back to the current scene.

## Group of the node that holds projectiles and effects.
const PROJECTILES := "projectile_layer"
## Group of the node that holds spawned units.
const UNITS := "unit_layer"


static func projectiles(tree: SceneTree) -> Node:
	return _layer(tree, PROJECTILES)


static func units(tree: SceneTree) -> Node:
	return _layer(tree, UNITS)


static func _layer(tree: SceneTree, group: String) -> Node:
	if tree == null:
		return null
	var node := tree.get_first_node_in_group(group)
	return node if node else tree.current_scene
