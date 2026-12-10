class_name BroodExpansion
extends Node
## The Brood base is static but spreads: every `interval` seconds, while any
## Spawning Pit of the Brood lives, a new pit grows at the next free marker
## whose name starts with `prefix` (in name order), with an alert. Added by
## the campaign action "start_expansion".

## Seconds between new pits.
@export var interval := 75.0
## Name prefix of the expansion markers (children of the map's "Markers").
@export var prefix := "Expand"
## Seconds until the next pit.
var countdown := 0.0
## Markers already used.
var used: Array[String] = []


func _ready() -> void:
	countdown = interval


func _physics_process(delta: float) -> void:
	if NetSession.is_guest(get_tree()):
		return
	countdown -= delta
	if countdown > 0.0:
		return
	countdown = interval
	grow()


## Names of the free expansion markers of the current scene, in order.
func free_markers() -> Array[String]:
	var result: Array[String] = []
	var scene_root := get_tree().current_scene
	var markers := scene_root.get_node_or_null("Markers") if scene_root else null
	if markers == null:
		return result
	for child in markers.get_children():
		if String(child.name).begins_with(prefix) and not used.has(String(child.name)):
			result.append(String(child.name))
	result.sort()
	return result


## Grows a pit at the next free marker if any pit lives; returns it or null.
func grow() -> Unit:
	var tree := get_tree()
	if Brood.living_named(tree, Brood.TEAM, Brood.PIT_NAME).is_empty():
		return null
	var names := free_markers()
	if names.is_empty():
		return null
	used.append(names[0])
	var at := Brood.marker(tree, names[0])
	var pit := Brood.spawn(tree, "spawning_pit", at)
	if pit:
		EventBus.alert_raised.emit("MIREK: Another pit is growing! Check the tacmap.", at, true)
	return pit
