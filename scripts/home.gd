extends Control

signal start_requested(mode: String)
signal controls_requested

const STANDARD_MODES: Array[Dictionary] = [
	{"id": "story", "name": "故事模式", "detail": "5 關後挑戰最終 BOSS"},
	{"id": "endless", "name": "無盡模式", "detail": "每 10 關一場 BOSS，生命有限"},
	{"id": "no_life", "name": "無欠模式", "detail": "每 10 關一場 BOSS，無限生命"}
]

var modes: Array[Dictionary] = []
var selected_mode := "story"
var star_points: Array[Vector2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	modes = STANDARD_MODES.duplicate(true)
	if not _is_mobile():
		modes.append({"id": "versus", "name": "雙人對戰", "detail": "分屏生存競賽｜P1 WASD + B　P2 方向鍵 + 2"})
	for i in range(28):
		star_points.append(Vector2(fmod(float(i * 79 + 41), 520.0), fmod(float(i * 137 + 93), 950.0)))
	queue_redraw()


func _is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _mode_rect(index: int) -> Rect2:
	var card_height := 55.0 if not _is_mobile() else 60.0
	var gap := 8.0 if not _is_mobile() else 9.0
	var top := size.y * 0.39 if not _is_mobile() else size.y * 0.405
	return Rect2(30.0, top + float(index) * (card_height + gap), size.x - 60.0, card_height)


func _start_rect() -> Rect2:
	return Rect2(size.x * 0.17, size.y * (0.66 if not _is_mobile() else 0.645), size.x * 0.66, 57.0)


func _controls_rect() -> Rect2:
	return Rect2(size.x * 0.24, size.y * (0.73 if not _is_mobile() else 0.715), size.x * 0.52, 44.0)


func _draw_center(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var text_width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - text_width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for point in star_points:
		draw_circle(point, 1.5, Color("3e73b4"))
	for y in range(130, int(size.y), 110):
		draw_line(Vector2(20, y), Vector2(size.x - 20, y), Color(0.16, 0.4, 0.78, 0.17), 1.0)

	_draw_center("除錯小英雄", size.y * 0.205, 42, Color("e5fbff"))
	_draw_center("STG  •  DEADLINE DEBUG RUN", size.y * 0.255, 15, Color("ffd34d"))
	_draw_center("作業明天就要交，清除錯誤訊息！", size.y * 0.31, 18, Color("b5c9db"))

	for i in range(modes.size()):
		var rect := _mode_rect(i)
		var chosen: bool = str(modes[i]["id"]) == selected_mode
		draw_rect(rect, Color("12314a") if chosen else Color("0c2035"))
		draw_rect(rect, Color("ffd34d") if chosen else Color("35547f"), false, 2.0 if chosen else 1.0)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, Vector2(rect.position.x + 18, rect.position.y + 25), modes[i]["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("e8fbff"))
			draw_string(font, Vector2(rect.position.x + 18, rect.position.y + 45), modes[i]["detail"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12 if not _is_mobile() else 13, Color("9fb7c8"))
		if chosen:
			draw_circle(Vector2(rect.end.x - 24, rect.position.y + 33), 6, Color("ffd34d"))

	var start := _start_rect()
	draw_rect(start, Color("2878e6"))
	draw_rect(start, Color("ffd34d"), false, 2.0)
	_draw_center("開始除錯", start.position.y + 39, 22, Color("fff6dc"))
	var controls := _controls_rect()
	draw_rect(controls, Color("10264a"))
	draw_rect(controls, Color("527cb5"), false, 1.0)
	_draw_center("操作說明", controls.position.y + 30, 16, Color("d8f3f7"))

	_draw_center("鍵盤選模式 ↑↓　Enter 開始　C 操作說明", size.y * 0.805, 13, Color("b9cbd8"))
	_draw_center("移動：↑↓←→／WASD　射擊：空白鍵／Enter　｜　手機拖曳自動射擊", size.y * 0.835, 11, Color("ffd34d"))
	_draw_center("資通四勤 121271008 林文皓", size.y * 0.94, 16, Color("7f9cb0"))
	_draw_center("Godot 程式繪圖・原創合成 BGM／音效　•　Noto Sans TC 粗體依 SIL OFL 授權", size.y * 0.975, 9, Color("668398"))


func _input(event: InputEvent) -> void:
	if (event is InputEventKey and event.pressed) or (event is InputEventScreenTouch and event.pressed):
		AudioManager.play_bgm("menu")
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT]:
			var selected_index := 0
			for i in range(modes.size()):
				if str(modes[i]["id"]) == selected_mode:
					selected_index = i
					break
			selected_index = posmod(selected_index + (1 if event.keycode in [KEY_DOWN, KEY_RIGHT] else -1), modes.size())
			selected_mode = str(modes[selected_index]["id"])
			AudioManager.play_sfx("select")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			AudioManager.play_sfx("click")
			start_requested.emit(selected_mode)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_C:
			AudioManager.play_sfx("click")
			controls_requested.emit()
			get_viewport().set_input_as_handled()
			return
	var pressed := false
	var point := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pressed = true
		point = event.position
	if pressed:
		for i in range(modes.size()):
			if _mode_rect(i).has_point(point):
				selected_mode = modes[i]["id"]
				AudioManager.play_sfx("select")
				queue_redraw()
				return
		if _start_rect().has_point(point):
			AudioManager.play_sfx("click")
			start_requested.emit(selected_mode)
			return
		if _controls_rect().has_point(point):
			AudioManager.play_sfx("click")
			controls_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
