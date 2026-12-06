extends CanvasLayer
## Placeholder build menu for the player's Foundry: hotkeys 1..N queue the
## Foundry's buildables, X cancels the last order, R moves the rally point to
## the cursor. Works from anywhere on the map.

## Seconds a feedback message (e.g. "not enough scrap") stays visible.
const MESSAGE_TIME := 1.5

## Text output.
@onready var label: Label = $Label
## The player's team (remembered while the player is dead).
var team: Team.Id = Team.Id.BLUE
## Short feedback line shown under the menu.
var _message := ""
## Seconds left for `_message`.
var _message_timer := 0.0


func _ready() -> void:
	EventBus.player_unit_changed.connect(func(u: Node): team = (u as Unit).team if u else team)


func _unhandled_input(event: InputEvent) -> void:
	var foundry := _foundry()
	if foundry == null:
		return
	if event.is_action_pressed("set_rally"):
		var camera := get_viewport().get_camera_2d()
		if camera:
			foundry.set_rally_point(camera.get_global_mouse_position())
			_say("Rally point set")
		return
	if event.is_action_pressed("build_cancel"):
		var item := foundry.production.cancel_last()
		_say("Cancelled %s (+%d)" % [item.display_name, item.cost] if item else "Nothing to cancel")
		return
	for i in foundry.buildables.size():
		var action := "build_%d" % (i + 1)
		if InputMap.has_action(action) and event.is_action_pressed(action):
			var item := foundry.buildables[i]
			if foundry.build(i):
				_say("Queued %s" % item.display_name)
			else:
				_say({"scrap": "Not enough scrap", "full": "Queue is full"}.get(foundry.production.last_error, "Can't build"))
			return


func _process(delta: float) -> void:
	_message_timer -= delta
	var foundry := _foundry()
	if foundry == null:
		label.text = "FOUNDRY DESTROYED"
		return
	var economy := Economy.of(get_tree())
	var lines := ["FOUNDRY   [1-%d] build   [X] cancel   [R] rally" % foundry.buildables.size(),
		"HP %d / %d" % [ceili(foundry.health.current), int(foundry.health.max_health)]]
	for i in foundry.buildables.size():
		var item := foundry.buildables[i]
		var affordable := economy and economy.can_afford(team, item.cost)
		lines.append("%d  %-12s %3d %s" % [i + 1, item.display_name, item.cost, "" if affordable else "(need scrap)"])
	var queue := foundry.production.items
	if queue.is_empty():
		lines.append("Queue: empty")
	else:
		var names := queue.map(func(b): return b.display_name)
		names[0] = "%s %d%%" % [names[0], roundi(foundry.production.current_ratio() * 100.0)]
		lines.append("Queue: " + " | ".join(names))
	if _message_timer > 0.0:
		lines.append(_message)
	label.text = "\n".join(lines)


func _foundry() -> Foundry:
	return Foundry.nearest(get_tree(), team, Vector2.ZERO)


func _say(text: String) -> void:
	_message = text
	_message_timer = MESSAGE_TIME
