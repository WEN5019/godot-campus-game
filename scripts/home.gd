extends Control

signal start_requested(mode: String, difficulty: String)

const MODE_OPTIONS: Array[Dictionary] = [
	{"id": "story", "name": "故事模式", "detail": "5 關後迎戰 GLITCH"},
	{"id": "endless", "name": "無盡模式", "detail": "每 10 關迎戰 BOSS，生命有限"},
	{"id": "no_life", "name": "無欠模式", "detail": "每 10 關迎戰 BOSS，生命無限"},
	{"id": "versus", "name": "雙人對戰", "detail": "離線同機或網路房間"}
]
const DIFFICULTIES: Array[Dictionary] = [
	{"id": "easy", "name": "簡單", "detail": "彈幕密度 ×1，敵機血量固定"},
	{"id": "normal", "name": "普通", "detail": "彈幕密度 ×2，敵機血量固定"},
	{"id": "hard", "name": "困難", "detail": "彈幕密度 ×3，敵機血量固定"},
	{"id": "crazy", "name": "瘋了嗎！", "detail": "彈幕密度 ×4，敵機血量固定"}
]

var page := "title"
var selected_index := 0
var star_points: Array[Vector2] = []


func _ready() -> void:
	for i in range(35):
		star_points.append(Vector2(fmod(float(i * 79 + 41), 800.0), fmod(float(i * 137 + 93), 600.0)))
	queue_redraw()


func _card_rect(index: int) -> Rect2:
	return Rect2(130.0, 195.0 + float(index) * 72.0, size.x - 260.0, 58.0)


func _draw_center(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_card(options: Array[Dictionary]) -> void:
	var font := get_theme_default_font()
	for i in range(options.size()):
		var rect := _card_rect(i)
		var chosen := i == selected_index
		draw_rect(rect, Color("12314a") if chosen else Color("0c2035"))
		draw_rect(rect, Color("ffd34d") if chosen else Color("35547f"), false, 2.0 if chosen else 1.0)
		if font != null:
			draw_string(font, rect.position + Vector2(18.0, 25.0), str(options[i]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("e8fbff"))
			draw_string(font, rect.position + Vector2(18.0, 46.0), str(options[i]["detail"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("9fb7c8"))
		if chosen:
			draw_circle(Vector2(rect.end.x - 24.0, rect.position.y + 29.0), 6.0, Color("ffd34d"))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for point in star_points:
		draw_circle(point, 1.5, Color("3e73b4"))
	for y in range(118, int(size.y), 95):
		draw_line(Vector2(32.0, y), Vector2(size.x - 32.0, y), Color(0.16, 0.4, 0.78, 0.17), 1.0)
	_draw_center("除錯小英雄", 118.0, 46, Color("e5fbff"))
	_draw_center("STG  •  DEADLINE DEBUG RUN", 153.0, 15, Color("ffd34d"))
	var font := get_theme_default_font()
	if page == "title":
		_draw_center("作業明天就要交，清除湧來的錯誤訊息！", 218.0, 19, Color("b5c9db"))
		var button := Rect2(240.0, 285.0, 320.0, 66.0)
		draw_rect(button, Color("2878e6"))
		draw_rect(button, Color("ffd34d"), false, 2.0)
		_draw_center("開始除錯", 327.0, 23, Color("fff6dc"))
		_draw_center("按 Enter 開始　｜　方向鍵選擇　｜　Enter 確認", 405.0, 14, Color("b9cbd8"))
		_draw_center("資通四勤 121271008 林文皓", 550.0, 17, Color("7f9cb0"))
		_draw_center("原創程式繪圖與合成音效　•　PeerJS MIT　•　Noto Sans TC SIL OFL", 576.0, 10, Color("668398"))
	elif page == "modes":
		_draw_center("選擇遊戲模式", 185.0, 21, Color("ffd34d"))
		_draw_card(MODE_OPTIONS)
		_draw_center("↑／↓ 選擇　Enter 確認　Esc 返回", 520.0, 14, Color("b9cbd8"))
		_draw_center("資通四勤 121271008 林文皓", 570.0, 15, Color("7f9cb0"))
	else:
		_draw_center("選擇故事難度", 185.0, 21, Color("ffd34d"))
		_draw_card(DIFFICULTIES)
		_draw_center("故事模式只調整敵方彈幕密度（×1～×4），敵機血量不變", 510.0, 13, Color("b9cbd8"))
		_draw_center("↑／↓ 選擇　Enter 確認　Esc 返回模式", 540.0, 13, Color("b9cbd8"))
		_draw_center("資通四勤 121271008 林文皓", 570.0, 14, Color("7f9cb0"))
	if font == null:
		return


func _activate() -> void:
	AudioManager.play_sfx("click")
	if page == "title":
		page = "modes"
		selected_index = 0
	elif page == "modes":
		var mode := str(MODE_OPTIONS[selected_index]["id"])
		if mode == "story":
			page = "difficulty"
			selected_index = 0
			queue_redraw()
			return
		start_requested.emit(mode, "easy")
	else:
		start_requested.emit("story", str(DIFFICULTIES[selected_index]["id"]))
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and page != "title":
			page = "modes" if page == "difficulty" else "title"
			selected_index = 0
			AudioManager.play_sfx("click")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_UP, KEY_LEFT, KEY_DOWN, KEY_RIGHT] and page != "title":
			var option_count := MODE_OPTIONS.size() if page == "modes" else DIFFICULTIES.size()
			selected_index = posmod(selected_index + (1 if event.keycode in [KEY_DOWN, KEY_RIGHT] else -1), option_count)
			AudioManager.play_sfx("select")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_activate()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
