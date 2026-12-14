extends Control

signal start_requested(mode: String, difficulty: String)

const MODE_OPTIONS: Array[Dictionary] = [
	{"id": "story", "name": "故事模式", "detail": "五幕後迎戰 GLITCH"},
	{"id": "endless", "name": "無盡模式", "detail": "每十幕迎戰 BOSS"},
	{"id": "no_life", "name": "無欠模式", "detail": "無限生命，挑戰極限"},
	{"id": "versus", "name": "雙人對戰", "detail": "離線同機或網路房間"}
]
const DIFFICULTIES: Array[Dictionary] = [
	{"id": "easy", "name": "簡單", "detail": "彈幕密度 ×1"},
	{"id": "normal", "name": "普通", "detail": "彈幕密度 ×2"},
	{"id": "hard", "name": "困難", "detail": "彈幕密度 ×3"},
	{"id": "crazy", "name": "瘋了嗎！", "detail": "彈幕密度 ×4"}
]
const BINDING_ACTIONS: Array[Dictionary] = [
	{"id": "move_up", "name": "向上移動"},
	{"id": "move_left", "name": "向左移動"},
	{"id": "move_down", "name": "向下移動"},
	{"id": "move_right", "name": "向右移動"},
	{"id": "fire", "name": "射擊"},
	{"id": "burst", "name": "B 值爆發"}
]
const SETTING_NAMES := ["按鍵綁定", "畫面解析度", "最大幀數", "音效音量", "音樂音量", "全螢幕", "返回首頁"]

var page := "title"
var selected_index := 0
var rebinding_action := ""
var notice := ""
var star_phase := 0.0


func _ready() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	star_phase += delta
	queue_redraw()


func _row_rect(index: int, count: int, top: float = -1.0) -> Rect2:
	var row_top := top if top >= 0.0 else size.y * 0.31
	var gap := 49.0 if count >= 7 else minf(56.0, size.y * 0.093)
	return Rect2(size.x * 0.16, row_top + float(index) * gap, size.x * 0.68, minf(46.0, gap - 5.0))


func _draw_center(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_background() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071326"))
	var band_colors := [Color("0a1c34"), Color("0f2540"), Color("0b1931"), Color("061326")]
	for i in range(4):
		var band_height := size.y / 4.0
		draw_rect(Rect2(0.0, float(i) * band_height, size.x, band_height + 1.0), band_colors[i])
	var moon := Vector2(size.x * 0.79, size.y * 0.25)
	draw_circle(moon, size.y * 0.14, Color(0.92, 0.79, 0.72, 0.10))
	draw_circle(moon, size.y * 0.115, Color("ead8c5"))
	draw_circle(moon + Vector2(size.y * 0.055, -size.y * 0.035), size.y * 0.105, Color("102644"))
	for i in range(54):
		var x := fmod(float(i * 97 + 29), size.x)
		var y := fmod(float(i * 157 + 43) + star_phase * (13.0 + float(i % 5) * 5.0), size.y)
		var sparkle := 1.0 if i % 9 == 0 else 0.0
		var tint := Color("ffe5a8") if sparkle > 0.0 else Color("8c9bc7")
		draw_circle(Vector2(x, y), 1.7 if sparkle > 0.0 else 1.0, tint)
	# Original torii and paper-lantern silhouettes set a nostalgic shrine-stage mood.
	var base_y := size.y * 0.81
	var gate_x := size.x * 0.5
	draw_rect(Rect2(gate_x - size.x * 0.31, base_y, size.x * 0.62, size.y * 0.045), Color("08172b"))
	draw_rect(Rect2(gate_x - size.x * 0.27, base_y - size.y * 0.18, size.x * 0.035, size.y * 0.22), Color("173d65"))
	draw_rect(Rect2(gate_x + size.x * 0.235, base_y - size.y * 0.18, size.x * 0.035, size.y * 0.22), Color("173d65"))
	draw_rect(Rect2(gate_x - size.x * 0.35, base_y - size.y * 0.195, size.x * 0.70, size.y * 0.027), Color("276493"))
	draw_rect(Rect2(gate_x - size.x * 0.31, base_y - size.y * 0.22, size.x * 0.62, size.y * 0.028), Color("ffd65a"))
	for i in range(14):
		var x := fmod(float(i * 113 + 57), size.x)
		var y := fmod(float(i * 71 + 119) + star_phase * 10.0, size.y)
		var petal := Vector2(x, y)
		draw_colored_polygon(PackedVector2Array([petal + Vector2(0, -3), petal + Vector2(3, 0), petal + Vector2(0, 3), petal + Vector2(-3, 0)]), Color(0.95, 0.45, 0.63, 0.7))


func _draw_header() -> void:
	var title_page := page == "title"
	var panel_height := size.y * (0.22 if title_page else 0.19)
	var title_y := size.y * (0.165 if title_page else 0.12)
	var subtitle_y := size.y * (0.22 if title_page else 0.17)
	var panel := Rect2(size.x * 0.08, size.y * 0.055, size.x * 0.84, panel_height)
	draw_rect(panel, Color(0.035, 0.055, 0.12, 0.82))
	draw_rect(panel, Color("b38762"), false, 1.0)
	draw_line(Vector2(panel.position.x + 14.0, panel.end.y - 8.0), Vector2(panel.end.x - 14.0, panel.end.y - 8.0), Color("e8c983"), 1.0)
	_draw_center("除錯小英雄", title_y, 42, Color("fff0da"))
	_draw_center("STG　・　月影のデバッグ", subtitle_y, 14, Color("f0c36d"))


func _draw_option_card(rect: Rect2, title: String, detail: String, chosen: bool) -> void:
	var fill := Color("17436a") if chosen else Color("0c1e37")
	draw_rect(rect, fill)
	draw_rect(rect, Color("f0c36d") if chosen else Color("345577"), false, 2.0 if chosen else 1.0)
	var font := get_theme_default_font()
	if font == null:
		return
	draw_string(font, rect.position + Vector2(18.0, rect.size.y * 0.48), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("fff0da"))
	draw_string(font, rect.position + Vector2(18.0, rect.size.y * 0.81), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c1b2ca"))
	if chosen:
		draw_circle(Vector2(rect.end.x - 20.0, rect.position.y + rect.size.y * 0.5), 4.0, Color("efc66e"))


func _draw_title() -> void:
	_draw_center("作業截止前的最後一夜，彈幕與錯誤訊息同時來襲", size.y * 0.39, 14, Color("dbd0da"))
	var start_rect := Rect2(size.x * 0.29, size.y * 0.48, size.x * 0.42, size.y * 0.09)
	var setting_rect := Rect2(size.x * 0.36, size.y * 0.61, size.x * 0.28, size.y * 0.07)
	_draw_option_card(start_rect, "開始除錯", "選擇模式，迎戰層層 BUG", selected_index == 0)
	_draw_option_card(setting_rect, "設定", "按鍵・畫面・音量", selected_index == 1)
	_draw_center("WASD 移動　・　Space 射擊　・　B 值爆發", size.y * 0.75, 12, Color("d8c9d2"))
	_draw_center("資通四勤 121271008 林文皓", size.y * 0.91, 14, Color("edc47c"))
	_draw_center("原創 Godot 程式繪圖與合成音效　・　PeerJS MIT　・　Noto Sans TC SIL OFL", size.y * 0.955, 9, Color("a694a9"))


func _draw_list(options: Array[Dictionary], top: float) -> void:
	for i in range(options.size()):
		var rect := _row_rect(i, options.size(), top)
		_draw_option_card(rect, str(options[i]["name"]), str(options[i]["detail"]), i == selected_index)


func _setting_detail(index: int) -> String:
	match index:
		0: return "自訂移動、射擊與爆發按鍵"
		1: return GameSettings.resolution_label()
		2: return "%d FPS" % GameSettings.target_fps
		3: return "%d%%" % GameSettings.sfx_volume
		4: return "%d%%" % GameSettings.music_volume
		5: return "是" if GameSettings.fullscreen else "否"
		_: return "回到遊戲首頁"


func _draw_settings() -> void:
	_draw_center("遊戲設定", size.y * 0.27, 22, Color("f0c36d"))
	var start_y := size.y * 0.32
	for i in range(SETTING_NAMES.size()):
		var rect := _row_rect(i, SETTING_NAMES.size(), start_y)
		_draw_option_card(rect, SETTING_NAMES[i], _setting_detail(i), i == selected_index)
		if i in [2, 3, 4]:
			var fraction := float(GameSettings.target_fps) / 120.0 if i == 2 else (float(GameSettings.sfx_volume) / 100.0 if i == 3 else float(GameSettings.music_volume) / 100.0)
			var track := Rect2(rect.end.x - 132.0, rect.end.y - 8.0, 94.0, 3.0)
			draw_rect(track, Color("57455f"))
			draw_rect(Rect2(track.position, Vector2(track.size.x * fraction, track.size.y)), Color("efc66e"))
			var knob_x := track.position.x + track.size.x * fraction
			draw_circle(Vector2(knob_x, track.position.y + 1.5), 4.0, Color("fff0da"))
	_draw_center("←／→ 調整　Enter 選擇　Esc 返回", size.y * 0.955, 11, Color("c0b0c8"))


func _draw_bindings() -> void:
	_draw_center("按鍵綁定", size.y * 0.27, 22, Color("f0c36d"))
	for i in range(BINDING_ACTIONS.size()):
		var item: Dictionary = BINDING_ACTIONS[i]
		var rect := _row_rect(i, BINDING_ACTIONS.size(), size.y * 0.31)
		var detail := "按下 Enter 更改　目前：%s" % GameSettings.get_key_name(str(item["id"]))
		_draw_option_card(rect, str(item["name"]), detail, i == selected_index)
	var back_rect := _row_rect(6, 7, size.y * 0.31)
	_draw_option_card(back_rect, "返回設定", "回到設定選單", selected_index == 6)
	_draw_center("方向鍵選取　・　Enter 開始設定　・　Esc 返回", size.y * 0.955, 10, Color("c0b0c8"))
	if not rebinding_action.is_empty():
		var action_name := "按鍵"
		for item in BINDING_ACTIONS:
			if item["id"] == rebinding_action:
				action_name = str(item["name"])
		var prompt := Rect2(size.x * 0.16, size.y * 0.41, size.x * 0.68, size.y * 0.18)
		draw_rect(prompt, Color("21162f"))
		draw_rect(prompt, Color("f0c36d"), false, 2.0)
		_draw_center("請按下「%s」的新按鍵" % action_name, prompt.position.y + 38.0, 17, Color("fff0da"))
		_draw_center("Esc 取消", prompt.position.y + 66.0, 12, Color("d5c7d6"))


func _draw() -> void:
	_draw_background()
	_draw_header()
	match page:
		"title": _draw_title()
		"modes":
			_draw_center("選擇遊戲模式", size.y * 0.30, 20, Color("f0c36d"))
			_draw_list(MODE_OPTIONS, size.y * 0.35)
			_draw_center("↑／↓ 選擇　Enter 確認　Esc 返回", size.y * 0.955, 11, Color("c0b0c8"))
		"difficulty":
			_draw_center("選擇故事難度", size.y * 0.30, 20, Color("f0c36d"))
			_draw_list(DIFFICULTIES, size.y * 0.35)
			_draw_center("只調整敵方彈幕密度；敵機血量固定", size.y * 0.91, 11, Color("c0b0c8"))
			_draw_center("↑／↓ 選擇　Enter 確認　Esc 返回", size.y * 0.955, 10, Color("c0b0c8"))
		"settings": _draw_settings()
		"bindings": _draw_bindings()
	if not notice.is_empty():
		_draw_center(notice, size.y * 0.87, 13, Color("ffd2a4"))


func _activate() -> void:
	AudioManager.play_sfx("click")
	notice = ""
	if page == "title":
		if selected_index == 1:
			page = "settings"
			selected_index = 0
		else:
			page = "modes"
			selected_index = 0
	elif page == "modes":
		var mode := str(MODE_OPTIONS[selected_index]["id"])
		if mode == "story":
			page = "difficulty"
			selected_index = 0
		else:
			start_requested.emit(mode, "easy")
	elif page == "difficulty":
		start_requested.emit("story", str(DIFFICULTIES[selected_index]["id"]))
	elif page == "settings":
		match selected_index:
			0:
				page = "bindings"
				selected_index = 0
			1: GameSettings.set_resolution(GameSettings.resolution_index + 1)
			5: GameSettings.set_fullscreen(not GameSettings.fullscreen)
			6:
				page = "title"
				selected_index = 1
	else:
		if selected_index < BINDING_ACTIONS.size():
			rebinding_action = str(BINDING_ACTIONS[selected_index]["id"])
		else:
			page = "settings"
			selected_index = 0
	queue_redraw()


func _adjust_setting(direction: int) -> void:
	match selected_index:
		1: GameSettings.set_resolution(GameSettings.resolution_index + direction)
		2: GameSettings.set_fps(GameSettings.target_fps + direction)
		3: GameSettings.set_sfx_volume(GameSettings.sfx_volume + direction * 5)
		4: GameSettings.set_music_volume(GameSettings.music_volume + direction * 5)
		5: GameSettings.set_fullscreen(direction > 0)
	queue_redraw()


func _set_slider_from_mouse(index: int, mouse_x: float) -> void:
	var rect := _row_rect(index, SETTING_NAMES.size(), size.y * 0.32)
	var fraction := clampf((mouse_x - (rect.end.x - 132.0)) / 94.0, 0.0, 1.0)
	match index:
		2: GameSettings.set_fps(roundi(fraction * 119.0) + 1)
		3: GameSettings.set_sfx_volume(roundi(fraction * 100.0))
		4: GameSettings.set_music_volume(roundi(fraction * 100.0))
	AudioManager.play_sfx("click")
	queue_redraw()


func _handle_mouse_click(position: Vector2) -> void:
	if page == "title":
		if Rect2(size.x * 0.24, size.y * 0.46, size.x * 0.52, size.y * 0.12).has_point(position):
			selected_index = 0
			_activate()
		elif Rect2(size.x * 0.32, size.y * 0.59, size.x * 0.36, size.y * 0.11).has_point(position):
			selected_index = 1
			_activate()
	elif page in ["modes", "difficulty"]:
		var options: Array[Dictionary] = MODE_OPTIONS if page == "modes" else DIFFICULTIES
		for i in range(options.size()):
			if _row_rect(i, options.size(), size.y * 0.35).has_point(position):
				selected_index = i
				_activate()
				return
	elif page == "settings":
		for i in range(SETTING_NAMES.size()):
			if _row_rect(i, SETTING_NAMES.size(), size.y * 0.32).has_point(position):
				selected_index = i
				if i in [2, 3, 4]:
					_set_slider_from_mouse(i, position.x)
				else:
					_activate()
				return
	elif page == "bindings":
		for i in range(BINDING_ACTIONS.size() + 1):
			if _row_rect(i, BINDING_ACTIONS.size() + 1, size.y * 0.31).has_point(position):
				selected_index = i
				_activate()
				return


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_mouse_click(event.position)
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if not rebinding_action.is_empty():
		if event.keycode == KEY_ESCAPE:
			rebinding_action = ""
			notice = "已取消按鍵設定"
		else:
			var action := rebinding_action
			rebinding_action = ""
			if GameSettings.rebind(action, event.keycode):
				notice = "按鍵已更新：%s" % OS.get_keycode_string(event.keycode)
				AudioManager.play_sfx("click")
			else:
				notice = "此按鍵已被其他操作使用，或不可作為遊戲按鍵"
				AudioManager.play_sfx("hurt")
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE:
		if page == "title":
			return
		page = "settings" if page == "bindings" else ("modes" if page == "difficulty" else "title")
		selected_index = 1 if page == "title" else 0
		notice = ""
		AudioManager.play_sfx("click")
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if page == "title" and event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		selected_index = 1 - selected_index
		AudioManager.play_sfx("select")
		queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if event.keycode in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT] and page != "title":
		var count := MODE_OPTIONS.size() if page == "modes" else (DIFFICULTIES.size() if page == "difficulty" else (SETTING_NAMES.size() if page == "settings" else BINDING_ACTIONS.size() + 1))
		if event.keycode in [KEY_UP, KEY_DOWN]:
			selected_index = posmod(selected_index + (1 if event.keycode == KEY_DOWN else -1), count)
		elif page == "settings":
			_adjust_setting(1 if event.keycode == KEY_RIGHT else -1)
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
