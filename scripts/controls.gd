extends Control

signal back_requested


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _back_rect() -> Rect2:
	return Rect2(size.x * 0.26, size.y * 0.86, size.x * 0.48, 54.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for y in range(140, int(size.y), 112):
		draw_line(Vector2(24, y), Vector2(size.x - 24, y), Color(0.16, 0.4, 0.78, 0.16), 1.0)
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size("操作說明", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2((size.x - width) * 0.5, size.y * 0.17), "操作說明", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("e5fbff"))
	var x := 42.0
	draw_string(font, Vector2(x, size.y * 0.265), "電腦鍵盤", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffd34d"))
	draw_string(font, Vector2(x, size.y * 0.31), "↑／↓／←／→ 或 W／A／S／D：全方向移動", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.35), "空白鍵／Enter：連續射擊　｜　Esc：暫停", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.39), "B：使用右下角 B 值爆發（強力直立彈幕）", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.46), "雙人分屏對戰（僅桌面首頁可選）", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffd34d"))
	draw_string(font, Vector2(x, size.y * 0.505), "離線同機：P1 用 W／A／S／D 移動、空白鍵射擊、B 釋放 B 值。", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.545), "P2 用方向鍵移動、上排數字 2 射擊、上排數字 5 釋放 B 值。", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.59), "網路雙人", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffd34d"))
	draw_string(font, Vector2(x, size.y * 0.635), "建立房間後分享 6 位房號，另一位輸入房號加入。", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.67), "玩家各自在自己的瀏覽器操作；需連上 PeerJS Cloud。", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.715), "手機觸控", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("ffd34d"))
	draw_string(font, Vector2(x, size.y * 0.755), "按住並拖曳英雄可四處移動，觸控時會自動射擊。", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.80), "強化道具", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("ffd34d"))
	draw_string(font, Vector2(x, size.y * 0.835), "扇形可疊加；護盾可延長，菁英 BUG 擊敗會增加 B 值。", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("d3e7ef"))

	var back := _back_rect()
	draw_rect(back, Color("10264a"))
	draw_rect(back, Color("527cb5"), false, 1.0)
	var back_width := font.get_string_size("返回首頁", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(font, Vector2((size.x - back_width) * 0.5, back.position.y + 34), "返回首頁", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("ffd34d"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		AudioManager.play_sfx("click")
		back_requested.emit()
		get_viewport().set_input_as_handled()
		return
	var pressed := false
	var point := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		pressed = true
		point = event.position
	if pressed and _back_rect().has_point(point):
		AudioManager.play_sfx("click")
		back_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
