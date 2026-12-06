class_name TipsPanel
extends PanelContainer
## First-minutes coaching: one short tip at a time under the top bar. Each tip
## stays until the player does what it explains (or a timeout passes), then
## the next one appears. Turned off with the "Tips" toggle in the pause menu
## (project setting gameplay/ui/show_tips).

## Project setting key: whether tips are shown.
const SETTING := "gameplay/ui/show_tips"
## Seconds a tip stays at most when the player doesn't act on it.
const TIMEOUT := 22.0
## Seconds a tip stays at least, so it can be read.
const MIN_TIME := 5.0

## The tips, in order: text, the name of the check that completes it, and
## optionally `true` when the tip waits for it (no timeout).
const TIPS := [
	["You are BLUE. Protect YOUR FOUNDRY (west) and destroy the ENEMY FOUNDRY (east) to win.", &""],
	["Your Foundry starts PACKED and builds nothing until deployed. Select it (Ctrl+click it, or its button in the army roster below), then H deploys it here, or E drives it to the cursor and deploys there.", &"_deployed", true],
	["Scrap is money. Drive your tank over yellow scrap (it holds 15) and unload it next to your Foundry.", &"_delivered"],
	["Build from anywhere: 1 Harvester (gathers scrap by itself) · 2 Scout · 3 Sentry · 4 Constructor · 5 Factory. Tanks need a Factory.", &"_built"],
	["The Factory rolls out packed: select it and press H (or E) to deploy it. It builds every tank: Light, Heavy, Artillery; Tab switches the build menu between your buildings.", &""],
	["Constructors build Gun Towers (Z), Scrap Silos (C, unload points near the fields) and the Tech Center (T), which unlocks the Factory's Rocket Tank (anti-armor) and Assault Tank.", &""],
	["Artillery shells anything your team can see, over walls: keep a Scout, tank or tower in front as its eyes.", &""],
	["Move mode (V): Sweep fights what it meets on the way; Rush races there around slow ground. Hold Alt for the other one.", &""],
	["Command: Q selects units near you (tap again for more), then E sends them to the cursor.", &"_selected"],
	["Space gets you out of your tank (it waits, EMPTY) and into any empty vehicle. On foot you see in first person (Y: top-down); shoot a tank's cockpit hatch (the light dot at its front) with your rifle to kill its crew, then steal it: its team ignores you until you attack. Watch out: tanks run pilots over.", &""],
	["Scrap fields run out (ON MAP, top bar). Then destroyed units are the scrap: wrecks drop their cost.", &""],
]

## Index of the tip on screen.
var _index := 0
## Seconds the current tip has been shown.
var _shown := 0.0
## Player scrap when the current tip appeared (for _delivered / _built).
var _scrap_at_start := 0
var _label: Label


static func enabled() -> bool:
	return ProjectSettings.get_setting(SETTING, true)


static func set_enabled(value: bool) -> void:
	ProjectSettings.set_setting(SETTING, value)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_stylebox_override("panel", HudTheme._box(Color(0.05, 0.08, 0.1, 0.8), HudTheme.ACCENT, 4.0))
	_label = HudTheme.label("", false, HudTheme.TEXT_COLOR)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(460, 0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_label)
	_show(0)


func _process(delta: float) -> void:
	if _index >= TIPS.size() or not enabled():
		visible = false
		return
	_shown += delta  # scaled by game speed; stops while paused
	var check: StringName = TIPS[_index][1]
	var done_by_player: bool = check != &"" and call(check)
	var waits: bool = TIPS[_index].size() > 2 and TIPS[_index][2]
	if (_shown >= TIMEOUT and not waits) or (done_by_player and _shown >= MIN_TIME):
		_show(_index + 1)
	visible = _index < TIPS.size()


func _show(index: int) -> void:
	_index = index
	_shown = 0.0
	var economy := Economy.of(get_tree())
	_scrap_at_start = economy.get_scrap(Hud.player_team(get_tree())) if economy else 0
	if _index < TIPS.size():
		_label.text = "TIP %d/%d  ·  %s" % [_index + 1, TIPS.size(), TIPS[_index][0]]


func _delivered() -> bool:
	var economy := Economy.of(get_tree())
	var tank := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	# Scrap rose while the tank's hold is empty again: something was unloaded.
	return economy != null and tank != null and tank.cargo != null and tank.cargo.amount == 0 \
			and economy.get_scrap(Hud.player_team(get_tree())) > _scrap_at_start


func _deployed() -> bool:
	var foundry := Foundry.of_team(get_tree(), Hud.player_team(get_tree()))
	return foundry == null or foundry.mode != MobileBuilding.Mode.PACKED


func _built() -> bool:
	var foundry := Foundry.of_team(get_tree(), Hud.player_team(get_tree()))
	return foundry != null and not foundry.production.items.is_empty()


func _selected() -> bool:
	var selection := SelectionManager.of(get_tree())
	return selection != null and not selection.get_selected().is_empty()
