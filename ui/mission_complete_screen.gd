class_name MissionCompleteScreen
extends CanvasLayer
## Shown when a tutorial mission is done (TutorialDirector.mission_completed):
## next mission, replay or main menu.

## Seconds before showing (let the last message be read).
const SHOW_DELAY := 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 60
	visible = false
	_connect.call_deferred()


func _connect() -> void:
	var director := TutorialDirector.of(get_tree())
	if director:
		director.mission_completed.connect(_on_completed)


func _on_completed(mission: TutorialMission) -> void:
	await get_tree().create_timer(SHOW_DELAY).timeout
	var director := TutorialDirector.of(get_tree())
	var index := director.index if director else 0
	var box := MenuPanel.build(self, "MISSION COMPLETE")
	(box.get_node("Title") as Label).add_theme_color_override("font_color", HudTheme.PHOSPHOR)
	var info := HudTheme.label("Training %d: %s" % [index + 1, mission.title], true, HudTheme.DIM_COLOR)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(info)
	if index + 1 < TutorialCatalog.MISSIONS.size():
		var next := TutorialCatalog.mission(index + 1)
		MenuPanel.add_button(box, "Next: %s" % next.title, func(): TutorialCatalog.start(get_tree(), index + 1))
	else:
		MenuPanel.add_button(box, "Play a match", func():
			get_tree().paused = false
			get_tree().change_scene_to_file(MapCatalog.selected().path))
	MenuPanel.add_button(box, "Replay", func(): TutorialCatalog.start(get_tree(), index))
	MenuPanel.add_button(box, "Main menu", func():
		get_tree().paused = false
		get_tree().change_scene_to_file(MainMenu.SCENE))
	visible = true
	get_tree().paused = true
