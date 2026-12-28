class_name TankPanel
extends PanelContainer
## Bottom-left panel for the player's own tank, between two upright gauges:
## hull plates on the left, ammo shells on the right. A header with the vehicle
## state and the hull points, a line with the ground and altitude, a line with the mines and the
## cockpit key (or what is running low), cargo when carried, and one line naming
## the weapons and saying plainly whether each fires now and, if not, why
## (reloading, no ammo, target out of range or too close; see weapon_state()).
## Hull and ammo blink when low. A respawn countdown while destroyed.

## Weapon slot levels (weapon_state()).
enum Level { READY, CAUTION, BLOCKED }

## Below this hull ratio the plates turn amber (PHOSPHOR at or above it).
const HULL_CAUTION := 0.5
## Below this hull ratio the plates turn red and blink.
const LOW_HULL := 0.25
## Ammo for fewer than this many main-gun shots counts as low.
const LOW_AMMO_SHOTS := 3
## Least width (px) of the panel: it fits two ready weapons, so the panel keeps
## its size while they reload.
const PANEL_WIDTH := 226.0
## Most letters kept of a one-word weapon name on the weapons line.
const MAX_SHORT_WORD := 6

## Vehicle state: the name, then " · ON FOOT" / " · DISGUISED" as they apply.
var _header: HudHeader
## Terrain and altitude (small line; warns on slow ground).
var _ground: Label
## Mines and the cockpit key, or a warning, or the respawn countdown.
var _info: Label
var _hull := HullStack.new()
var _ammo := AmmoStack.new()
var _cargo := StatBar.new("CARGO", Color(0.75, 0.7, 0.55))
## Row naming the primary and the secondary weapon.
var _weapons: HBoxContainer
var _primary: Label
var _separator: Label
var _secondary: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = PANEL_WIDTH
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	row.add_child(_hull)
	row.add_child(column)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_ammo)
	_header = HudHeader.new()
	column.add_child(_header)
	_ground = HudTheme.label("", true, HudTheme.DIM_COLOR)
	column.add_child(_ground)
	_info = HudTheme.label("", true, HudTheme.DIM_COLOR)
	column.add_child(_info)
	column.add_child(_cargo)
	_weapons = HBoxContainer.new()
	_weapons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_weapons)
	_primary = HudTheme.label("", true)
	_separator = HudTheme.label(" · ", true, HudTheme.DIM_COLOR)
	_secondary = HudTheme.label("", true)
	for label in [_primary, _separator, _secondary]:
		_weapons.add_child(label)


func _process(_delta: float) -> void:
	var unit := get_tree().get_first_node_in_group(Unit.PLAYER_GROUP) as Unit
	var alive := is_instance_valid(unit)
	_hull.visible = alive
	_ammo.visible = alive and unit.ammo != null
	_cargo.visible = alive and unit.cargo != null and unit.cargo.amount > 0.0
	_ground.visible = alive
	_weapons.visible = alive
	if not alive:
		_header.title = "DESTROYED"
		_header.color = HudTheme.WARNING
		_header.note = ""
		_info.text = "respawn in %.1f s" % _respawn_time() if _comes_back() else ""
		_info.add_theme_color_override("font_color", HudTheme.WARNING)
		return
	var title := unit.stats.display_name.to_upper()
	if unit.stats.on_foot:
		title += " · ON FOOT"
	if unit.disguise_team >= 0:
		title += " · DISGUISED"
	_header.title = title
	_header.color = HudTheme.ACCENT
	_header.note = "%d/%d" % [ceili(unit.health.current - 0.01), roundi(unit.health.max_health)]
	_update_ground(unit)
	var blink := fmod(Time.get_ticks_msec() / 1000.0, 0.8) < 0.5
	var ratio: float = unit.health.ratio()
	var low_hull := ratio < LOW_HULL
	var hull_color := HudTheme.PHOSPHOR if ratio >= HULL_CAUTION else HudTheme.ACCENT
	_hull.set_level(ratio, HudTheme.WARNING if low_hull and blink else hull_color)
	var low_ammo := false
	if unit.ammo:
		var shot_cost := unit.primary.data.ammo_cost if unit.primary and unit.primary.data else 0.0
		low_ammo = shot_cost > 0.0 and unit.ammo.current < shot_cost * LOW_AMMO_SHOTS
		_ammo.set_level(unit.ammo.current / unit.ammo.max_ammo,
			HudTheme.WARNING if low_ammo and blink else HudTheme.ACCENT)
	var warning := low_warning(low_hull, low_ammo, Foundry.of_team(get_tree(), unit.team) != null)
	_info.text = warning if warning != "" else _info_text(unit)
	_info.add_theme_color_override("font_color", HudTheme.WARNING if warning != "" else HudTheme.DIM_COLOR)
	if unit.cargo:
		_cargo.set_values(unit.cargo.amount, unit.cargo.capacity,
			"FULL" if unit.cargo.is_full() else "")
	var aim: Vector2 = unit.controller.aim_point if unit.controller else Vector2.INF
	var primary_shown := _show_weapon(_primary, unit.primary, unit.ammo, aim)
	var secondary_shown := _show_weapon(_secondary, unit.secondary, unit.ammo, aim)
	_separator.visible = primary_shown and secondary_shown


## Fills the ground line for the living `unit`: terrain and altitude. The line
## warns while the terrain slows the tank.
func _update_ground(unit: Unit) -> void:
	_ground.text = unit.terrain.display_name if unit.terrain else "Open ground"
	var field := Terrain.heights(get_tree())
	if field and not field.is_flat():
		_ground.text += " · alt %+d m" % roundi(field.height_at(unit.global_position) * 0.1)
	var slowed := unit.terrain != null and unit.terrain.speed_multiplier < 1.0
	_ground.add_theme_color_override("font_color", HudTheme.WARNING if slowed else HudTheme.DIM_COLOR)


## The mines of the living `unit`'s team and the key to get out or in.
func _info_text(unit: Unit) -> String:
	if unit.stats.on_foot:
		var respawner := Respawner.following(unit)
		var left := respawner.recall_left() if respawner else INF
		if is_finite(left):
			return "new tank in %d s" % ceili(left) if left > 0.0 else KeyBindings.fill("{hop_out} new tank")
		return KeyBindings.fill("{hop_out} in")
	var mines := "mines %d/%d" % [Mine.count(get_tree(), unit.team), Mine.limit_for(get_tree(), unit.team)]
	return mines + (KeyBindings.fill(" · {hop_out} out") if unit.cockpit else "")


## What is running low and what to do about it; empty when nothing is.
## `has_base`: there is a Foundry to go back to.
static func low_warning(low_hull: bool, low_ammo: bool, has_base := true) -> String:
	if low_hull and low_ammo:
		return "HULL LOW · AMMO LOW"
	var advice := " · back to base" if has_base else ""
	if low_hull:
		return "HULL LOW" + advice
	return "AMMO LOW" + advice if low_ammo else ""


## Shows `weapon` as a coloured "MG READY" label (see weapon_state()); hides it
## when the slot is empty. Returns whether the label is shown.
func _show_weapon(label: Label, weapon: WeaponComponent, ammo: AmmoComponent, aim: Vector2) -> bool:
	label.visible = weapon != null and weapon.data != null
	if not label.visible:
		return false
	var state := weapon_state(weapon, ammo, aim)
	label.text = "%s %s" % [short_label(weapon.data.display_name), state.short]
	label.add_theme_color_override("font_color", [HudTheme.PHOSPHOR, HudTheme.ACCENT, HudTheme.WARNING][state.level])
	return true


## Whether `weapon` fires now and why not: {text, short, level (Level)}. `text`
## is the full reason, `short` the one for the weapons line. Out of range or
## too close still fires (the shot falls short or long), so it's a caution.
static func weapon_state(weapon: WeaponComponent, ammo: AmmoComponent, aim: Vector2) -> Dictionary:
	var data := weapon.data
	if ammo != null and ammo.current < data.ammo_cost:
		return {text = "NO AMMO", short = "NO AMMO", level = Level.BLOCKED}
	if weapon.cooldown > 0.0:
		return {text = "RELOAD %.1f s" % weapon.cooldown, short = "%.1fs" % weapon.cooldown, level = Level.BLOCKED}
	if aim != Vector2.INF:
		var distance := weapon.global_position.distance_to(aim)
		if distance > data.projectile_range * weapon.range_multiplier:
			return {text = "OUT OF RANGE", short = "RANGE", level = Level.CAUTION}
		if data.lobbed and distance < data.min_range:
			return {text = "TOO CLOSE", short = "CLOSE", level = Level.CAUTION}
	return {text = "READY", short = "READY", level = Level.READY}


## Compact weapon name for the weapons line: the initials of several words
## ("Machine Gun" -> "MG"); one word in capitals, cut to MAX_SHORT_WORD letters
## ("Cannon" -> "CANNON", "Rockets" -> "ROCKET").
static func short_label(weapon_name: String) -> String:
	var words := weapon_name.split(" ", false)
	if words.size() > 1:
		var initials := ""
		for word in words:
			initials += word.substr(0, 1)
		return initials.to_upper()
	return weapon_name.to_upper().substr(0, MAX_SHORT_WORD)


## Whether the player gets a new tank (in some missions they don't).
func _comes_back() -> bool:
	var respawner := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
	return respawner == null or respawner.respawn


func _respawn_time() -> float:
	var sync := NetSync.of(get_tree())
	if sync and NetSession.is_guest(get_tree()):
		return sync.respawn_time
	var respawner := get_tree().get_first_node_in_group(Respawner.PLAYER_GROUP) as Respawner
	return respawner.time_left() if respawner else 0.0
