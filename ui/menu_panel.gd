class_name MenuPanel
## Builds a centred menu (dimmed background, bezelled terminal with a stencil
## title, buttons, CRT overlay) in code, shared by the pause, end, mission and
## online screens.


## Adds the menu under `parent` and returns the VBox to put buttons into.
static func build(parent: Node, title: String) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.color = Color(0, 0.015, 0.005, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.theme = HudTheme.get_theme()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.custom_minimum_size = Vector2(300, 0)
	margin.add_child(box)
	var label := Label.new()
	label.name = "Title"
	label.text = title
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", HudTheme.title_font())
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", HudTheme.ACCENT)
	box.add_child(label)
	var rule := ColorRect.new()
	rule.color = Color(HudTheme.ACCENT, 0.6)
	rule.custom_minimum_size = Vector2(0, 2)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(rule)
	parent.add_child(CrtOverlay.new())
	return box


## A Quit button, left out in the browser (a web game can't close its tab).
static func add_quit_button(box: VBoxContainer, tree: SceneTree) -> void:
	if not OS.has_feature("web"):
		add_button(box, "Quit", func(): tree.quit())


static func add_button(box: VBoxContainer, text: String, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.theme_type_variation = HudTheme.MENU_BUTTON
	button.text = text
	button.pressed.connect(on_pressed)
	box.add_child(button)
	return button
