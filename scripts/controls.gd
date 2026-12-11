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
		draw_line(Vector2(24, y), Vector2(size.x - 24, y), Color(0.15, 0.45, 0.59, 0.15), 1.0)
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size("操作說明", HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	draw_string(font, Vector2((size.x - width) * 0.5, size.y * 0.17), "操作說明", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color("e5fbff"))
	var x := 42.0
	draw_string(font, Vector2(x, size.y * 0.265), "電腦鍵盤", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("62e5d4"))
	draw_string(font, Vector2(x, size.y * 0.31), "←／→ 或 A／D：左右移動", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.35), "空白鍵／Enter：連續射擊　｜　Esc：暫停", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.39), "B：B 值滿 3 格時發動強力直立彈幕", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.46), "電腦滑鼠", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("62e5d4"))
	draw_string(font, Vector2(x, size.y * 0.505), "在遊戲畫面內移動滑鼠控制英雄，按住左鍵射擊。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.545), "滑鼠離開遊戲畫面或按下鍵盤操作鍵，改由鍵盤控制。", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.62), "手機觸控", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("62e5d4"))
	draw_string(font, Vector2(x, size.y * 0.665), "左下搖桿：左右移動　｜　右下按鈕：射擊", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d3e7ef"))
	draw_string(font, Vector2(x, size.y * 0.705), "每累積 3 格 B 值，右下角按鈕增加 1 次爆發；每次施放冷卻 10 秒。", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("d3e7ef"))

	draw_string(font, Vector2(x, size.y * 0.775), "規則提示", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("62e5d4"))
	draw_string(font, Vector2(x, size.y * 0.82), "菁英 BUG 約有 30% 機率出現，擊敗可取得 1 格 B 值。", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("d3e7ef"))

	var back := _back_rect()
	draw_rect(back, Color("102b42"))
	draw_rect(back, Color("3a687b"), false, 1.0)
	var back_width := font.get_string_size("返回首頁", HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	draw_string(font, Vector2((size.x - back_width) * 0.5, back.position.y + 34), "返回首頁", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("d8f3f7"))


func _input(event: InputEvent) -> void:
	var pressed := false
	var point := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed = true
		point = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pressed = true
		point = event.position
	if pressed and _back_rect().has_point(point):
		back_requested.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
