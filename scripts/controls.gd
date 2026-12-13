extends Control

signal back_requested


func _ready() -> void:
	queue_redraw()


func _center(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	_center("操作說明", 105.0, 34, Color("e5fbff"))
	_center("方向鍵／WASD：全方向移動　・　空白鍵：連續射擊　・　Esc：暫停", 190.0, 17, Color("d3e7ef"))
	_center("B：釋放強力直立彈幕　・　B 值冷卻時再按會發出提示音", 228.0, 15, Color("d3e7ef"))
	_center("黃色扇子：扇形彈幕可疊加　・　護盾：短暫無視攻擊", 295.0, 15, Color("ffd34d"))
	_center("黃色鞋子：移速提升 1.5 倍；連續拾取提升至 2 倍並延長時間", 330.0, 14, Color("ffd34d"))
	_center("心心：小兵 10% 機率掉落；受傷時回 1 命，滿血時永久增加 1 點生命上限", 374.0, 13, Color("ff9ab4"))
	_center("雙人：P1 WASD／Space／B　｜　P2 方向鍵／2／5", 420.0, 15, Color("a8c7e8"))
	_center("Esc 或 Enter 返回", 505.0, 15, Color("b9cbd8"))


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		AudioManager.play_sfx("click")
		back_requested.emit()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
