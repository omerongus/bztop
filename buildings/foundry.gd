class_name Foundry
extends MobileBuilding
## A team's mobile base (see MobileBuilding for packing and deploying).
## Deployed, it also takes scrap (DropOff) and repairs/rearms nearby allies
## (ServiceAura). It builds only the basics (Harvesters, Constructors, the
## Factory), Scouts and Sentries: tanks need a Factory. Maps start it PACKED: picking where to deploy is the
## opening decision. Losing the last Foundry loses the match.

## Group of every Foundry (see Foundry.nearest()).
const FOUNDRY_GROUP := "foundry"

## Repair/rearm ring (active only while deployed).
@onready var aura: ServiceAura = $ServiceAura
## Scrap unloading point (active only while deployed).
@onready var drop_off: DropOff = $DropOff


## The closest Foundry of `team` to `pos`, or null if the team has none.
static func nearest(tree: SceneTree, p_team: Team.Id, pos: Vector2) -> Foundry:
	var best: Foundry = null
	for node in tree.get_nodes_in_group(FOUNDRY_GROUP):
		var foundry := node as Foundry
		if foundry and foundry.team == p_team and not foundry.health.is_dead \
				and (best == null or pos.distance_to(foundry.global_position) < pos.distance_to(best.global_position)):
			best = foundry
	return best


## The Foundry of `team`, or null.
static func of_team(tree: SceneTree, p_team: Team.Id) -> Foundry:
	for node in tree.get_nodes_in_group(FOUNDRY_GROUP):
		if (node as Foundry).team == p_team and not node.is_queued_for_deletion():
			return node
	return null


func _ready() -> void:
	add_to_group(FOUNDRY_GROUP)
	super()


func _on_mode_set(deployed: bool) -> void:
	aura.enabled = deployed
	drop_off.enabled = deployed


## Where units go to be repaired and rearmed: inside the ServiceAura, on the exit side.
func service_point() -> Vector2:
	return global_position + exit_offset.normalized() * aura.radius * 0.6
