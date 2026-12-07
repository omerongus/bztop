class_name TipsPanel
extends PanelContainer
## Coaching: one short tip at a time under the top bar, plus a "Next:" line
## with the most useful thing to do now. A tip appears only once it is
## relevant (its `when` check, e.g. a Factory exists) and stays until the
## player does what it explains (its `done` check) or, for tips without one,
## until it has been read (READ_TIME; MAX_TIME at most). Tips not relevant yet wait their turn;
## they never appear early. Turned off with the "Tips" toggle in the pause
## menu (project setting gameplay/ui/show_tips).

## Project setting key: whether tips are shown.
const SETTING := "gameplay/ui/show_tips"
## Seconds a tip without a `done` check stays.
const READ_TIME := 14.0
## Seconds a tip stays at least, so it can be read.
const MIN_TIME := 5.0
## Seconds a tip waiting for the player gives up (so one ignored tip doesn't
## block the rest); the Next line keeps nudging.
const MAX_TIME := 45.0
## Bank at or above which the Next line says to spend scrap.
const SPEND_AT := 80

## The tips, in teaching order: text, `when` (check that makes it relevant;
## &"" = from the start) and `done` (check that completes it; &"" = read and go).
const TIPS := [
	["You are BLUE. Protect YOUR FOUNDRY (west) and destroy the ENEMY FOUNDRY (east) to win.", &"", &""],
	["Your Foundry starts PACKED and builds nothing until deployed. Select it (Ctrl+click it, or its button in the army roster below), then H deploys it here, or E drives it to the cursor and deploys there.", &"_packed", &"_deployed"],
	["Scrap is money. Harvesters gather it by themselves: build one with 1. Your tank can also drive over scrap pieces (holds 15) and unload them next to the Foundry.", &"_deployed", &"_has_harvester"],
	["Build from anywhere: 1 Harvester · 2 Scout · 3 Sentry · 4 Constructor · 5 Factory. Tanks need a Factory.", &"_deployed", &"_built_more"],
	["Your Factory rolls out packed: select it and press H (or E) to deploy it.", &"_has_factory", &"_factory_deployed"],
	["The Factory builds every tank: Light, Heavy, Artillery. Tab switches the build menu between your buildings.", &"_factory_deployed", &""],
	["Constructors build Gun Towers (Z), Scrap Silos (C, unload points near the fields) and the Tech Center (T), which unlocks the Factory's Rocket Tank (anti-armor) and Assault Tank.", &"_has_constructor", &""],
	["Command: Q selects your units near you (tap again for more), then E sends them to the cursor. F: follow me · H: hold · G: back to base.", &"_has_army", &"_selected"],
	["Move mode (V): Sweep fights what it meets on the way; Rush races there around slow ground. Hold Alt for the other one.", &"_selected", &""],
	["Artillery shells anything your team can see, over walls: keep a Scout, tank or tower in front as its eyes.", &"_has_artillery", &""],
	["Scrap fields run out (ON MAP, top bar). Then wrecks are the scrap: make the enemy come to you and keep the field.", &"_scrap_low", &""],
	["Space gets you out of your tank (it waits, EMPTY) and into any empty vehicle. On foot you see in first person (Y: top-down); shoot a tank's cockpit hatch (the light dot at its front) with your rifle to kill its crew, then steal it. Tanks run pilots over.", &"_late", &""],
]

## Tips already shown (index -> true).
var _seen := {}
## Index of the tip on screen, or -1.
var _index := -1
## Seconds the current tip has been shown.
var _shown := 0.0
## Seconds since the match started (game time).
var _clock := 0.0
var _label: Label
var _next: Label


static func enabled() -> bool:
	return ProjectSettings.get_setting(SETTING, true)


static func set_enabled(value: bool) -> void:
	ProjectSettings.set_setting(SETTING, value)


## Group of the panel (the alert feed stays below it).
const GROUP := &"tips_panel"


func _ready() -> void:
	add_to_group(GROUP)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudTheme._box(HudTheme.PANEL_COLOR, HudTheme.ACCENT, 4.0))
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	_label = HudTheme.label("", false, HudTheme.TEXT_COLOR)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(460, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_label)
	_next = HudTheme.label("", true, HudTheme.ACCENT)
	_next.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_next)


## Narrows the tip text to fit in `width` px (Hud layout).
func set_max_width(width: float) -> void:
	var target := clampf(width - 20.0, 240.0, 460.0)
	if not is_equal_approx(_label.custom_minimum_size.x, target):
		_label.custom_minimum_size.x = target
		reset_size()


func _process(delta: float) -> void:
	if not enabled():
		visible = false
		return
	_clock += delta  # scaled by game speed; stops while paused
	_shown += delta
	if _index >= 0:
		var done: StringName = TIPS[_index][2]
		var finished: bool = _shown >= READ_TIME if done == &"" \
			else _shown >= MAX_TIME or (_shown >= MIN_TIME and call(done))
		if finished:
			_index = -1
	if _index < 0:
		_index = _next_tip()
		_shown = 0.0
	_label.visible = _index >= 0
	if _index >= 0:
		_seen[_index] = true
		_label.text = "TIP  ·  %s" % TIPS[_index][0]
	_next.text = next_step()
	_next.visible = _next.text != ""
	visible = _label.visible or _next.visible


## The first tip not shown yet whose `when` holds and whose `done` doesn't
## already (a tip about something the player has done is skipped), or -1.
func _next_tip() -> int:
	for i in TIPS.size():
		if _seen.has(i):
			continue
		var when: StringName = TIPS[i][1]
		var done: StringName = TIPS[i][2]
		if (when == &"" or call(when)) and (done == &"" or not call(done)):
			return i
	return -1


## The most useful thing to do now, as a short line ("" = nothing pressing).
func next_step() -> String:
	var tree := get_tree()
	var team := Hud.player_team(tree)
	var foundry := Foundry.of_team(tree, team)
	if foundry == null:
		return ""
	if foundry.mode == MobileBuilding.Mode.PACKED:
		return "NEXT: deploy your Foundry (select it, H)"
	if not foundry.is_deployed():
		return ""
	var factory := Factory.of_team(tree, team)
	if factory and factory.mode == MobileBuilding.Mode.PACKED:
		return "NEXT: deploy your Factory (select it, H)"
	if not _has_harvester() and not _queued(foundry, "Harvester"):
		return "NEXT: build a Harvester (1)"
	var economy := Economy.of(tree)
	var scrap := economy.get_scrap(team) if economy else 0
	var busy := not foundry.production.items.is_empty() or (factory != null and not factory.production.items.is_empty())
	if scrap >= SPEND_AT and not busy:
		if factory == null:
			return "NEXT: %d scrap to spend: a Factory (5) builds tanks" % scrap
		return "NEXT: %d scrap to spend: build units (number keys, Tab: building)" % scrap
	return ""


func _queued(building: MobileBuilding, display_name: String) -> bool:
	for item in building.production.items:
		if item.display_name == display_name:
			return true
	return false


func _count_own(predicate: Callable) -> int:
	var team := Hud.player_team(get_tree())
	var count := 0
	for node in get_tree().get_nodes_in_group(Unit.ALL_GROUP):
		var unit := node as Unit
		if unit and unit.team == team and predicate.call(unit):
			count += 1
	return count


func _packed() -> bool:
	var foundry := Foundry.of_team(get_tree(), Hud.player_team(get_tree()))
	return foundry != null and foundry.mode == MobileBuilding.Mode.PACKED


func _has_harvester() -> bool:
	return _count_own(func(u: Unit): return u.controller is HarvesterController) > 0


func _built_more() -> bool:
	return _count_own(func(u: Unit): return not u.is_player_controlled() and not u is MobileBuilding and not u.controller is HarvesterController) > 0


func _has_factory() -> bool:
	return Factory.of_team(get_tree(), Hud.player_team(get_tree())) != null


func _factory_deployed() -> bool:
	var factory := Factory.of_team(get_tree(), Hud.player_team(get_tree()))
	return factory != null and factory.is_deployed()


func _has_constructor() -> bool:
	return _count_own(func(u: Unit): return u.controller is ConstructorController) > 0


func _has_artillery() -> bool:
	return _count_own(func(u: Unit): return u.controller is ArtilleryController) > 0


func _has_army() -> bool:
	return _count_own(func(u: Unit): return u.is_armed() and u.is_mobile() and u.controller is UnitAIController and not u is MobileBuilding) >= 2


func _scrap_low() -> bool:
	return ScrapPickup.total_on_map(get_tree()) <= 150


func _late() -> bool:
	return _clock >= 150.0


func _deployed() -> bool:
	var foundry := Foundry.of_team(get_tree(), Hud.player_team(get_tree()))
	return foundry == null or foundry.mode != MobileBuilding.Mode.PACKED


func _selected() -> bool:
	var selection := SelectionManager.of(get_tree())
	return selection != null and not selection.get_selected().is_empty()
