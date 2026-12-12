extends Control

signal finished(data: Dictionary)

const ROUND_SECONDS := 90.0

var elapsed := 0.0
var spawn_timer := 0.7
var game_over := false
var paused := false
var players: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var player_shots: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []
var powerups: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var star_time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	players = [
		{"x": size.x * 0.25, "y": size.y * 0.80, "score": 0, "lives": 3, "fire": 0.0, "invuln": 0.0, "fan_time": 0.0, "fan_stacks": 0, "shield_time": 0.0},
		{"x": size.x * 0.75, "y": size.y * 0.80, "score": 0, "lives": 3, "fire": 0.0, "invuln": 0.0, "fan_time": 0.0, "fan_stacks": 0, "shield_time": 0.0}
	]
	randomize()
	queue_redraw()


func _process(delta: float) -> void:
	if game_over or paused:
		queue_redraw()
		return
	elapsed += delta
	star_time += delta
	_update_players(delta)
	_update_spawning(delta)
	_update_enemies(delta)
	_update_shots(delta)
	_update_powerups(delta)
	_update_collisions()
	_update_effects(delta)
	if elapsed >= ROUND_SECONDS:
		_finish_versus()
	queue_redraw()


func _update_players(delta: float) -> void:
	for index in range(2):
		var player: Dictionary = players[index]
		var direction := Vector2.ZERO
		var firing := false
		if index == 0:
			if Input.is_key_pressed(KEY_A):
				direction.x -= 1.0
			if Input.is_key_pressed(KEY_D):
				direction.x += 1.0
			if Input.is_key_pressed(KEY_W):
				direction.y -= 1.0
			if Input.is_key_pressed(KEY_S):
				direction.y += 1.0
			firing = Input.is_key_pressed(KEY_B)
		else:
			if Input.is_key_pressed(KEY_LEFT):
				direction.x -= 1.0
			if Input.is_key_pressed(KEY_RIGHT):
				direction.x += 1.0
			if Input.is_key_pressed(KEY_UP):
				direction.y -= 1.0
			if Input.is_key_pressed(KEY_DOWN):
				direction.y += 1.0
			firing = Input.is_key_pressed(KEY_2)
		if direction != Vector2.ZERO:
			var step := direction.normalized() * 330.0 * delta
			player["x"] = float(player["x"]) + step.x
			player["y"] = float(player["y"]) + step.y
		var half_width := size.x * 0.5
		var lane_left := 12.0 if index == 0 else half_width + 12.0
		var lane_right := half_width - 12.0 if index == 0 else size.x - 12.0
		player["x"] = clampf(float(player["x"]), lane_left + 20.0, lane_right - 20.0)
		player["y"] = clampf(float(player["y"]), 145.0, size.y - 35.0)
		player["fire"] = maxf(0.0, float(player["fire"]) - delta)
		player["invuln"] = maxf(0.0, float(player["invuln"]) - delta)
		player["fan_time"] = maxf(0.0, float(player["fan_time"]) - delta)
		if float(player["fan_time"]) <= 0.0:
			player["fan_stacks"] = 0
		player["shield_time"] = maxf(0.0, float(player["shield_time"]) - delta)
		if firing and float(player["fire"]) <= 0.0:
			_fire_player(index, player)
			player["fire"] = 0.19
		players[index] = player


func _fire_player(index: int, player: Dictionary) -> void:
	var stack_count := int(player["fan_stacks"]) if float(player["fan_time"]) > 0.0 else 0
	var bullet_count := 1 + stack_count * 2
	for shot_index in range(bullet_count):
		var angle := 0.0
		if bullet_count > 1:
			var max_angle := minf(0.62, 0.30 + float(stack_count - 1) * 0.07)
			angle = lerpf(-max_angle, max_angle, float(shot_index) / float(bullet_count - 1))
		var direction := Vector2(sin(angle), -cos(angle))
		player_shots.append({"x": float(player["x"]), "y": float(player["y"]) - 20.0, "vx": direction.x * 550.0, "vy": direction.y * 550.0, "owner": index})
	AudioManager.play_sfx("shoot")


func _update_spawning(delta: float) -> void:
	spawn_timer -= delta
	if spawn_timer > 0.0:
		return
	var lane := randi_range(0, 1)
	var left := 18.0 if lane == 0 else size.x * 0.5 + 18.0
	var right := size.x * 0.5 - 18.0 if lane == 0 else size.x - 18.0
	var elite := randf() < 0.18
	enemies.append({
		"x": randf_range(left + 22.0, right - 22.0),
		"y": 132.0,
		"lane": lane,
		"hp": 10 if elite else 2,
		"max_hp": 10 if elite else 2,
		"elite": elite,
		"speed": 58.0 + minf(110.0, elapsed * 1.0) + randf_range(0.0, 24.0),
		"phase": randf_range(0.0, TAU),
		"shot": randf_range(1.0, 2.0) if elite else randf_range(1.5, 2.8)
	})
	spawn_timer = maxf(0.34, 0.92 - elapsed * 0.004)


func _update_enemies(delta: float) -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		enemy["phase"] = float(enemy["phase"]) + delta
		enemy["x"] = float(enemy["x"]) + sin(float(enemy["phase"]) * 1.8) * 28.0 * delta
		enemy["y"] = float(enemy["y"]) + float(enemy["speed"]) * delta
		enemy["shot"] = float(enemy["shot"]) - delta
		if float(enemy["shot"]) <= 0.0:
			var lane_index := int(enemy["lane"])
			var target: Dictionary = players[lane_index]
			var origin := Vector2(float(enemy["x"]), float(enemy["y"]) + 12.0)
			var aim := (Vector2(float(target["x"]), float(target["y"])) - origin).normalized()
			enemy_shots.append({"x": origin.x, "y": origin.y, "vx": aim.x * (115.0 + elapsed * 0.28), "vy": aim.y * (115.0 + elapsed * 0.28), "lane": lane_index})
			enemy["shot"] = maxf(0.75, 2.75 - elapsed * 0.006)
		if float(enemy["y"]) > size.y + 28.0:
			enemies.remove_at(i)
		else:
			enemies[i] = enemy


func _update_shots(delta: float) -> void:
	for shots in [player_shots, enemy_shots]:
		for i in range(shots.size() - 1, -1, -1):
			var shot: Dictionary = shots[i]
			shot["x"] = float(shot["x"]) + float(shot["vx"]) * delta
			shot["y"] = float(shot["y"]) + float(shot["vy"]) * delta
			if float(shot["y"]) < 115.0 or float(shot["y"]) > size.y + 20.0 or float(shot["x"]) < 0.0 or float(shot["x"]) > size.x:
				shots.remove_at(i)
			else:
				shots[i] = shot


func _update_powerups(delta: float) -> void:
	for i in range(powerups.size() - 1, -1, -1):
		var item: Dictionary = powerups[i]
		item["phase"] = float(item["phase"]) + delta * 2.5
		item["y"] = float(item["y"]) + 72.0 * delta
		item["x"] = float(item["x"]) + sin(float(item["phase"])) * 14.0 * delta
		var lane := int(item["lane"])
		var player: Dictionary = players[lane]
		if Vector2(float(item["x"]), float(item["y"])).distance_to(Vector2(float(player["x"]), float(player["y"]))) < 28.0:
			if str(item["type"]) == "fan":
				player["fan_stacks"] = mini(5, int(player["fan_stacks"]) + 1)
				player["fan_time"] = 10.0
				_add_effect(Vector2(float(player["x"]), float(player["y"]) - 25.0), "扇形彈幕 %d 條" % (1 + int(player["fan_stacks"]) * 2), lane)
			else:
				player["shield_time"] = minf(15.0, float(player["shield_time"]) + 3.0)
				_add_effect(Vector2(float(player["x"]), float(player["y"]) - 25.0), "護盾 %.0f 秒" % float(player["shield_time"]), lane)
			players[lane] = player
			AudioManager.play_sfx("powerup")
			powerups.remove_at(i)
		elif float(item["y"]) > size.y + 24.0:
			powerups.remove_at(i)
		else:
			powerups[i] = item


func _update_collisions() -> void:
	for bi in range(player_shots.size() - 1, -1, -1):
		var shot: Dictionary = player_shots[bi]
		var owner := int(shot["owner"])
		var found := false
		for ei in range(enemies.size() - 1, -1, -1):
			var enemy: Dictionary = enemies[ei]
			if int(enemy["lane"]) != owner:
				continue
			if Vector2(float(shot["x"]), float(shot["y"])).distance_to(Vector2(float(enemy["x"]), float(enemy["y"]))) > (30.0 if bool(enemy["elite"]) else 22.0):
				continue
			found = true
			var player: Dictionary = players[owner]
			player["score"] = int(player["score"]) + 1
			players[owner] = player
			enemy["hp"] = int(enemy["hp"]) - 1
			_add_effect(Vector2(float(enemy["x"]), float(enemy["y"])), "+1", owner)
			AudioManager.play_sfx("hit")
			if int(enemy["hp"]) <= 0:
				player["score"] = int(player["score"]) + 5
				players[owner] = player
				if randf() < (0.40 if bool(enemy["elite"]) else 0.22):
					var left := 18.0 if owner == 0 else size.x * 0.5 + 18.0
					var right := size.x * 0.5 - 18.0 if owner == 0 else size.x - 18.0
					powerups.append({"x": clampf(float(enemy["x"]), left, right), "y": float(enemy["y"]), "lane": owner, "type": "fan" if randf() < 0.6 else "shield", "phase": 0.0})
				_add_effect(Vector2(float(enemy["x"]), float(enemy["y"])), "+5", owner)
				AudioManager.play_sfx("destroy")
				enemies.remove_at(ei)
			else:
				enemies[ei] = enemy
			player_shots.remove_at(bi)
			break
		if not found:
			continue

	for lane in range(2):
		var player: Dictionary = players[lane]
		if float(player["invuln"]) > 0.0 or float(player["shield_time"]) > 0.0 or int(player["lives"]) <= 0:
			continue
		var player_pos := Vector2(float(player["x"]), float(player["y"]))
		var hurt := false
		for i in range(enemy_shots.size() - 1, -1, -1):
			var shot: Dictionary = enemy_shots[i]
			if int(shot["lane"]) == lane and Vector2(float(shot["x"]), float(shot["y"])).distance_to(player_pos) < 21.0:
				enemy_shots.remove_at(i)
				hurt = true
				break
		if not hurt:
			for i in range(enemies.size() - 1, -1, -1):
				var enemy: Dictionary = enemies[i]
				if int(enemy["lane"]) == lane and Vector2(float(enemy["x"]), float(enemy["y"])).distance_to(player_pos) < 31.0:
					enemies.remove_at(i)
					hurt = true
					break
		if hurt:
			player["lives"] = maxi(0, int(player["lives"]) - 1)
			player["invuln"] = 1.0
			players[lane] = player
			_add_effect(player_pos, "受損！", lane)
			AudioManager.play_sfx("hurt")
			if int(player["lives"]) == 0:
				_finish_versus()
				return


func _add_effect(position: Vector2, label: String, lane: int) -> void:
	effects.append({"x": position.x, "y": position.y, "label": label, "lane": lane, "time": 0.8})


func _update_effects(delta: float) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var effect: Dictionary = effects[i]
		effect["time"] = float(effect["time"]) - delta
		effect["y"] = float(effect["y"]) - 24.0 * delta
		if float(effect["time"]) <= 0.0:
			effects.remove_at(i)
		else:
			effects[i] = effect


func _finish_versus() -> void:
	if game_over:
		return
	game_over = true
	var p1: Dictionary = players[0]
	var p2: Dictionary = players[1]
	var winner := 0
	if int(p1["lives"]) > int(p2["lives"]):
		winner = 1
	elif int(p2["lives"]) > int(p1["lives"]):
		winner = 2
	elif int(p1["score"]) > int(p2["score"]):
		winner = 1
	elif int(p2["score"]) > int(p1["score"]):
		winner = 2
	finished.emit({
		"mode": "versus",
		"outcome": "duel",
		"winner": winner,
		"score": int(p1["score"]) + int(p2["score"]),
		"elapsed": elapsed,
		"level": 1 + int(elapsed / 30.0),
		"bosses": 0,
		"p1_score": int(p1["score"]),
		"p2_score": int(p2["score"]),
		"p1_lives": int(p1["lives"]),
		"p2_lives": int(p2["lives"])
	})
	AudioManager.play_sfx("boss_clear")


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		paused = not paused
		AudioManager.play_sfx("click")
		get_viewport().set_input_as_handled()


func _center_text(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_player(index: int, player: Dictionary) -> void:
	if int(player["lives"]) <= 0:
		return
	if float(player["invuln"]) > 0.0 and int(elapsed * 12.0) % 2 == 1:
		return
	var center := Vector2(float(player["x"]), float(player["y"]))
	var color := Color("4b9cff") if index == 0 else Color("ffd34d")
	if float(player["shield_time"]) > 0.0:
		draw_circle(center, 32.0, Color(color.r, color.g, color.b, 0.13))
		draw_circle(center, 32.0, color, false, 2.0)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -23), center + Vector2(-21, 16), center + Vector2(0, 9), center + Vector2(21, 16)]), color)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -14), center + Vector2(-6, 3), center + Vector2(6, 3)]), Color("eff6ff"))
	draw_line(center + Vector2(-11, 12), center + Vector2(-16, 22), Color("ffd34d"), 2.5)
	draw_line(center + Vector2(11, 12), center + Vector2(16, 22), Color("ffd34d"), 2.5)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("071426"))
	for i in range(70):
		var x := fmod(float(i * 67 + 29), size.x)
		var speed := 35.0 + float(i % 6) * 13.0 + elapsed * 0.06
		var y := fmod(float(i * 131 + 23) + star_time * speed, size.y)
		var color := Color("ffd34d") if i % 15 == 0 else Color("5488bd")
		draw_line(Vector2(x, y - 5.0), Vector2(x, y), Color(color.r, color.g, color.b, 0.7), 1.2)
	var split_x := size.x * 0.5
	draw_rect(Rect2(Vector2.ZERO, Vector2(split_x, size.y)), Color(0.04, 0.14, 0.29, 0.24))
	draw_rect(Rect2(Vector2(split_x, 0.0), Vector2(split_x, size.y)), Color(0.24, 0.17, 0.04, 0.12))
	draw_line(Vector2(split_x, 118.0), Vector2(split_x, size.y - 12.0), Color("ffd34d"), 2.0)
	draw_rect(Rect2(12.0, 12.0, size.x - 24.0, 91.0), Color("0b1d39"))
	draw_rect(Rect2(12.0, 12.0, size.x - 24.0, 91.0), Color("3c67a0"), false, 1.0)
	var font := get_theme_default_font()
	if font != null:
		var p1: Dictionary = players[0]
		var p2: Dictionary = players[1]
		draw_string(font, Vector2(25, 40), "玩家 1　分數 %05d" % int(p1["score"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("c9e3ff"))
		draw_string(font, Vector2(25, 68), "生命 %d　扇形 %d 條　護盾 %.0f 秒" % [int(p1["lives"]), 1 + int(p1["fan_stacks"]) * 2 if float(p1["fan_time"]) > 0.0 else 1, float(p1["shield_time"])], HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.42, 10, Color("83b8f2"))
		draw_string(font, Vector2(split_x + 13.0, 40), "玩家 2　分數 %05d" % int(p2["score"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffe494"))
		draw_string(font, Vector2(split_x + 13.0, 68), "生命 %d　扇形 %d 條　護盾 %.0f 秒" % [int(p2["lives"]), 1 + int(p2["fan_stacks"]) * 2 if float(p2["fan_time"]) > 0.0 else 1, float(p2["shield_time"])], HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.42, 10, Color("e8c865"))
		var remain := maxi(0, int(ROUND_SECONDS - elapsed))
		_center_text("%02d:%02d" % [remain / 60, remain % 60], 94.0, 12, Color("e8f2ff"))
		draw_string(font, Vector2(20.0, 120.0), "P1 WASD 移動／B 射擊", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("83b8f2"))
		draw_string(font, Vector2(split_x + 14.0, 120.0), "P2 方向鍵移動／上排 2 射擊", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("ffe494"))
		_center_text("90 秒生存對戰　・　擦撞敵彈與 BUG 會失去生命　・　Esc 暫停", size.y - 15.0, 11, Color("9bb4d0"))

	for shot in player_shots:
		var color := Color("86c3ff") if int(shot["owner"]) == 0 else Color("ffe17a")
		draw_line(Vector2(float(shot["x"]), float(shot["y"]) - 8.0), Vector2(float(shot["x"]), float(shot["y"]) + 8.0), color, 3.0)
	for shot in enemy_shots:
		draw_circle(Vector2(float(shot["x"]), float(shot["y"])), 4.5, Color("ff7189"))
	for enemy in enemies:
		var center := Vector2(float(enemy["x"]), float(enemy["y"]))
		var radius := 23.0 if bool(enemy["elite"]) else 17.0
		var color := Color("ffd34d") if bool(enemy["elite"]) else Color("d86af5")
		draw_rect(Rect2(center.x - radius, center.y - radius * 0.72, radius * 2.0, radius * 1.44), Color("14263b"))
		draw_rect(Rect2(center.x - radius, center.y - radius * 0.72, radius * 2.0, radius * 1.44), color, false, 2.0)
		draw_circle(center + Vector2(-6.0, 2.0), 2.5, color)
		draw_circle(center + Vector2(6.0, 2.0), 2.5, color)
		if bool(enemy["elite"]) or int(enemy["hp"]) < int(enemy["max_hp"]):
			var bar := Rect2(center.x - radius, center.y - radius - 8.0, radius * 2.0, 3.0)
			draw_rect(bar, Color("422d41"))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(enemy["hp"]) / float(enemy["max_hp"]), bar.size.y)), color)
	for item in powerups:
		var center := Vector2(float(item["x"]), float(item["y"]))
		var is_fan := str(item["type"]) == "fan"
		var color := Color("ffd34d") if is_fan else Color("72afff")
		draw_circle(center, 12.0, Color("10294a"))
		draw_circle(center, 12.0, color, false, 2.0)
		if font != null:
			draw_string(font, center + Vector2(-7.0, 5.0), "扇" if is_fan else "盾", HORIZONTAL_ALIGNMENT_LEFT, 17, 11, color)
	for i in range(2):
		_draw_player(i, players[i])
	for effect in effects:
		if font != null:
			var alpha := clampf(float(effect["time"]) / 0.8, 0.0, 1.0)
			var color := Color("86c3ff") if int(effect["lane"]) == 0 else Color("ffe494")
			draw_string(font, Vector2(float(effect["x"]), float(effect["y"])), str(effect["label"]), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 13, Color(color.r, color.g, color.b, alpha))
	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.75))
		_center_text("暫停　・　按 Esc 繼續", size.y * 0.52, 27, Color("ffd34d"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and players.size() == 2:
		players[0]["x"] = clampf(float(players[0]["x"]), 36.0, size.x * 0.5 - 24.0)
		players[1]["x"] = clampf(float(players[1]["x"]), size.x * 0.5 + 24.0, size.x - 36.0)
		queue_redraw()
