class_name AlertHistory
extends Node
## Remembers the alerts of the match (EventBus.alert_raised) with when they
## came, for the alert log (AlertLogPanel) and the screen-edge markers of
## fresh urgent alerts (CommandOverlayVisual).

## Group of the history (see of()).
const GROUP := "alert_history"
## Most alerts kept.
const CAPACITY := 40

## Oldest first: [{text, position, urgent, time (match seconds)}].
var entries: Array[Dictionary] = []


## The history, or null.
static func of(tree: SceneTree) -> AlertHistory:
	return tree.get_first_node_in_group(GROUP) as AlertHistory if tree else null


func _ready() -> void:
	add_to_group(GROUP)
	EventBus.alert_raised.connect(record)


func record(text: String, position: Vector2, urgent: bool) -> void:
	entries.append({text = text, position = position, urgent = urgent, time = now()})
	while entries.size() > CAPACITY:
		entries.pop_front()


## Match time in seconds.
func now() -> float:
	var match_controller := MatchController.of(get_tree()) if is_inside_tree() else null
	return match_controller.elapsed if match_controller else 0.0


## Alerts newer than `seconds` (urgent ones only with `urgent_only`), newest first.
func recent(seconds: float, urgent_only := false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var t := now()
	for i in range(entries.size() - 1, -1, -1):
		var entry := entries[i]
		if t - float(entry.time) > seconds:
			break
		if entry.urgent or not urgent_only:
			result.append(entry)
	return result


## The newest `count` alerts, newest first.
func latest(count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(entries.size() - 1, maxi(entries.size() - 1 - count, -1), -1):
		result.append(entries[i])
	return result
