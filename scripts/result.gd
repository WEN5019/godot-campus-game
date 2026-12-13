extends Control

signal replay_requested(mode: String, difficulty: String)
signal home_requested

var result_data: Dictionary = {}
var selected_button := 0
var background_scroll := 0.0


func configure(data: Dictionary) -> void:
	result_data = data.duplicate(true)
	background_scroll = float(result_data.get("background_scroll", 0.0))


func _ready() -> void:
	queue_redraw()


func _retry_rect() -> Rect2:
	return Rect2(size.x * 0.12, size.y * 0.765, size.x * 0.76, 48.0)


func _home_rect() -> Rect2:
	return Rect2(size.x * 0.12, size.y * 0.855, size.x * 0.76, 48.0)


func _grade_info() -> Dictionary:
	var score := int(result_data.get("score", 0))
	var stage := int(result_data.get("level", 1))
	var bosses := int(result_data.get("bosses", 0))
	var outcome := str(result_data.get("outcome", "fail"))
	var minutes := int(float(result_data.get("elapsed", 0.0)) / 60.0)
	var time_penalty := maxi(0, minutes - 3) * 20
	var points := maxi(0, score + stage * 40 + bosses * 120 + (200 if outcome == "win" else 0) - time_penalty)
	if points >= 900:
		return {"rank": "S", "title": "超強", "points": points, "color": Color("ffd466")}
	if points >= 680:
		return {"rank": "A", "title": "優秀", "points": points, "color": Color("70b6ff")}
	if points >= 460:
		return {"rank": "B", "title": "普通", "points": points, "color": Color("4c91ed")}
	if points >= 230:
		return {"rank": "C", "title": "略差", "points": points, "color": Color("ffc476")}
	return {"rank": "D", "title": "差", "points": points, "color": Color("ff8798")}


func _center(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_buff_summary(font: Font, mode: String) -> void:
	var panel := Rect2(size.x * 0.56, size.y * 0.44, size.x * 0.34, size.y * 0.30)
	draw_rect(panel, Color("10264a"))
	draw_rect(panel, Color("3c67a0"), false, 1.0)
	var versus_mode := mode in ["versus", "versus_online"]
	draw_string(font, panel.position + Vector2(12.0, 22.0), "對戰道具拾取" if versus_mode else "各類 BUFF 拾取", HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 24.0, 14, Color("ffd34d"))
	if versus_mode:
		for player_index in range(2):
			var counts_key := "p%d_buff_counts" % (player_index + 1)
			var counts: Dictionary = result_data.get(counts_key, {})
			var pickup_line := "P%d　扇形 %d　護盾 %d　移速 %d" % [
				player_index + 1,
				int(counts.get("fan", 0)),
				int(counts.get("shield", 0)),
				int(counts.get("speed", 0))
			]
			draw_string(font, panel.position + Vector2(12.0, 53.0 + float(player_index) * 30.0), pickup_line, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 24.0, 12, Color("d6e7ff"))
	else:
		var counts: Dictionary = result_data.get("buff_counts", {})
		var buff_rows := [
			{"key": "fan", "label": "扇形彈幕"},
			{"key": "shield", "label": "護盾"},
			{"key": "speed", "label": "移速"},
			{"key": "heart", "label": "心心回血"},
			{"key": "b", "label": "B 值補給"}
		]
		for row_index in range(buff_rows.size()):
			var row: Dictionary = buff_rows[row_index]
			var item_line := "%s　×%d" % [str(row["label"]), int(counts.get(str(row["key"]), 0))]
			draw_string(font, panel.position + Vector2(12.0, 47.0 + float(row_index) * 21.0), item_line, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 24.0, 12, Color("d6e7ff"))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	# Continue the combat starfield from the exact scroll offset at victory/defeat.
	for i in range(68):
		var x := fmod(float(i * 79 + 33), size.x)
		var speed := 34.0 + float(i % 6) * 15.0
		var y := fmod(float(i * 137 + 17) + background_scroll * (speed / 100.0), size.y)
		var trail := 3.0 + float(i % 5) * 2.5
		var tint := Color("ffd34d") if i % 13 == 0 else Color("5d9fe2")
		draw_line(Vector2(x, y - trail), Vector2(x, y), Color(tint.r, tint.g, tint.b, 0.68), 1.0 if i % 4 else 1.5)
	for y in range(145, int(size.y), 110):
		draw_line(Vector2(14, y), Vector2(size.x - 14, y), Color(0.15, 0.38, 0.72, 0.18), 1.0)

	var outcome := str(result_data.get("outcome", "fail"))
	var winner := int(result_data.get("winner", 0))
	var title := "除錯成功！" if outcome == "win" else ("挑戰結束" if outcome == "stopped" else "生命歸零")
	if outcome == "duel":
		title = "平手！" if winner == 0 else "玩家 %d 獲勝！" % winner
	var title_color := Color("ffd34d") if outcome in ["win", "duel"] else Color("ff8798")
	_center("RUN EVALUATION", size.y * 0.10, 14, Color("70b6ff"))
	_center(title, size.y * 0.18, 31, title_color)
	_center("除錯小英雄 STG　•　成績評定", size.y * 0.235, 15, Color("d7e8ff"))

	var grade := _grade_info()
	var grade_color: Color = grade["color"]
	var card := Rect2(size.x * 0.2, size.y * 0.27, size.x * 0.6, size.y * 0.145)
	draw_rect(card, Color("10264a"))
	draw_rect(card, grade_color, false, 2.0)
	_center(str(grade["rank"]), card.position.y + 48.0, 39, grade_color)
	_center(str(grade["title"]), card.position.y + 69.0, 14, Color("e6f1ff"))
	_center("評分點數  %d" % int(grade["points"]), card.position.y + 85.0, 11, Color("9db5d3"))

	var mode_names := {"story": "故事模式", "endless": "無盡模式", "no_life": "無欠模式", "versus": "雙人離線對戰", "versus_online": "雙人網路對戰"}
	var mode := str(result_data.get("mode", "story"))
	var time_value := float(result_data.get("elapsed", 0.0))
	var minutes := int(time_value) / 60
	var seconds := int(time_value) % 60
	var lines := [
		"模式：%s" % str(mode_names.get(mode, "故事模式")),
		"難度：%s" % str({"easy": "簡單・彈幕 ×1", "normal": "普通・彈幕 ×2", "hard": "困難・彈幕 ×3", "crazy": "瘋了嗎！・彈幕 ×4"}.get(str(result_data.get("difficulty", "easy")), "簡單・彈幕 ×1")),
		"分數：%d" % int(result_data.get("score", 0)),
		"時間：%02d:%02d" % [minutes, seconds],
		"最高關卡：%d" % int(result_data.get("level", 1)),
		"擊敗 BOSS：%d" % int(result_data.get("bosses", 0)),
		("生命：∞（生命上限 %d）" % int(result_data.get("max_lives", 3))) if mode == "no_life" else ("剩餘生命：%d/%d" % [int(result_data.get("lives", 0)), int(result_data.get("max_lives", 3))])
	]
	if mode in ["versus", "versus_online"]:
		lines = [
			"玩家 1　分數 %d　生命 %d" % [int(result_data.get("p1_score", 0)), int(result_data.get("p1_lives", 0))],
			"玩家 2　分數 %d　生命 %d" % [int(result_data.get("p2_score", 0)), int(result_data.get("p2_lives", 0))],
			"對戰時間：%02d:%02d" % [minutes, seconds],
			"獲勝者：%s" % ("平手" if winner == 0 else "玩家 %d" % winner)
		]
	var font := get_theme_default_font()
	if font != null:
		for i in range(lines.size()):
			draw_string(font, Vector2(size.x * 0.10, size.y * 0.455 + float(i) * 20.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.43, 12, Color("c5d9f5"))
		_draw_buff_summary(font, mode)

	var retry := _retry_rect()
	draw_rect(retry, Color("2878e6") if selected_button == 0 else Color("17365a"))
	draw_rect(retry, Color("ffd34d") if selected_button == 0 else Color("527cb5"), false, 2.0 if selected_button == 0 else 1.0)
	_center("再玩一次", retry.position.y + 31, 18, Color("fff6dc"))
	var home := _home_rect()
	draw_rect(home, Color("2878e6") if selected_button == 1 else Color("10264a"))
	draw_rect(home, Color("ffd34d") if selected_button == 1 else Color("527cb5"), false, 2.0 if selected_button == 1 else 1.0)
	_center("回到首頁", home.position.y + 31, 17, Color("d8e8ff"))
	if font != null:
		draw_string(font, Vector2(size.x * 0.22, size.y * 0.965), "↑／↓ 選擇　Enter 確認　｜　R 再玩　H 回首頁", HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.65, 11, Color("8ba9ca"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_UP, KEY_DOWN]:
			selected_button = 1 - selected_button
			AudioManager.play_sfx("select")
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_R:
			AudioManager.play_sfx("click")
			replay_requested.emit(str(result_data.get("mode", "story")), str(result_data.get("difficulty", "easy")))
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_H, KEY_ESCAPE]:
			AudioManager.play_sfx("click")
			home_requested.emit()
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			AudioManager.play_sfx("click")
			if selected_button == 0:
				replay_requested.emit(str(result_data.get("mode", "story")), str(result_data.get("difficulty", "easy")))
			else:
				home_requested.emit()
			get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
