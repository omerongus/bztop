@tool
class_name ProductionQueue
extends Node
## A building's build queue. Orders are paid when queued, built one at a time
## in order, and refunded in full when cancelled.

## Emitted whenever the queue's contents change (queued, cancelled, finished).
signal queue_changed
## Emitted when the order at the front finishes; the owner spawns the result.
signal item_finished(item: BuildableData)

## Most orders that can wait in the queue (including the one in production).
@export var max_size := 5

## Team that pays for the orders.
var team: Team.Id = Team.Id.BLUE
## Bank the orders are paid from. Found in the tree when not set (tests set it).
var economy: Economy
## Pending orders; items[0] is in production.
var items: Array[BuildableData] = []
## Seconds of work done on items[0].
var progress := 0.0
## While true nothing is built (e.g. the Foundry is packed); orders still queue.
var paused := false
## Build speed factor (ENDLESS run upgrades): above 1 builds faster.
var speed := 1.0


## Why the last enqueue() failed: "", "full", "scrap", "locked" (see TechTree), "mission"
## (see TutorialDirector.forbids) or "invalid".
var last_error := ""


## Queues and pays for `item`. Returns false (and sets last_error) when it can't.
func enqueue(item: BuildableData) -> bool:
	last_error = ""
	if item == null or item.scene == null:
		last_error = "invalid"
	elif is_inside_tree() and TechTree.locked_by(get_tree(), team, item) != null:
		last_error = "locked"
	elif is_inside_tree() and TutorialDirector.forbids(get_tree(), team, item):
		last_error = "mission"
	elif items.size() >= max_size:
		last_error = "full"
	elif _economy() == null or not _economy().spend(team, item.cost):
		last_error = "scrap"
	if last_error != "":
		return false
	items.append(item)
	queue_changed.emit()
	return true


## Removes the most recently queued order and refunds it. Returns it, or null.
func cancel_last() -> BuildableData:
	return cancel_at(items.size() - 1)


## Removes the order at `index` and refunds it in full. Cancelling the order
## in production (index 0) discards its progress. Returns it, or null.
func cancel_at(index: int) -> BuildableData:
	if index < 0 or index >= items.size():
		return null
	var item: BuildableData = items.pop_at(index)
	if index == 0:
		progress = 0.0
	if _economy():
		_economy().refund(team, item.cost)
	queue_changed.emit()
	return item


func current() -> BuildableData:
	return items[0] if not items.is_empty() else null


## Progress of the order in production, 0..1.
func current_ratio() -> float:
	var item := current()
	return clampf(progress / item.build_time, 0.0, 1.0) if item and item.build_time > 0.0 else 0.0


## Advances the order in production by `delta` seconds (scaled by `speed`)
## and emits item_finished when it completes.
func tick(delta: float) -> void:
	if paused or items.is_empty():
		return
	progress += delta * speed
	if progress >= items[0].build_time:
		var done: BuildableData = items.pop_front()
		progress = 0.0
		queue_changed.emit()
		item_finished.emit(done)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or NetSession.is_guest(get_tree()):
		return  # (online guest: the host builds; NetSync copies the queue)
	tick(delta)


func _economy() -> Economy:
	if economy == null and is_inside_tree():
		economy = Economy.of(get_tree())
	return economy
