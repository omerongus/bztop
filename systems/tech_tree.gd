class_name TechTree
## Tech requirements (BuildableData.requires): an item is available once its
## team owns a live unit or structure built from the required item.


## Whether `team` owns a live unit made from `item` (same scene).
static func owns(tree: SceneTree, team: Team.Id, item: BuildableData) -> bool:
	if tree == null or item == null or item.scene == null:
		return false
	var path := item.scene.resource_path
	for node in tree.get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and unit.scene_file_path == path \
				and not unit.is_queued_for_deletion() and not unit.health.is_dead:
			return true
	return false


## The requirement `team` is missing for `item`, or null when it can be ordered.
static func locked_by(tree: SceneTree, team: Team.Id, item: BuildableData) -> BuildableData:
	if item == null or item.requires == null or owns(tree, team, item.requires):
		return null
	return item.requires
