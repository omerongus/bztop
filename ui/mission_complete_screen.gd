class_name MissionCompleteScreen
extends CanvasLayer
## Shown when a mission ends (TutorialDirector): complete (the story line,
## next mission, replay, main menu) or failed (the reason, retry, main menu),
## with the side goals and which of them were done.

## Seconds before showing (let the last message be read).
const SHOW_DELAY := 1.0
## Seconds before showing a failure (let the explosion play).
const FAIL_DELAY := 1.5
## Width (px) of the story line and the reason before they wrap.
const TEXT_WIDTH := 420.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	visible = false
	_connect.call_deferred()


func _connect() -> void:
	var director := TutorialDirector.of(get_tree())
	if director:
		director.mission_completed.connect(_on_completed)
		director.mission_failed.connect(_on_failed)


func _on_completed(mission: TutorialMission) -> void:
	await get_tree().create_timer(SHOW_DELAY).timeout
	var director := TutorialDirector.of(get_tree())
	if director == null:
		return
	var box := MenuPanel.build(self, "MISSION COMPLETE")
	(box.get_node("Title") as Label).add_theme_color_override("font_color", HudTheme.PHOSPHOR)
	_add_info(box, director, mission)
	if mission.outro != "":
		var story := HudTheme.label(mission.outro, false, HudTheme.TEXT_COLOR)
		story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		story.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
		story.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(story)
	_add_side_goals(box, director)
	var index := director.index
	if index + 1 < director.mission_count():
		var next := director.mission_at(index + 1)
		MenuPanel.add_button(box, "Next: %s" % next.title, func(): director.start_mission(index + 1))
	else:
		MenuPanel.add_button(box, "Play a match", func():
			get_tree().paused = false
			get_tree().change_scene_to_file(MapCatalog.selected().path))
	MenuPanel.add_button(box, "Replay", func(): director.start_mission(index))
	_add_menu_button(box)
	visible = true
	get_tree().paused = true


func _on_failed(mission: TutorialMission) -> void:
	await get_tree().create_timer(FAIL_DELAY).timeout
	_show_failed(mission)


func _show_failed(mission: TutorialMission) -> void:
	var director := TutorialDirector.of(get_tree())
	if director == null:
		return
	var box := MenuPanel.build(self, "MISSION FAILED")
	(box.get_node("Title") as Label).add_theme_color_override("font_color", HudTheme.WARNING)
	_add_info(box, director, mission)
	var reason := HudTheme.label(director.fail_reason, false, HudTheme.TEXT_COLOR)
	reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
	reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(reason)
	_add_side_goals(box, director)
	var index := director.index
	MenuPanel.add_button(box, "Retry", func(): director.start_mission(index))
	_add_menu_button(box)
	visible = true
	get_tree().paused = true


## "FIRST CONTACT 2/4: Dig In" under the title.
func _add_info(box: VBoxContainer, director: TutorialDirector, mission: TutorialMission) -> void:
	var info := HudTheme.label("%s: %s" % [director.mission_label(), mission.title], true, HudTheme.DIM_COLOR)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)


func _add_side_goals(box: VBoxContainer, director: TutorialDirector) -> void:
	for goal in director.side_goals():
		var done := goal in director.side_done
		var line := HudTheme.label(TutorialPanel.side_text(goal, done), true, HudTheme.PHOSPHOR if done else HudTheme.DIM_COLOR)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(TEXT_WIDTH, 0)
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(line)


func _add_menu_button(box: VBoxContainer) -> void:
	MenuPanel.add_button(box, "Main menu", func():
		get_tree().paused = false
		get_tree().change_scene_to_file(MainMenu.SCENE))
