class_name Factory
extends MobileBuilding
## A second production building (see MobileBuilding for packing and
## deploying), built by the Foundry. It makes every combat tank: Light Tank, Heavy Tank,
## Artillery and, once the team owns a Tech Center, the Rocket Tank and
## the Assault Tank (BuildableData.requires). It has no scrap drop-off and no
## repair ring: losing it costs the tech, not the match.

## Group of every Factory.
const FACTORY_GROUP := "factory"


## The Factory of `team` (the first one found), or null.
static func of_team(tree: SceneTree, p_team: Team.Id) -> Factory:
	for node in tree.get_nodes_in_group(FACTORY_GROUP):
		if (node as Factory).team == p_team and not node.is_queued_for_deletion():
			return node
	return null


func _ready() -> void:
	add_to_group(FACTORY_GROUP)
	super()
