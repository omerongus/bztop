class_name MainMenu
extends Control
## The start screen, a field terminal: the stencilled title; on the left the
## orders (Play, briefing, campaign, endless (solo or online co-op), tutorial, online 1v1, settings, map, Quit); on the right the
## screen they open: the briefing (turning wireframe and match summary), the
## campaign, the endless siege, the training missions or the settings (SettingsPanel). Built in code with the
## HUD theme.

## This menu's scene (the project's main scene; menus return here).
const SCENE := "res://ui/main_menu.tscn"
## Backdrop color.
const BACKGROUND := Color(0.012, 0.022, 0.015)
## Size (px) of the two terminal panels.
const ORDERS_SIZE := Vector2(310, 450)
const SCREEN_SIZE := Vector2(470, 450)
## Seconds the briefing takes to type out.
const TYPING_TIME := 0.9

## Pages of the right-hand screen.
enum Page { BRIEFING, TRAINING, SETTINGS, CAMPAIGN, ENDLESS }

var _map_button: Button
## The online lobby (1v1 from the orders, co-op from the endless page).
var _online: OnlinePanel
var _header: HudHeader
## Right-hand pages, indexed by Page.
var _pages: Array[Control] = []
var _page := Page.BRIEFING
## Typed-out match summary of the briefing.
var _report: Label


func _ready() -> void:
	SettingsStore.load_saved()
	get_tree().paused = false
	theme = HudTheme.get_theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	center.add_child(column)
	column.add_child(StencilTitle.new(BACKGROUND))
	var subtitle := HudTheme.label("HOVERTANK COMMAND  ·  SCRAP IS WAR", false, HudTheme.ACCENT)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(subtitle)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	column.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var screen := _panel(row, SCREEN_SIZE)
	var orders := _panel(row, ORDERS_SIZE)
	row.move_child(orders.get_parent(), 0)
	var online_panel := OnlinePanel.new()
	_online = online_panel
	add_child(online_panel)

	orders.add_child(HudHeader.new("ORDERS"))
	var play := _order(orders, "PLAY", _play, 22)
	_order(orders, "BRIEFING", _show_page.bind(Page.BRIEFING), 18)
	_order(orders, "CAMPAIGN", _show_page.bind(Page.CAMPAIGN), 18)
	_order(orders, "ENDLESS", _show_page.bind(Page.ENDLESS), 18)
	_order(orders, "TUTORIAL", _show_page.bind(Page.TRAINING), 18)
	_order(orders, "ONLINE 1v1", online_panel.open, 18)
	_order(orders, "SETTINGS", _show_page.bind(Page.SETTINGS), 18)
	_map_button = _order(orders, "", _next_map)
	var map_hint := HudTheme.label("click to switch map", true, HudTheme.DIM_COLOR)
	orders.add_child(map_hint)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	orders.add_child(spacer)
	if not OS.has_feature("web"):  # a web game can't close its tab
		_order(orders, "Quit", func(): get_tree().quit())

	_header = HudHeader.new()
	screen.add_child(_header)
	_pages = [_briefing_page(), _training_page(), SettingsPanel.new(), _campaign_page(), _endless_page()]
	for page in _pages:
		page.size_flags_vertical = Control.SIZE_EXPAND_FILL
		screen.add_child(page)
	add_child(CrtOverlay.new())
	move_child(online_panel, -1)  # the lobby opens over everything

	_refresh()
	# Newcomers land on the training list.
	_page = Page.TRAINING if TutorialCatalog.completed() < TutorialCatalog.MISSIONS.size() else Page.BRIEFING
	_apply_page()
	play.grab_focus()
	NetAutoconnect.start_from_args(get_tree())  # test helper: --net-host= / --net-join=


## A bezelled panel in `row`; returns its content column.
func _panel(row: HBoxContainer, min_size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = min_size
	panel.add_theme_stylebox_override("panel", HudTheme._box(HudTheme.PANEL_COLOR, HudTheme.PHOSPHOR, 10.0))
	row.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	return box


## A left-aligned menu entry with a terminal prompt.
func _order(box: VBoxContainer, text: String, on_pressed: Callable, font_size := 0) -> Button:
	var button := MenuPanel.add_button(box, "> " + text, on_pressed)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if font_size > 0:
		button.add_theme_font_size_override("font_size", font_size)
	return button


func _briefing_page() -> Control:
	var page := VBoxContainer.new()
	var tank := WireframeTank.new()
	tank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tank)
	_report = HudTheme.label()
	_report.custom_minimum_size = Vector2(0, 112)
	page.add_child(_report)
	return page


func _training_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	for i in TutorialCatalog.MISSIONS.size():
		var index := i
		var done := i < TutorialCatalog.completed()
		var label := "%d. %s%s" % [i + 1, TutorialCatalog.mission(i).title, "   [done]" if done else ""]
		var button := MenuPanel.add_button(page, label, func(): TutorialCatalog.start(get_tree(), index))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if done:
			button.add_theme_color_override("font_color", HudTheme.DIM_COLOR)
	var tank := WireframeTank.new()
	tank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tank)
	return page


## The campaign's missions: done ones dimmed, locked ones (after the next to
## play) disabled.
func _campaign_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	var intro := HudTheme.label("Core Guard salvage wing, Shattered Basin. Survey teams have stopped reporting.",
		false, HudTheme.TEXT_COLOR)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(intro)
	for i in CampaignCatalog.MISSIONS.size():
		var index := i
		var done := i < CampaignCatalog.completed()
		var locked := not CampaignCatalog.unlocked(i)
		var mission := CampaignCatalog.mission(i)
		var label := "%d. %s%s" % [i + 1, mission.title, "   [done]" if done else "   [locked]" if locked else ""]
		var button := MenuPanel.add_button(page, label, func(): CampaignCatalog.start(get_tree(), index))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = locked
		button.tooltip_text = mission.briefing
		if done:
			button.add_theme_color_override("font_color", HudTheme.DIM_COLOR)
	var tank := WireframeTank.new()
	tank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tank)
	return page


## The endless siege: what it is, the best run, and the order to start one.
func _endless_page() -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	var intro := HudTheme.label("The Brood never stop coming. Hold a generated sector against waves that "
		+ "keep growing. Scrap is finite: live off the wrecks.", false, HudTheme.TEXT_COLOR)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(intro)
	var best := "BEST RUN: none yet"
	if RunState.best_waves() > 0:
		best = "BEST RUN: %d waves, sector %d" % [RunState.best_waves(), RunState.best_sector()]
	page.add_child(HudTheme.label(best, false, HudTheme.ACCENT))
	var start := MenuPanel.add_button(page, "> START SOLO RUN", func(): RunState.start(get_tree()))
	start.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var coop := MenuPanel.add_button(page, "> CO-OP ONLINE  (shared base)", func(): _online.open(true))
	coop.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tank := WireframeTank.new()
	tank.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(tank)
	return page


## Opens `page` on the right-hand screen.
func _show_page(page: Page) -> void:
	_page = page
	_apply_page()


func _apply_page() -> void:
	_refresh()
	for i in _pages.size():
		_pages[i].visible = i == _page
	_header.title = ["BRIEFING", "TRAINING MISSIONS", "SETTINGS", "CAMPAIGN: " + CampaignCatalog.TITLE.to_upper(), "ENDLESS SIEGE"][_page]
	if _page == Page.BRIEFING:
		_type_report()


## Prints the briefing out like a terminal.
func _type_report() -> void:
	_report.visible_ratio = 0.0
	create_tween().tween_property(_report, "visible_ratio", 1.0, TYPING_TIME)


func _play() -> void:
	get_tree().change_scene_to_file(MapCatalog.selected().path)


func _next_map() -> void:
	ProjectSettings.set_setting(MapCatalog.SETTING, MapCatalog.next_after(MapCatalog.selected().path).path)
	SettingsStore.save()
	_show_page(Page.BRIEFING)


func _refresh() -> void:
	var map := MapCatalog.selected()
	_map_button.text = "> Map: %s" % map.name
	_report.text = "\n".join([
		"> SECTOR ......... %s" % MapCatalog.label(map),
		"> OBJECTIVE ...... destroy the Red Foundry",
		"> SCRAP .......... finite. Hold the fields.",
		"> OPPOSITION ..... %s" % CommanderDifficulty.current().display_name,
		"> READY_",
	])
