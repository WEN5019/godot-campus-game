extends Control

signal offline_requested
signal host_requested(room_code: String)
signal join_requested(room_code: String)
signal back_requested

var page := "branch"
var selected_index := 0
var room_code_entry: LineEdit
var notice := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	randomize()
	room_code_entry = LineEdit.new()
	room_code_entry.placeholder_text = "輸入 6 位房號"
	room_code_entry.max_length = 6
	room_code_entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_code_entry.custom_minimum_size = Vector2(180.0, 50.0)
	room_code_entry.visible = false
	room_code_entry.text_submitted.connect(_join_room)
	add_child(room_code_entry)
	_layout_entry()
	queue_redraw()


func _layout_entry() -> void:
	if room_code_entry == null:
		return
	room_code_entry.position = Vector2(size.x * 0.22, size.y * 0.49)
	room_code_entry.size = Vector2(size.x * 0.56, 48.0)


func _back_rect() -> Rect2:
	return Rect2(size.x * 0.23, size.y * 0.79, size.x * 0.54, 50.0)


func _branch_rect(index: int) -> Rect2:
	return Rect2(34.0, size.y * 0.43 + float(index) * 116.0, size.x - 68.0, 88.0)


func _network_rect(index: int) -> Rect2:
	if index == 0:
		return Rect2(36.0, size.y * 0.35, size.x - 72.0, 70.0)
	if index == 1:
		return Rect2(36.0, size.y * 0.485, size.x - 72.0, 56.0)
	if index == 2:
		return Rect2(36.0, size.y * 0.61, size.x - 72.0, 64.0)
	return _back_rect()


func _activate_branch() -> void:
	AudioManager.play_sfx("click")
	if selected_index == 0:
		offline_requested.emit()
	elif selected_index == 1:
		page = "network"
		selected_index = 0
		notice = ""
		room_code_entry.visible = true
		room_code_entry.release_focus()
		queue_redraw()
	else:
		back_requested.emit()


func _activate_network() -> void:
	AudioManager.play_sfx("click")
	if selected_index == 0:
		var code := "%06d" % randi_range(0, 999999)
		host_requested.emit(code)
	elif selected_index == 1:
		room_code_entry.grab_focus()
		room_code_entry.caret_column = room_code_entry.text.length()
	elif selected_index == 2:
		_join_room()
	else:
		page = "branch"
		selected_index = 1
		notice = ""
		room_code_entry.release_focus()
		room_code_entry.visible = false
		queue_redraw()


func _join_room(submitted: String = "") -> void:
	var code := submitted.strip_edges()
	if code.is_empty():
		code = room_code_entry.text.strip_edges()
	if code.length() != 6 or not code.is_valid_int():
		notice = "請輸入 6 位數字房號"
		AudioManager.play_sfx("hurt")
		queue_redraw()
		return
	AudioManager.play_sfx("click")
	join_requested.emit(code)


func _draw_text(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for i in range(44):
		var x := fmod(float(i * 83 + 17), size.x)
		var y := fmod(float(i * 149 + 29), size.y)
		draw_circle(Vector2(x, y), 1.2, Color("3d70a6"))
	_draw_text("雙人分屏對戰", size.y * 0.20, 34, Color("e5fbff"))
	_draw_text("選擇離線同機或網路房間", size.y * 0.25, 15, Color("ffd34d"))
	var font := get_theme_default_font()
	if page == "branch":
		var titles := ["離線同機", "網路對戰", "返回首頁"]
		var details := ["同一台電腦兩位玩家共用鍵盤", "建立 6 位房號，另一位連線加入", "回到單人模式首頁"]
		for i in range(titles.size()):
			var rect := _branch_rect(i)
			var chosen := i == selected_index
			draw_rect(rect, Color("12314a") if chosen else Color("0c2035"))
			draw_rect(rect, Color("ffd34d") if chosen else Color("35547f"), false, 2.0 if chosen else 1.0)
			if font != null:
				draw_string(font, Vector2(rect.position.x + 20.0, rect.position.y + 34.0), titles[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("e8fbff"))
				draw_string(font, Vector2(rect.position.x + 20.0, rect.position.y + 62.0), details[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("a8bfd7"))
	else:
		var host_rect := _network_rect(0)
		draw_rect(host_rect, Color("12314a") if selected_index == 0 else Color("0c2035"))
		draw_rect(host_rect, Color("ffd34d") if selected_index == 0 else Color("35547f"), false, 2.0 if selected_index == 0 else 1.0)
		_draw_text("建立新房間", host_rect.position.y + 29.0, 18, Color("e8fbff"))
		_draw_text("建立後會顯示 6 位房號，分享給另一位玩家", host_rect.position.y + 52.0, 12, Color("a8bfd7"))
		var field_rect := _network_rect(1)
		draw_rect(field_rect, Color("10264a"))
		draw_rect(field_rect, Color("ffd34d") if selected_index == 1 else Color("41699c"), false, 1.5)
		var join_rect := _network_rect(2)
		draw_rect(join_rect, Color("2878e6") if selected_index == 2 else Color("10264a"))
		draw_rect(join_rect, Color("ffd34d") if selected_index == 2 else Color("41699c"), false, 1.5)
		_draw_text("加入房間", join_rect.position.y + 39.0, 18, Color("fff6dc"))
		var back := _network_rect(3)
		draw_rect(back, Color("10264a") if selected_index == 3 else Color("0c2035"))
		draw_rect(back, Color("ffd34d") if selected_index == 3 else Color("41699c"), false, 1.0)
		_draw_text("返回模式選擇", back.position.y + 32.0, 15, Color("d8e8ff"))
		_draw_text("線上需連接 PeerJS Cloud；房間代碼僅供配對使用。", size.y * 0.73, 11, Color("8da9c9"))
	if not notice.is_empty():
		_draw_text(notice, size.y * 0.88, 13, Color("ff8798"))
	_draw_text("鍵盤 ↑↓選擇／Enter 確認　｜　PeerJS 客戶端依 MIT 授權", size.y * 0.96, 10, Color("6b86a7"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if page == "network":
				page = "branch"
				selected_index = 1
				notice = ""
				room_code_entry.visible = false
				room_code_entry.release_focus()
			else:
				back_requested.emit()
			AudioManager.play_sfx("click")
			queue_redraw()
			return
		if page == "network" and room_code_entry.has_focus():
			return
		var option_count := 3 if page == "branch" else 4
		if event.keycode in [KEY_UP, KEY_DOWN]:
			selected_index = posmod(selected_index + (1 if event.keycode == KEY_DOWN else -1), option_count)
			AudioManager.play_sfx("select")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			get_viewport().set_input_as_handled()
			if page == "branch":
				_activate_branch()
			else:
				_activate_network()
			return
	var point := Vector2.ZERO
	var pressed := false
	if event is InputEventScreenTouch and event.pressed:
		point = event.position
		pressed = true
	if not pressed:
		return
	if page == "branch":
		for i in range(3):
			if _branch_rect(i).has_point(point):
				selected_index = i
				_activate_branch()
				return
	elif _network_rect(0).has_point(point):
		selected_index = 0
		_activate_network()
	elif _network_rect(1).has_point(point):
		selected_index = 1
		_activate_network()
	elif _network_rect(2).has_point(point):
		selected_index = 2
		_activate_network()
	elif _network_rect(3).has_point(point):
		selected_index = 3
		_activate_network()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_entry()
		queue_redraw()
