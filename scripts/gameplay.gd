extends Control

signal finished(data: Dictionary)

const MODE_NAMES := {"story": "故事模式", "endless": "無盡模式", "no_life": "無欠模式"}

var mode := "story"
var score := 0
var lives := 3
var b_value := 0
var burst_charges := 0
var burst_cooldown_time := 0.0
var burst_ready_prompt_time := 0.0
var elapsed := 0.0
var level := 1
var bosses_defeated := 0
var player_x := 270.0
var player_y := 815.0
var player_invulnerable := 0.0
var spread_buff_time := 0.0
var shield_buff_time := 0.0
var buff_notice_time := 0.0
var buff_notice_text := ""
var shot_cooldown := 0.0
var spawn_timer := 0.0
var spawn_remaining := 0
var clear_timer := -1.0
var waiting_for_boss := false
var boss_active := false
var boss: Dictionary = {}
var paused := false
var game_over := false
var mouse_inside_game := false
var control_mode := "keyboard"
var mouse_target := Vector2(270.0, 815.0)
var player_bullets: Array = []
var enemy_bullets: Array = []
var enemies: Array = []
var powerups: Array = []
var effects: Array = []
var touch_points: Dictionary = {}
var touch_target := Vector2(270.0, 815.0)
var touch_shoot := false
var burst_press_latched := false
var burst_time := 0.0
var burst_fire_timer := 0.0
var burst_center_x := 270.0
var stage_banner_time := 0.0


func configure(selected_mode: String) -> void:
	mode = selected_mode


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)
	randomize()
	player_x = size.x * 0.5
	player_y = size.y * 0.84
	mouse_target = Vector2(player_x, player_y)
	touch_target = mouse_target
	_begin_level()
	queue_redraw()


func _on_mouse_entered() -> void:
	mouse_inside_game = true


func _on_mouse_exited() -> void:
	mouse_inside_game = false
	control_mode = "keyboard"


func _begin_level() -> void:
	spawn_remaining = mini(6 + level * 2, 24)
	spawn_timer = 0.8
	clear_timer = -1.0
	waiting_for_boss = _is_boss_level(level)
	stage_banner_time = 1.7


func _is_boss_level(stage: int) -> bool:
	if mode == "story":
		return stage == 5
	return stage > 0 and stage % 10 == 0


func _spawn_enemy() -> void:
	var roll := int(randi() % 100)
	var kind := 0
	if level >= 3 and roll >= 48:
		kind = 1
	if level >= 6 and roll >= 78:
		kind = 2
	var is_elite := randf() < 0.30
	var spawn_x := randf_range(42.0, maxf(43.0, size.x - 42.0))
	var base_speed := 52.0 + float(level - 1) * 4.0
	var enemy_hp := 10 if is_elite else 2
	enemies.append({
		"x": spawn_x,
		"y": 125.0,
		"speed": base_speed + randf_range(0.0, 22.0),
		"kind": kind,
		"hp": enemy_hp,
		"max_hp": enemy_hp,
		"elite": is_elite,
		"phase": randf_range(0.0, TAU),
		"shot_timer": randf_range(1.0, 1.8) if is_elite else randf_range(1.5, 3.0)
	})


func _spawn_boss() -> void:
	boss_active = true
	var hp := 46 + level * 4
	boss = {
		"x": size.x * 0.5,
		"y": 165.0,
		"hp": hp,
		"max_hp": hp,
		"shot_timer": 1.4,
		"phase": 0.0
	}
	stage_banner_time = 2.2


func _spawn_player_bullet() -> void:
	var angles := [0.0]
	if spread_buff_time > 0.0:
		angles = [-0.34, 0.0, 0.34]
	for angle_value in angles:
		var angle := float(angle_value)
		var direction := Vector2(sin(angle), -cos(angle))
		player_bullets.append({
			"x": player_x,
			"y": player_y - 24.0,
			"vx": direction.x * 590.0,
			"vy": direction.y * 590.0,
			"damage": 1,
			"special": false,
			"angle": angle
		})
	AudioManager.play_sfx("shoot")


func _spawn_burst_volley() -> void:
	var spread_width := size.x / 3.0
	for i in range(7):
		var x := burst_center_x - spread_width * 0.5 + spread_width * float(i) / 6.0
		x = clampf(x, 18.0, size.x - 18.0)
		player_bullets.append({"x": x, "y": player_y - 25.0, "vx": 0.0, "vy": -820.0, "damage": 3, "special": true, "angle": 0.0})


func _activate_burst() -> void:
	if burst_charges <= 0:
		_add_effect(Vector2(player_x, player_y - 36.0), "還沒有可用的 B 值爆發", Color("ffc96c"))
		return
	if burst_cooldown_time > 0.0:
		_add_effect(Vector2(player_x, player_y - 36.0), "B 值爆發冷卻中", Color("ffc96c"))
		return
	burst_charges -= 1
	burst_cooldown_time = 10.0
	burst_time = 5.0
	burst_fire_timer = 0.0
	burst_center_x = player_x
	AudioManager.play_sfx("burst")
	_add_effect(Vector2(player_x, player_y - 45.0), "B 值爆發！", Color("8af8ff"))


func _update_burst(delta: float) -> void:
	if burst_time <= 0.0:
		return
	burst_center_x = player_x
	burst_time = maxf(0.0, burst_time - delta)
	burst_fire_timer -= delta
	if burst_fire_timer <= 0.0 and burst_time > 0.0:
		_spawn_burst_volley()
		burst_fire_timer = 0.18


func _spawn_enemy_bullet(origin: Vector2, velocity: Vector2) -> void:
	enemy_bullets.append({"x": origin.x, "y": origin.y, "vx": velocity.x, "vy": velocity.y})


func _spawn_powerup(origin: Vector2) -> void:
	var powerup_type := "fan" if randf() < 0.58 else "shield"
	powerups.append({
		"x": origin.x,
		"y": origin.y,
		"type": powerup_type,
		"speed": 74.0 + float(level) * 1.3,
		"phase": randf_range(0.0, TAU)
	})


func _collect_powerup(powerup: Dictionary) -> void:
	var powerup_type := str(powerup["type"])
	if powerup_type == "fan":
		spread_buff_time = 10.0
		buff_notice_text = "扇形彈幕已啟動　10 秒"
		_add_effect(Vector2(player_x, player_y - 38.0), "扇形彈幕　10 秒", Color("ffd34d"))
	else:
		shield_buff_time = 3.0
		buff_notice_text = "無敵防護已啟動　3 秒"
		_add_effect(Vector2(player_x, player_y - 38.0), "無視攻擊　3 秒", Color("76b5ff"))
	buff_notice_time = 2.0
	AudioManager.play_sfx("powerup")


func _update_powerups(delta: float) -> void:
	for i in range(powerups.size() - 1, -1, -1):
		var powerup: Dictionary = powerups[i]
		powerup["phase"] = float(powerup["phase"]) + delta * 2.5
		powerup["y"] = float(powerup["y"]) + float(powerup["speed"]) * delta
		powerup["x"] = float(powerup["x"]) + sin(float(powerup["phase"])) * 18.0 * delta
		if Vector2(float(powerup["x"]), float(powerup["y"])).distance_to(Vector2(player_x, player_y)) < 29.0:
			_collect_powerup(powerup)
			powerups.remove_at(i)
		elif float(powerup["y"]) > size.y + 24.0:
			powerups.remove_at(i)
		else:
			powerups[i] = powerup


func _add_effect(position: Vector2, label: String, color: Color) -> void:
	effects.append({"x": position.x, "y": position.y, "label": label, "color": color, "time": 0.8})


func _process(delta: float) -> void:
	if game_over:
		return
	if not paused:
		elapsed += delta
		burst_cooldown_time = maxf(0.0, burst_cooldown_time - delta)
		burst_ready_prompt_time = maxf(0.0, burst_ready_prompt_time - delta)
		spread_buff_time = maxf(0.0, spread_buff_time - delta)
		shield_buff_time = maxf(0.0, shield_buff_time - delta)
		buff_notice_time = maxf(0.0, buff_notice_time - delta)
		_update_player(delta)
		_update_burst(delta)
		_update_spawning(delta)
		_update_bullets(delta)
		_update_enemies(delta)
		_update_powerups(delta)
		_update_boss(delta)
		_update_collisions()
		_update_effects(delta)
		if stage_banner_time > 0.0:
			stage_banner_time = maxf(0.0, stage_banner_time - delta)
	queue_redraw()


func _update_player(delta: float) -> void:
	player_invulnerable = maxf(0.0, player_invulnerable - delta)
	shot_cooldown = maxf(0.0, shot_cooldown - delta)
	var direction := Vector2.ZERO
	if control_mode == "keyboard":
		if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
			direction.x -= 1.0
		if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
			direction.x += 1.0
		if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
			direction.y -= 1.0
		if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
			direction.y += 1.0
		if direction != Vector2.ZERO:
			var movement := direction.normalized() * 340.0 * delta
			player_x += movement.x
			player_y += movement.y
	elif control_mode == "mouse" and mouse_inside_game:
		var moved := Vector2(player_x, player_y).move_toward(mouse_target, 620.0 * delta)
		player_x = moved.x
		player_y = moved.y
	elif control_mode == "touch" and not touch_points.is_empty():
		var touched := Vector2(player_x, player_y).move_toward(touch_target, 760.0 * delta)
		player_x = touched.x
		player_y = touched.y
	player_x = clampf(player_x, 32.0, size.x - 32.0)
	player_y = clampf(player_y, 132.0, size.y - 34.0)

	var firing := touch_shoot
	if control_mode == "keyboard":
		firing = firing or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER)
	else:
		firing = firing or (mouse_inside_game and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	if firing and shot_cooldown <= 0.0:
		_spawn_player_bullet()
		shot_cooldown = 0.19
	var burst_pressed := Input.is_key_pressed(KEY_B)
	if burst_pressed and not burst_press_latched:
		_activate_burst()
	burst_press_latched = burst_pressed


func _spawn_interval() -> float:
	return maxf(0.42, 1.16 - float(level - 1) * 0.045)


func _update_spawning(delta: float) -> void:
	if boss_active:
		return
	if spawn_remaining > 0:
		spawn_timer -= delta
		if spawn_timer <= 0.0:
			_spawn_enemy()
			spawn_remaining -= 1
			spawn_timer = _spawn_interval()
		return
	if not enemies.is_empty():
		clear_timer = -1.0
		return
	if waiting_for_boss:
		waiting_for_boss = false
		_spawn_boss()
		return
	if clear_timer < 0.0:
		clear_timer = 1.1
	else:
		clear_timer -= delta
		if clear_timer <= 0.0:
			if mode == "story" and level >= 5:
				_finish("win")
			else:
				level += 1
			_begin_level()


func _update_bullets(delta: float) -> void:
	for i in range(player_bullets.size() - 1, -1, -1):
		var bullet: Dictionary = player_bullets[i]
		bullet["x"] = float(bullet["x"]) + float(bullet.get("vx", 0.0)) * delta
		bullet["y"] = float(bullet["y"]) + float(bullet.get("vy", -590.0)) * delta
		if float(bullet["y"]) < 108.0 or float(bullet["x"]) < -20.0 or float(bullet["x"]) > size.x + 20.0:
			player_bullets.remove_at(i)
		else:
			player_bullets[i] = bullet
	for i in range(enemy_bullets.size() - 1, -1, -1):
		var bullet: Dictionary = enemy_bullets[i]
		bullet["x"] = float(bullet["x"]) + float(bullet["vx"]) * delta
		bullet["y"] = float(bullet["y"]) + float(bullet["vy"]) * delta
		if float(bullet["y"]) > size.y + 20.0 or float(bullet["x"]) < -20.0 or float(bullet["x"]) > size.x + 20.0:
			enemy_bullets.remove_at(i)
		else:
			enemy_bullets[i] = bullet


func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		enemy["phase"] = float(enemy["phase"]) + delta
		var kind := int(enemy["kind"])
		var x := float(enemy["x"])
		if kind == 1:
			x += sin(float(enemy["phase"]) * 2.1) * 42.0 * delta
		elif kind == 2:
			x += cos(float(enemy["phase"]) * 1.3) * 20.0 * delta
		enemy["x"] = clampf(x, 26.0, size.x - 26.0)
		enemy["y"] = float(enemy["y"]) + float(enemy["speed"]) * delta
		enemy["shot_timer"] = float(enemy["shot_timer"]) - delta
		if float(enemy["shot_timer"]) <= 0.0 and float(enemy["y"]) > 145.0:
			var toward_player := (Vector2(player_x, player_y) - Vector2(float(enemy["x"]), float(enemy["y"]))).normalized()
			_spawn_enemy_bullet(Vector2(float(enemy["x"]), float(enemy["y"]) + 10.0), toward_player * (115.0 + float(level) * 2.0))
			enemy["shot_timer"] = maxf(0.72, randf_range(2.8, 3.8) - float(level) * 0.045)
		if float(enemy["y"]) > size.y - 80.0:
			enemies.remove_at(i)
		else:
			enemies[i] = enemy


func _update_boss(delta: float) -> void:
	if not boss_active:
		return
	boss["phase"] = float(boss["phase"]) + delta
	boss["x"] = size.x * 0.5 + sin(float(boss["phase"]) * 0.75) * size.x * 0.27
	boss["y"] = move_toward(float(boss["y"]), 175.0, 48.0 * delta)
	boss["shot_timer"] = float(boss["shot_timer"]) - delta
	if float(boss["shot_timer"]) <= 0.0:
		var origin := Vector2(float(boss["x"]), float(boss["y"]) + 28.0)
		var direction := (Vector2(player_x, player_y) - origin).normalized()
		var speed := 145.0 + float(level) * 2.5
		var angle_pattern := [-0.25, 0.0, 0.25]
		if float(boss["hp"]) / float(boss["max_hp"]) < 0.5:
			angle_pattern = [-0.42, -0.21, 0.0, 0.21, 0.42]
		for angle in angle_pattern:
			_spawn_enemy_bullet(origin, direction.rotated(float(angle)) * speed)
		boss["shot_timer"] = maxf(0.34, 0.95 - float(level) * 0.02)


func _update_collisions() -> void:
	for bi in range(player_bullets.size() - 1, -1, -1):
		var bullet: Dictionary = player_bullets[bi]
		var bullet_pos := Vector2(float(bullet["x"]), float(bullet["y"]))
		var did_hit := false
		for ei in range(enemies.size() - 1, -1, -1):
			var enemy: Dictionary = enemies[ei]
			var enemy_pos := Vector2(float(enemy["x"]), float(enemy["y"]))
			var is_elite := bool(enemy.get("elite", false))
			if bullet_pos.distance_to(enemy_pos) < (31.0 if is_elite else 23.0):
				did_hit = true
				score += 1
				enemy["hp"] = int(enemy["hp"]) - int(bullet.get("damage", 1))
				_add_effect(bullet_pos, "+1", Color("70f4da"))
				AudioManager.play_sfx("hit")
				if int(enemy["hp"]) <= 0:
					score += 5
					if randf() < (0.46 if is_elite else 0.19):
						_spawn_powerup(enemy_pos)
					if is_elite:
						b_value += 1
						_add_effect(enemy_pos, "+5　B +1", Color("8af8ff"))
						if b_value >= 3:
							b_value = 0
							burst_charges += 1
							burst_ready_prompt_time = 3.5
							_add_effect(enemy_pos, "B 值已滿！", Color("9afaff"))
					else:
						_add_effect(enemy_pos, "+5", Color("ffca68"))
					AudioManager.play_sfx("destroy")
					enemies.remove_at(ei)
				else:
					enemies[ei] = enemy
					_add_effect(enemy_pos, "HIT", Color("ffd878"))
				break
		if not did_hit and boss_active:
			var boss_pos := Vector2(float(boss["x"]), float(boss["y"]))
			if bullet_pos.distance_to(boss_pos) < 63.0:
				did_hit = true
				score += 1
				boss["hp"] = int(boss["hp"]) - 1
				_add_effect(bullet_pos, "+1", Color("70f4da"))
				AudioManager.play_sfx("hit")
				if int(boss["hp"]) <= 0:
					score += 5
					_add_effect(boss_pos, "GLITCH CLEARED +5", Color("ffe071"))
					AudioManager.play_sfx("boss_clear")
					boss_active = false
					bosses_defeated += 1
					boss.clear()
					if mode == "story":
						_finish("win")
					else:
						level += 1
						_begin_level()
		if did_hit:
			player_bullets.remove_at(bi)

	if player_invulnerable > 0.0 or shield_buff_time > 0.0 or game_over:
		return
	for i in range(enemy_bullets.size() - 1, -1, -1):
		var shot: Dictionary = enemy_bullets[i]
		if Vector2(float(shot["x"]), float(shot["y"])).distance_to(Vector2(player_x, player_y)) < 23.0:
			enemy_bullets.remove_at(i)
			_hit_player()
			return
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		var collision_range := 40.0 if bool(enemy.get("elite", false)) else 31.0
		if Vector2(float(enemy["x"]), float(enemy["y"])).distance_to(Vector2(player_x, player_y)) < collision_range:
			enemies.remove_at(i)
			_hit_player()
			return
	if boss_active and Vector2(float(boss["x"]), float(boss["y"])).distance_to(Vector2(player_x, player_y)) < 56.0:
		_hit_player()


func _hit_player() -> void:
	player_invulnerable = 1.15
	_add_effect(Vector2(player_x, player_y), "OUCH!", Color("ffd34d"))
	AudioManager.play_sfx("hurt")
	if mode != "no_life":
		lives -= 1
		if lives <= 0:
			_finish("fail")


func _update_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var effect: Dictionary = effects[i]
		effect["time"] = float(effect["time"]) - delta
		effect["y"] = float(effect["y"]) - 24.0 * delta
		if float(effect["time"]) <= 0.0:
			effects.remove_at(i)
		else:
			effects[i] = effect


func _finish(outcome: String) -> void:
	if game_over:
		return
	game_over = true
	paused = false
	finished.emit({
		"mode": mode,
		"outcome": outcome,
		"score": score,
		"elapsed": elapsed,
		"level": level,
		"bosses": bosses_defeated
	})


func _pause_rect() -> Rect2:
	return Rect2(size.x * 0.14, size.y * 0.34, size.x * 0.72, size.y * 0.30)


func _resume_rect() -> Rect2:
	return Rect2(size.x * 0.2, size.y * 0.45, size.x * 0.6, 54.0)


func _stop_rect() -> Rect2:
	return Rect2(size.x * 0.2, size.y * 0.54, size.x * 0.6, 54.0)


func _pause_button_rect() -> Rect2:
	return Rect2(size.x - 58.0, 18.0, 38.0, 46.0)


func _burst_button_rect() -> Rect2:
	return Rect2(size.x - 108.0, size.y - 92.0, 94.0, 72.0)


func _show_touch_controls() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _handle_pause_click(point: Vector2) -> void:
	if _resume_rect().has_point(point):
		paused = false
	elif _stop_rect().has_point(point):
		_finish("stopped")
	queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S, KEY_SPACE, KEY_ENTER, KEY_B, KEY_ESCAPE]:
			control_mode = "keyboard"
		if event.keycode == KEY_ESCAPE:
			if not game_over:
				paused = not paused
				queue_redraw()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseMotion:
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			mouse_inside_game = true
			control_mode = "mouse"
			mouse_target = event.position
		else:
			mouse_inside_game = false
			control_mode = "keyboard"
	if paused:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_handle_pause_click(event.position)
		elif event is InputEventScreenTouch:
			if event.pressed:
				_handle_pause_click(event.position)
			else:
				touch_points.erase(event.index)
				_refresh_touch_state()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if _burst_button_rect().has_point(event.position):
			_activate_burst()
			get_viewport().set_input_as_handled()
			return
		if _pause_button_rect().has_point(event.position):
			paused = true
			queue_redraw()
			get_viewport().set_input_as_handled()
			return
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			mouse_inside_game = true
			control_mode = "mouse"
			mouse_target = event.position
	if event is InputEventScreenTouch:
		if event.pressed:
			if _pause_button_rect().has_point(event.position):
				paused = true
				queue_redraw()
				return
			if _burst_button_rect().has_point(event.position):
				_activate_burst()
				return
			touch_points[event.index] = event.position
			touch_target = event.position
			control_mode = "touch"
			_refresh_touch_state()
		else:
			touch_points.erase(event.index)
		_refresh_touch_state()
	elif event is InputEventScreenDrag:
		touch_points[event.index] = event.position
		touch_target = event.position
		control_mode = "touch"
		_refresh_touch_state()


func _refresh_touch_state() -> void:
	touch_shoot = not touch_points.is_empty()
	if touch_shoot:
		var active_points: Array = touch_points.values()
		touch_target = active_points.back()
		control_mode = "touch"
	elif control_mode == "touch":
		control_mode = "keyboard"


func _center_text(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for i in range(40):
		var x := fmod(float(i * 79 + 33), size.x)
		var y := fmod(float(i * 137 + 17) + elapsed * (20.0 + float(level) * 2.0), size.y)
		draw_circle(Vector2(x, y), 1.4, Color("3d70a6"))
	for y in range(145, int(size.y), 110):
		draw_line(Vector2(14, y), Vector2(size.x - 14, y), Color(0.15, 0.38, 0.72, 0.18), 1.0)

	draw_rect(Rect2(12, 12, size.x - 24, 108), Color("0b1d39"))
	draw_rect(Rect2(12, 12, size.x - 24, 108), Color("3c67a0"), false, 1.0)
	var font := get_theme_default_font()
	var minutes := int(floor(elapsed / 60.0))
	var seconds := int(elapsed) % 60
	if font != null:
		draw_string(font, Vector2(25, 43), "分數 %06d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("edf5ff"))
		draw_string(font, Vector2(25, 75), "時間 %02d:%02d" % [minutes, seconds], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("b4c9e4"))
		var life_label := "生命 ∞" if mode == "no_life" else "生命 %d" % lives
		var b_color := Color("ffd34d") if burst_charges > 0 or b_value > 0 else Color("a9bed8")
		draw_string(font, Vector2(size.x * 0.38, 43), "B %d/3" % b_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, b_color)
		draw_string(font, Vector2(size.x * 0.55, 43), life_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("ffd34d"))
		draw_string(font, Vector2(size.x * 0.38, 75), "%s　關卡 %02d" % [str(MODE_NAMES.get(mode, "故事模式")), level], HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("b4c9e4"))
		var buff_line := "道具：扇形彈幕 10 秒　／　無敵防護 3 秒"
		if spread_buff_time > 0.0 or shield_buff_time > 0.0:
			buff_line = "強化中："
			if spread_buff_time > 0.0:
				buff_line += "扇形 %.1f 秒　" % spread_buff_time
			if shield_buff_time > 0.0:
				buff_line += "無敵 %.1f 秒" % shield_buff_time
		draw_string(font, Vector2(25, 104), buff_line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 160.0, 11, Color("ffd34d") if spread_buff_time > 0.0 or shield_buff_time > 0.0 else Color("87a9d0"))
	var pause_rect := _pause_button_rect()
	draw_rect(pause_rect, Color("12315c"))
	draw_rect(pause_rect, Color("ffd34d"), false, 1.0)
	if font != null:
		draw_string(font, Vector2(pause_rect.position.x + 10, pause_rect.position.y + 30), "Ⅱ", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("ffd34d"))
	if boss_active:
		var bar_rect := Rect2(size.x * 0.2, 122, size.x * 0.6, 10)
		draw_rect(bar_rect, Color("1a2e53"))
		var ratio := clampf(float(boss.get("hp", 0)) / maxf(1.0, float(boss.get("max_hp", 1))), 0.0, 1.0)
		draw_rect(Rect2(bar_rect.position, Vector2(bar_rect.size.x * ratio, bar_rect.size.y)), Color("ffd34d"))
		if font != null:
			_center_text("GLITCH  •  %d / %d" % [int(boss.get("hp", 0)), int(boss.get("max_hp", 1))], 153, 13, Color("e5eeff"))

	if burst_time > 0.0:
		var spread_width := size.x / 3.0
		var lane_rect := Rect2(clampf(burst_center_x - spread_width * 0.5, 0.0, size.x - spread_width), 130.0, spread_width, size.y - 243.0)
		draw_rect(lane_rect, Color(0.2, 0.45, 1.0, 0.13))
		for i in range(7):
			var beam_x := lane_rect.position.x + spread_width * float(i) / 6.0
			draw_line(Vector2(beam_x, lane_rect.position.y), Vector2(beam_x, lane_rect.end.y), Color(1.0, 0.82, 0.3, 0.4), 2.0)
		if font != null:
			_center_text("B 值爆發　%.1f 秒" % burst_time, 180, 15, Color("ffd34d"))

	for bullet in player_bullets:
		var special_bullet := bool(bullet.get("special", false))
		var bullet_width := 5.0 if special_bullet else 3.0
		var bullet_length := 28.0 if special_bullet else 17.0
		var bullet_color := Color("ffe17a") if special_bullet else Color("8fc2ff")
		var bullet_pos := Vector2(float(bullet["x"]), float(bullet["y"]))
		var bullet_direction := Vector2(sin(float(bullet.get("angle", 0.0))), -cos(float(bullet.get("angle", 0.0))))
		draw_line(bullet_pos - bullet_direction * bullet_length * 0.5, bullet_pos + bullet_direction * bullet_length * 0.5, bullet_color, bullet_width)

	for powerup in powerups:
		var item_pos := Vector2(float(powerup["x"]), float(powerup["y"]))
		var fan_item := str(powerup["type"]) == "fan"
		var item_color := Color("ffd34d") if fan_item else Color("72afff")
		draw_circle(item_pos, 17.0 + sin(float(powerup["phase"])) * 2.0, Color(item_color.r, item_color.g, item_color.b, 0.2))
		draw_circle(item_pos, 12.0, Color("10294a"))
		draw_circle(item_pos, 12.0, item_color, false, 2.5)
		if font != null:
			var icon := "扇" if fan_item else "盾"
			draw_string(font, item_pos + Vector2(-8.0, 5.0), icon, HORIZONTAL_ALIGNMENT_LEFT, 18, 12, item_color)
	for bullet in enemy_bullets:
		draw_circle(Vector2(float(bullet["x"]), float(bullet["y"])), 5.0, Color("ff7189"))
	for enemy in enemies:
		var enemy_pos := Vector2(float(enemy["x"]), float(enemy["y"]))
		var is_elite := bool(enemy.get("elite", false))
		var half_width := 27.0 if is_elite else 19.0
		var half_height := 21.0 if is_elite else 15.0
		var color := Color("ffd15e") if is_elite else (Color("b966ff") if int(enemy["kind"]) == 0 else (Color("ff8c5e") if int(enemy["kind"]) == 1 else Color("e04e89")))
		draw_rect(Rect2(enemy_pos.x - half_width, enemy_pos.y - half_height, half_width * 2.0, half_height * 2.0), Color("14263b"))
		draw_rect(Rect2(enemy_pos.x - half_width, enemy_pos.y - half_height, half_width * 2.0, half_height * 2.0), color, false, 2.5 if is_elite else 2.0)
		draw_line(enemy_pos + Vector2(-half_width * 0.52, -4), enemy_pos + Vector2(half_width * 0.52, -4), color, 2.0)
		draw_circle(enemy_pos + Vector2(-7, 5), 3.0 if is_elite else 2.5, color)
		draw_circle(enemy_pos + Vector2(7, 5), 3.0 if is_elite else 2.5, color)
		if is_elite or int(enemy["hp"]) < int(enemy.get("max_hp", 2)):
			var bar_width := 43.0 if is_elite else 28.0
			var bar_x := enemy_pos.x - bar_width * 0.5
			draw_rect(Rect2(bar_x, enemy_pos.y - half_height - 8.0, bar_width, 4.0), Color("402c32"))
			var hp_ratio := float(enemy["hp"]) / maxf(1.0, float(enemy.get("max_hp", 2)))
			draw_rect(Rect2(bar_x, enemy_pos.y - half_height - 8.0, bar_width * hp_ratio, 4.0), color)
		if is_elite and font != null:
			draw_string(font, Vector2(enemy_pos.x, enemy_pos.y + half_height + 13.0), "菁英", HORIZONTAL_ALIGNMENT_CENTER, 48, 10, Color("ffe4a0"))

	if boss_active:
		var boss_pos := Vector2(float(boss["x"]), float(boss["y"]))
		draw_rect(Rect2(boss_pos.x - 66, boss_pos.y - 38, 132, 76), Color("10264a"))
		draw_rect(Rect2(boss_pos.x - 66, boss_pos.y - 38, 132, 76), Color("ffd34d"), false, 3.0)
		draw_rect(Rect2(boss_pos.x - 48, boss_pos.y - 18, 96, 12), Color("1b3a68"))
		draw_rect(Rect2(boss_pos.x - 48, boss_pos.y - 18, 96, 12), Color("4b9cff"))
		draw_circle(boss_pos + Vector2(-28, 12), 6, Color("ffd34d"))
		draw_circle(boss_pos + Vector2(28, 12), 6, Color("ffd34d"))
		if font != null:
			_center_text("GLITCH", boss_pos.y + 34, 14, Color("e5eeff"))

	if shield_buff_time > 0.0:
		var shield_center := Vector2(player_x, player_y)
		draw_circle(shield_center, 37.0, Color(0.22, 0.56, 1.0, 0.12))
		draw_circle(shield_center, 37.0, Color("ffd34d"), false, 2.0)
		draw_circle(shield_center, 31.0, Color("72afff"), false, 1.0)
	if (player_invulnerable <= 0.0 and shield_buff_time <= 0.0) or int(elapsed * 12.0) % 2 == 0:
		var center := Vector2(player_x, player_y)
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -25), center + Vector2(-23, 18), center + Vector2(0, 10), center + Vector2(23, 18)]), Color("4b9cff"))
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -15), center + Vector2(-7, 4), center + Vector2(7, 4)]), Color("e8f2ff"))
		draw_line(center + Vector2(-12, 14), center + Vector2(-18, 25), Color("ffd34d"), 3.0)
		draw_line(center + Vector2(12, 14), center + Vector2(18, 25), Color("ffd34d"), 3.0)

	for effect in effects:
		var alpha := clampf(float(effect["time"]) / 0.8, 0.0, 1.0)
		var color: Color = effect["color"]
		var faded := Color(color.r, color.g, color.b, alpha)
		if font != null:
			draw_string(font, Vector2(float(effect["x"]), float(effect["y"])), str(effect["label"]), HORIZONTAL_ALIGNMENT_CENTER, 110, 15, faded)

	if stage_banner_time > 0.0:
		var banner := "GLITCH 入侵！" if boss_active else "第 %d 關" % level
		_center_text(banner, size.y * 0.31, 25, Color("ffd34d"))

	if _show_touch_controls():
		if font != null:
			draw_string(font, Vector2(20.0, size.y - 24.0), "拖曳移動・觸控時自動射擊", HORIZONTAL_ALIGNMENT_LEFT, size.x - 155.0, 12, Color("ffd34d"))

	var burst_button := _burst_button_rect()
	var burst_ready := burst_charges > 0 and burst_cooldown_time <= 0.0
	draw_rect(burst_button, Color("1b5bab") if burst_ready else Color("10264a"))
	draw_rect(burst_button, Color("ffd34d") if burst_ready else Color("41699c"), false, 1.5)
	if font != null:
		var burst_label := "釋放 B 值" if burst_ready else ("冷卻中" if burst_cooldown_time > 0.0 else "B 值釋放")
		var burst_detail := "可用 %d 次" % burst_charges if burst_charges > 0 and burst_cooldown_time <= 0.0 else ("%.1f 秒" % burst_cooldown_time if burst_cooldown_time > 0.0 else "進度 %d/3" % b_value)
		var label_width := font.get_string_size(burst_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var detail_width := font.get_string_size(burst_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, Vector2(burst_button.position.x + (burst_button.size.x - label_width) * 0.5, burst_button.position.y + 29), burst_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("fff6dc") if burst_ready else Color("b4c9e4"))
		draw_string(font, Vector2(burst_button.position.x + (burst_button.size.x - detail_width) * 0.5, burst_button.position.y + 50), burst_detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ffd34d") if burst_charges > 0 else Color("87a9d0"))
		if burst_charges > 0:
			var badge_center := Vector2(burst_button.end.x - 2.0, burst_button.position.y + 3.0)
			draw_circle(badge_center, 14.0, Color("ffd34d"))
			draw_circle(badge_center, 14.0, Color("fff5ce"), false, 1.5)
			var badge_text := str(burst_charges) if burst_charges < 100 else "99+"
			var badge_width := font.get_string_size(badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string(font, Vector2(badge_center.x - badge_width * 0.5, badge_center.y + 5.0), badge_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("351e08"))

	if burst_ready_prompt_time > 0.0 and burst_charges > 0:
		var prompt_rect := Rect2(size.x * 0.08, size.y * 0.23, size.x * 0.84, 48.0)
		draw_rect(prompt_rect, Color(0.03, 0.16, 0.36, 0.95))
		draw_rect(prompt_rect, Color("ffd34d"), false, 1.5)
		var prompt_text := "B 值累積滿 3 格！右下角可釋放（可用 %d 次）" % burst_charges
		if burst_cooldown_time > 0.0:
			prompt_text = "已增加 B 值爆發次數！冷卻 %.0f 秒後可用" % burst_cooldown_time
		_center_text(prompt_text, prompt_rect.position.y + 30.0, 14, Color("fff0b3"))

	if buff_notice_time > 0.0 and font != null:
		var notice_rect := Rect2(size.x * 0.16, size.y * 0.18, size.x * 0.68, 42.0)
		draw_rect(notice_rect, Color("0c2850"))
		draw_rect(notice_rect, Color("ffd34d"), false, 1.5)
		_center_text(buff_notice_text, notice_rect.position.y + 27.0, 14, Color("fff0b3"))

	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.72))
		var panel := _pause_rect()
		draw_rect(panel, Color("10264a"))
		draw_rect(panel, Color("ffd34d"), false, 2.0)
		_center_text("暫停", panel.position.y + 43, 27, Color("e8fbff"))
		var resume := _resume_rect()
		draw_rect(resume, Color("2878e6"))
		_center_text("繼續遊玩", resume.position.y + 35, 18, Color("fff6dc"))
		var stop := _stop_rect()
		draw_rect(stop, Color("18273d"))
		draw_rect(stop, Color("47627a"), false, 1.0)
		_center_text("結束本次挑戰", stop.position.y + 35, 17, Color("d6e7f0"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		player_x = clampf(player_x, 32.0, maxf(32.0, size.x - 32.0))
		player_y = clampf(player_y, 132.0, maxf(132.0, size.y - 34.0))
		queue_redraw()
