extends Control

signal replay_requested(mode: String)
signal home_requested

var result_data: Dictionary = {}


func configure(data: Dictionary) -> void:
	result_data = data.duplicate(true)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _retry_rect() -> Rect2:
	return Rect2(size.x * 0.12, size.y * 0.72, size.x * 0.76, 58.0)


func _home_rect() -> Rect2:
	return Rect2(size.x * 0.12, size.y * 0.81, size.x * 0.76, 58.0)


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


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for i in range(18):
		var x := fmod(float(i * 97 + 27), size.x)
		var y := fmod(float(i * 151 + 71), size.y)
		draw_circle(Vector2(x, y), 1.5, Color("42617e"))

	var outcome := str(result_data.get("outcome", "fail"))
	var winner := int(result_data.get("winner", 0))
	var title := "除錯成功！" if outcome == "win" else ("挑戰結束" if outcome == "stopped" else "生命歸零")
	if outcome == "duel":
		title = "平手！" if winner == 0 else "玩家 %d 獲勝！" % winner
	var title_color := Color("ffd34d") if outcome in ["win", "duel"] else Color("ff8798")
	_center("RUN EVALUATION", size.y * 0.16, 16, Color("70b6ff"))
	_center(title, size.y * 0.245, 36, title_color)
	_center("除錯小英雄 STG　•　成績評定", size.y * 0.30, 17, Color("d7e8ff"))

	var grade := _grade_info()
	var grade_color: Color = grade["color"]
	var card := Rect2(size.x * 0.2, size.y * 0.345, size.x * 0.6, size.y * 0.16)
	draw_rect(card, Color("10264a"))
	draw_rect(card, grade_color, false, 2.0)
	_center(str(grade["rank"]), card.position.y + 63.0, 52, grade_color)
	_center(str(grade["title"]), card.position.y + 94.0, 17, Color("e6f1ff"))
	_center("評分點數  %d" % int(grade["points"]), card.position.y + 126.0, 13, Color("9db5d3"))

	var mode_names := {"story": "故事模式", "endless": "無盡模式", "no_life": "無欠模式", "versus": "雙人離線對戰", "versus_online": "雙人網路對戰"}
	var mode := str(result_data.get("mode", "story"))
	var time_value := float(result_data.get("elapsed", 0.0))
	var minutes := int(time_value) / 60
	var seconds := int(time_value) % 60
	var lines := [
		"模式：%s" % str(mode_names.get(mode, "故事模式")),
		"分數：%d" % int(result_data.get("score", 0)),
		"時間：%02d:%02d" % [minutes, seconds],
		"最高關卡：%d" % int(result_data.get("level", 1)),
		"擊敗 BOSS：%d" % int(result_data.get("bosses", 0))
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
			draw_string(font, Vector2(size.x * 0.22, size.y * 0.54 + float(i) * 32.0), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("c5d9f5"))

	var retry := _retry_rect()
	draw_rect(retry, Color("2878e6"))
	draw_rect(retry, Color("ffd34d"), false, 2.0)
	_center("再玩一次", retry.position.y + 38, 20, Color("fff6dc"))
	var home := _home_rect()
	draw_rect(home, Color("10264a"))
	draw_rect(home, Color("527cb5"), false, 1.0)
	_center("回到首頁", home.position.y + 38, 19, Color("d8e8ff"))
	if font != null:
		draw_string(font, Vector2(size.x * 0.21, size.y * 0.925), "鍵盤：Enter／R 再玩　｜　H 回首頁", HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.65, 12, Color("8ba9ca"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_R]:
			AudioManager.play_sfx("click")
			replay_requested.emit(str(result_data.get("mode", "story")))
			get_viewport().set_input_as_handled()
			return
		if event.keycode in [KEY_H, KEY_ESCAPE]:
			AudioManager.play_sfx("click")
			home_requested.emit()
			get_viewport().set_input_as_handled()
			return
	var pressed := false
	var point := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pressed = true
		point = event.position
	if not pressed:
		return
	if _retry_rect().has_point(point):
		AudioManager.play_sfx("click")
		replay_requested.emit(str(result_data.get("mode", "story")))
	elif _home_rect().has_point(point):
		AudioManager.play_sfx("click")
		home_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
