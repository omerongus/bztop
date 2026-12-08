class_name OnlinePanel
extends CanvasLayer
## Online 1v1 lobby (main menu ONLINE 1v1): host or join by swapping two
## copy-paste codes through any chat app (NetSession), then the host picks
## the map and starts the match for both.

var _session: NetSession
var _status: Label
## Host / Join buttons.
var _choice: VBoxContainer
## Our code, to send to the other player.
var _code: TextEdit
var _copy_button: Button
## Where the other player's code is pasted.
var _paste: TextEdit
var _paste_button: Button
## Shown once connected: ping, map, start.
var _lobby: VBoxContainer
var _ping: Label
var _map_button: Button
var _start_button: Button
## What the pasted code is for: &"join" (we join) or &"accept" (we host); &"" = not chosen.
var _paste_mode := &""


func _ready() -> void:
	layer = 40
	visible = false
	var box := MenuPanel.build(self, "ONLINE  ·  1v1")
	_status = HudTheme.label("Play a friend over the internet: one hosts, the other joins.", true, HudTheme.DIM_COLOR)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(440, 0)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_status)
	_choice = VBoxContainer.new()
	box.add_child(_choice)
	MenuPanel.add_button(_choice, "HOST A GAME", _host)
	MenuPanel.add_button(_choice, "JOIN A GAME", _join)
	_code = _text_box(box, false)
	_copy_button = MenuPanel.add_button(box, "Copy code", func():
		DisplayServer.clipboard_set(_code.text)
		_copy_button.text = "Copied!")
	_paste = _text_box(box, true)
	if OS.has_feature("web"):
		# The browser clipboard is read late: a paste gives what was read last
		# (often our own code). Asking on focus refreshes it before Ctrl+V.
		_paste.focus_entered.connect(func(): DisplayServer.clipboard_get())
	_paste_button = MenuPanel.add_button(box, "", _on_paste)
	_lobby = VBoxContainer.new()
	box.add_child(_lobby)
	_ping = HudTheme.label("", true, HudTheme.PHOSPHOR)
	_ping.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lobby.add_child(_ping)
	_map_button = MenuPanel.add_button(_lobby, "", _next_map)
	_start_button = MenuPanel.add_button(_lobby, "START MATCH", func(): _session.start_match(MapCatalog.selected().path))
	MenuPanel.add_button(box, "Back", _back)
	_session = NetSession.ensure(get_tree())
	_session.code_ready.connect(_on_code_ready)
	_session.status_changed.connect(func(text: String): _status.text = text)
	_session.connected.connect(_refresh)
	_session.disconnected.connect(_refresh)
	_refresh()


## Shows the lobby.
func open() -> void:
	visible = true
	_refresh()


func _process(_delta: float) -> void:
	if visible and _session.state == NetSession.State.CONNECTED:
		_ping.text = "CONNECTED  ·  ping %s" % ("%d ms" % _session.ping_ms if _session.ping_ms >= 0 else "...")


func _text_box(box: VBoxContainer, editable: bool) -> TextEdit:
	var text_box := TextEdit.new()
	text_box.custom_minimum_size = Vector2(440, 64)
	text_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	text_box.editable = editable
	text_box.placeholder_text = "Paste the other player's code here" if editable else ""
	box.add_child(text_box)
	return text_box


func _host() -> void:
	_paste_mode = &"accept"
	_code.text = ""
	_paste.text = ""
	_session.host()
	_refresh()


func _join() -> void:
	_paste_mode = &"join"
	_code.text = ""
	_paste.text = ""
	_status.text = "Paste the host's code, then press Make reply code."
	_refresh()


func _on_paste() -> void:
	var text := _paste.text.strip_edges()
	if text != "" and text == _code.text:
		_status.text = "That is your own code. Paste the other player's code."
		_paste.text = ""
		return
	if _paste_mode == &"join":
		_session.join(text)
	elif _paste_mode == &"accept":
		_session.accept(text)
	_refresh()


func _on_code_ready(code: String) -> void:
	_code.text = code
	_copy_button.text = "Copy code"
	_refresh()


func _next_map() -> void:
	ProjectSettings.set_setting(MapCatalog.SETTING, MapCatalog.next_after(MapCatalog.selected().path).path)
	SettingsStore.save()
	_refresh()


func _back() -> void:
	_session.close()
	_paste_mode = &""
	_code.text = ""
	_paste.text = ""
	_status.text = "Play a friend over the internet: one hosts, the other joins."
	visible = false


func _refresh() -> void:
	var connected := _session.state == NetSession.State.CONNECTED
	_choice.visible = _paste_mode == &"" and not connected
	_code.visible = _code.text != "" and not connected
	_copy_button.visible = _code.visible
	var joining_now := _paste_mode == &"join" and _session.state == NetSession.State.IDLE
	var hosting_now := _paste_mode == &"accept" and _session.state == NetSession.State.HOSTING and _code.text != ""
	_paste.visible = joining_now or hosting_now
	_paste_button.visible = _paste.visible
	_paste_button.text = "Make reply code" if _paste_mode == &"join" else "Connect"
	_lobby.visible = connected
	_map_button.visible = connected and _session.is_host()
	_start_button.visible = _map_button.visible
	_map_button.text = "Map: %s" % MapCatalog.label(MapCatalog.selected())
