extends Control

signal finished(data: Dictionary)
signal replay_requested(mode: String, difficulty: String)
signal home_requested

const MODE_NAMES := {"story": "故事模式", "endless": "無盡模式", "no_life": "無欠模式"}
const DIFFICULTY_NAMES := {"easy": "簡單", "normal": "普通", "hard": "困難", "crazy": "瘋了嗎！"}
const DIFFICULTY_DENSITIES := {"easy": 1, "normal": 2, "hard": 3, "crazy": 4}
# 0.5 cm is about 19 logical pixels at 96 DPI. This square is both the real
# player hitbox and the red in-game hitbox guide.
const PLAYER_HITBOX_SIZE := Vector2(19.0, 19.0)

var mode := "story"
var difficulty := "easy"
var intro_time := 3.0
var score := 0
var lives := 3
var max_lives := 3
var buff_counts := {"fan": 0, "shield": 0, "speed": 0, "heart": 0, "b": 0}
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
var spread_buff_stacks := 0
var shield_buff_time := 0.0
var speed_buff_time := 0.0
var speed_buff_level := 0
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
var pause_selection := 0
var game_over := false
var player_bullets: Array = []
var enemy_bullets: Array = []
var enemies: Array = []
var powerups: Array = []
var effects: Array = []
var burst_press_latched := false
var burst_time := 0.0
var burst_fire_timer := 0.0
var burst_center_x := 270.0
var stage_banner_time := 0.0
var background_scroll := 0.0


func configure(selected_mode: String, selected_difficulty: String = "easy") -> void:
	mode = selected_mode
	difficulty = selected_difficulty


func _bullet_density() -> int:
	return int(DIFFICULTY_DENSITIES.get(difficulty, 1))


func _ready() -> void:
	randomize()
	player_x = size.x * 0.5
	player_y = size.y * 0.84
	_begin_level()
	queue_redraw()


func _begin_level() -> void:
	spawn_remaining = mini(6 + level * 2, 64)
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
		"phase": 0.0,
		"dash_state": "idle",
		"dash_timer": 0.0,
		"dash_cooldown": randf_range(3.0, 4.0),
		"dash_from": Vector2(size.x * 0.5, 165.0),
		"dash_target": Vector2(size.x * 0.5, 165.0),
		"dash_progress": 0.0,
		"dash_kind": "left"
	}
	stage_banner_time = 2.2


func _spawn_player_bullet() -> void:
	var angles := [0.0]
	if spread_buff_time > 0.0 and spread_buff_stacks > 0:
		angles.clear()
		var bullet_count := 1 + spread_buff_stacks * 2
		var max_angle := minf(0.62, 0.30 + float(spread_buff_stacks - 1) * 0.07)
		for i in range(bullet_count):
			angles.append(lerpf(-max_angle, max_angle, float(i) / float(maxi(1, bullet_count - 1))))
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
			"fan": angles.size() > 1,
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
	if burst_cooldown_time > 0.0:
		AudioManager.play_sfx("b_denied")
		_add_effect(Vector2(player_x, player_y - 36.0), "B 值爆發冷卻中", Color("ffc96c"))
		return
	if burst_charges <= 0:
		_add_effect(Vector2(player_x, player_y - 36.0), "還沒有可用的 B 值爆發", Color("ffc96c"))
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


func _spawn_powerup(origin: Vector2, fixed_type: String = "") -> void:
	var powerup_type := fixed_type
	if powerup_type.is_empty():
		var roll := randf()
		powerup_type = "fan" if roll < 0.43 else ("shield" if roll < 0.76 else "speed")
	powerups.append({
		"x": origin.x,
		"y": origin.y,
		"type": powerup_type,
		"speed": 74.0 + float(level) * 1.3,
		"phase": randf_range(0.0, TAU)
	})


func _collect_powerup(powerup: Dictionary) -> void:
	var powerup_type := str(powerup["type"])
	var is_healing := false
	if buff_counts.has(powerup_type):
		buff_counts[powerup_type] = int(buff_counts[powerup_type]) + 1
	if powerup_type == "b":
		b_value += 1
		buff_notice_text = "B 值 +1　%d／3" % b_value
		_add_effect(Vector2(player_x, player_y - 38.0), "B 值 +1！", Color("8af8ff"))
		if b_value >= 3:
			b_value -= 3
			burst_charges += 1
			burst_ready_prompt_time = 3.5
			_add_effect(Vector2(player_x, player_y - 58.0), "B 值爆發已充能！", Color("9afaff"))
	elif powerup_type == "fan":
		spread_buff_stacks = mini(5, spread_buff_stacks + 1)
		spread_buff_time = 10.0
		var fan_bullets := 1 + spread_buff_stacks * 2
		buff_notice_text = "扇形彈幕 × %d　%d 條　10 秒" % [spread_buff_stacks, fan_bullets]
		_add_effect(Vector2(player_x, player_y - 38.0), "彈幕增至 %d 條！" % fan_bullets, Color("ffd34d"))
	elif powerup_type == "shield":
		shield_buff_time = minf(15.0, shield_buff_time + 3.0)
		buff_notice_text = "無敵防護　%.0f 秒" % shield_buff_time
		_add_effect(Vector2(player_x, player_y - 38.0), "無視攻擊　%.0f 秒" % shield_buff_time, Color("76b5ff"))
	elif powerup_type == "heart":
		is_healing = true
		if lives < max_lives:
			lives = mini(max_lives, lives + 1)
			buff_notice_text = "生命恢復　%d／%d" % [lives, max_lives]
			_add_effect(Vector2(player_x, player_y - 38.0), "生命 +1　%d／%d" % [lives, max_lives], Color("ff8eae"))
		else:
			max_lives += 1
			lives += 1
			buff_notice_text = "永久生命上限 +1　%d／%d" % [lives, max_lives]
			_add_effect(Vector2(player_x, player_y - 38.0), "生命上限永久 +1！　%d／%d" % [lives, max_lives], Color("ffd34d"))
	else:
		speed_buff_level = mini(2, speed_buff_level + 1)
		speed_buff_time += 5.0
		buff_notice_text = "移速提升 %.1f 倍　%.1f 秒" % [1.5 if speed_buff_level == 1 else 2.0, speed_buff_time]
		_add_effect(Vector2(player_x, player_y - 38.0), "移速 ×%.1f！" % (1.5 if speed_buff_level == 1 else 2.0), Color("ffd34d"))
	buff_notice_time = 2.0
	AudioManager.play_sfx("heal" if is_healing else "powerup")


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
		# Keep the background scroll independent from level and difficulty changes.
		background_scroll = fmod(background_scroll + 110.0 * delta, maxf(1.0, size.y))
		if intro_time > 0.0:
			intro_time = maxf(0.0, intro_time - delta)
			queue_redraw()
			return
		elapsed += delta
		burst_cooldown_time = maxf(0.0, burst_cooldown_time - delta)
		burst_ready_prompt_time = maxf(0.0, burst_ready_prompt_time - delta)
		spread_buff_time = maxf(0.0, spread_buff_time - delta)
		if spread_buff_time <= 0.0:
			spread_buff_stacks = 0
		shield_buff_time = maxf(0.0, shield_buff_time - delta)
		speed_buff_time = maxf(0.0, speed_buff_time - delta)
		if speed_buff_time <= 0.0:
			speed_buff_level = 0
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
	if Input.is_key_pressed(GameSettings.get_key("move_left")):
		direction.x -= 1.0
	if Input.is_key_pressed(GameSettings.get_key("move_right")):
		direction.x += 1.0
	if Input.is_key_pressed(GameSettings.get_key("move_up")):
		direction.y -= 1.0
	if Input.is_key_pressed(GameSettings.get_key("move_down")):
		direction.y += 1.0
	if direction != Vector2.ZERO:
		var speed_multiplier := 1.0 if speed_buff_level == 0 else (1.5 if speed_buff_level == 1 else 2.0)
		var movement := direction.normalized() * 340.0 * speed_multiplier * delta
		player_x += movement.x
		player_y += movement.y
	player_x = clampf(player_x, 32.0, size.x - 32.0)
	# Keep the ship below the HUD and the boss health label while allowing
	# vertical dodging throughout the rest of the play field.
	var top_play_y := 195.0 if boss_active else 160.0
	player_y = clampf(player_y, top_play_y, size.y - 34.0)

	var firing := Input.is_key_pressed(GameSettings.get_key("fire"))
	if firing and shot_cooldown <= 0.0:
		_spawn_player_bullet()
		shot_cooldown = 0.19
	var burst_pressed := Input.is_key_pressed(GameSettings.get_key("burst"))
	if burst_pressed and not burst_press_latched:
		_activate_burst()
	burst_press_latched = burst_pressed


func _spawn_interval() -> float:
	return maxf(0.36, 1.16 - float(level - 1) * 0.045)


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
			var origin := Vector2(float(enemy["x"]), float(enemy["y"]) + 10.0)
			var toward_player := (Vector2(player_x, player_y) - origin).normalized()
			var density := _bullet_density()
			var fan_width := 0.07 + float(density - 1) * 0.045
			for shot_index in range(density):
				var fan_ratio := 0.0 if density == 1 else lerpf(-1.0, 1.0, float(shot_index) / float(density - 1))
				_spawn_enemy_bullet(origin, toward_player.rotated(fan_ratio * fan_width) * (115.0 + float(level) * 2.0))
			enemy["shot_timer"] = maxf(0.55, randf_range(2.8, 3.8) - float(level) * 0.045)
		if float(enemy["y"]) > size.y - 80.0:
			enemies.remove_at(i)
		else:
			enemies[i] = enemy


func _update_boss(delta: float) -> void:
	if not boss_active:
		return
	boss["phase"] = float(boss["phase"]) + delta
	var boss_position := Vector2(float(boss["x"]), float(boss["y"]))
	var dash_state := str(boss.get("dash_state", "idle"))
	var progress_value := 0.0
	var eased_progress := 0.0
	var dash_from: Vector2 = boss.get("dash_from", boss_position)
	var dash_target: Vector2 = boss.get("dash_target", boss_position)
	if dash_state == "warning":
		boss["dash_timer"] = float(boss["dash_timer"]) - delta
		if float(boss["dash_timer"]) <= 0.0:
			boss["dash_state"] = "dash"
			boss["dash_from"] = boss_position
			boss["dash_progress"] = 0.0
			_add_effect(boss_position, "GLITCH 突襲！", Color("ff7189"))
	elif dash_state == "dash":
		progress_value = minf(1.0, float(boss["dash_progress"]) + delta / 0.38)
		boss["dash_progress"] = progress_value
		eased_progress = progress_value * progress_value * (3.0 - 2.0 * progress_value)
		dash_from = boss["dash_from"]
		boss_position = dash_from.lerp(dash_target, eased_progress)
		if progress_value >= 1.0:
			boss_position = dash_target
			boss["dash_state"] = "attack"
			boss["dash_timer"] = 0.58
			_boss_dash_attack(boss_position, str(boss["dash_kind"]))
	elif dash_state == "attack":
		boss["dash_timer"] = float(boss["dash_timer"]) - delta
		if float(boss["dash_timer"]) <= 0.0:
			boss["dash_state"] = "return"
			boss["dash_from"] = boss_position
			boss["dash_target"] = Vector2(size.x * 0.5, 175.0)
			boss["dash_progress"] = 0.0
	elif dash_state == "return":
		progress_value = minf(1.0, float(boss["dash_progress"]) + delta / 0.42)
		boss["dash_progress"] = progress_value
		eased_progress = progress_value * progress_value * (3.0 - 2.0 * progress_value)
		dash_from = boss["dash_from"]
		boss_position = dash_from.lerp(dash_target, eased_progress)
		if progress_value >= 1.0:
			boss_position = dash_target
			boss["dash_state"] = "idle"
			boss["dash_cooldown"] = randf_range(3.0, 4.3)
	else:
		boss_position.x = size.x * 0.5 + sin(float(boss["phase"]) * 0.75) * size.x * 0.27
		boss_position.y = move_toward(boss_position.y, 175.0, 48.0 * delta)
		boss["dash_cooldown"] = float(boss["dash_cooldown"]) - delta
		if float(boss["dash_cooldown"]) <= 0.0:
			var target_kind: String = ["left", "right", "below"][randi_range(0, 2)]
			var target := Vector2.ZERO
			match target_kind:
				"left":
					target = Vector2(82.0, randf_range(155.0, 225.0))
				"right":
					target = Vector2(size.x - 82.0, randf_range(155.0, 225.0))
				_:
					target = Vector2(clampf(player_x, 82.0, size.x - 82.0), minf(size.y - 135.0, size.y * 0.64))
			boss["dash_state"] = "warning"
			boss["dash_timer"] = 0.62
			boss["dash_target"] = target
			boss["dash_kind"] = target_kind
			_add_effect(target, "GLITCH 鎖定位置！", Color("ffd34d"))
	boss["x"] = boss_position.x
	boss["y"] = boss_position.y
	boss["shot_timer"] = float(boss["shot_timer"]) - delta
	if float(boss["shot_timer"]) <= 0.0:
		var origin := Vector2(float(boss["x"]), float(boss["y"]) + 28.0)
		var direction := (Vector2(player_x, player_y) - origin).normalized()
		var speed := 145.0 + float(level) * 2.5
		var angle_pattern := [-0.25, 0.0, 0.25]
		if float(boss["hp"]) / float(boss["max_hp"]) < 0.5:
			angle_pattern = [-0.42, -0.21, 0.0, 0.21, 0.42]
		var density := _bullet_density()
		var bullet_count := angle_pattern.size() * density
		for shot_index in range(bullet_count):
			var angle := lerpf(float(angle_pattern[0]), float(angle_pattern[angle_pattern.size() - 1]), float(shot_index) / float(maxi(1, bullet_count - 1)))
			_spawn_enemy_bullet(origin, direction.rotated(angle) * speed)
		boss["shot_timer"] = maxf(0.28, 0.95 - float(level) * 0.02)


func _boss_dash_attack(origin: Vector2, dash_kind: String) -> void:
	_add_effect(origin, "GLITCH 衝刺攻擊！", Color("ff7189"))
	var speed := 190.0
	var density := _bullet_density()
	if dash_kind == "below":
		var bullet_count := 8 * density
		for i in range(bullet_count):
			var angle := TAU * float(i) / float(bullet_count)
			_spawn_enemy_bullet(origin, Vector2(cos(angle), sin(angle)) * speed)
	else:
		var direction := (Vector2(player_x, player_y) - origin).normalized()
		var bullet_count := 5 * density
		for i in range(bullet_count):
			var angle := lerpf(-0.34, 0.34, float(i) / float(maxi(1, bullet_count - 1)))
			_spawn_enemy_bullet(origin, direction.rotated(angle) * speed)


func _player_hitbox_rect() -> Rect2:
	return Rect2(Vector2(player_x, player_y) - PLAYER_HITBOX_SIZE * 0.5, PLAYER_HITBOX_SIZE)


func _circle_hits_player(center: Vector2, radius: float) -> bool:
	var hitbox := _player_hitbox_rect()
	var closest := Vector2(clampf(center.x, hitbox.position.x, hitbox.end.x), clampf(center.y, hitbox.position.y, hitbox.end.y))
	return closest.distance_to(center) <= radius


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
					if is_elite:
						var buff_types := ["fan", "shield", "speed"]
						_spawn_powerup(enemy_pos + Vector2(-22.0, -8.0), str(buff_types[randi_range(0, buff_types.size() - 1)]))
						_spawn_powerup(enemy_pos + Vector2(22.0, -8.0), str(buff_types[randi_range(0, buff_types.size() - 1)]))
						_spawn_powerup(enemy_pos + Vector2(0.0, 16.0), "b")
						_add_effect(enemy_pos, "+5　掉落 2 個隨機 BUFF ＋ B 值", Color("8af8ff"))
					else:
						if randf() < 0.10:
							_spawn_powerup(enemy_pos, "heart")
							_add_effect(enemy_pos, "+5　心心掉落！", Color("ff8eae"))
						else:
							_add_effect(enemy_pos, "+5", Color("ffca68"))
						if randf() < 0.19:
							_spawn_powerup(enemy_pos)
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
		if _circle_hits_player(Vector2(float(shot["x"]), float(shot["y"])), 5.0):
			enemy_bullets.remove_at(i)
			_hit_player()
			return
	for i in range(enemies.size() - 1, -1, -1):
		var enemy: Dictionary = enemies[i]
		var half_width := 27.0 if bool(enemy.get("elite", false)) else 19.0
		var half_height := 21.0 if bool(enemy.get("elite", false)) else 15.0
		var enemy_rect := Rect2(float(enemy["x"]) - half_width, float(enemy["y"]) - half_height, half_width * 2.0, half_height * 2.0)
		if enemy_rect.intersects(_player_hitbox_rect()):
			enemies.remove_at(i)
			_hit_player()
			return
	if boss_active:
		var boss_rect := Rect2(float(boss["x"]) - 66.0, float(boss["y"]) - 38.0, 132.0, 76.0)
		if boss_rect.intersects(_player_hitbox_rect()):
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
		"difficulty": difficulty,
		"outcome": outcome,
		"score": score,
		"elapsed": elapsed,
		"level": level,
		"bosses": bosses_defeated,
		"lives": lives,
		"max_lives": max_lives,
		"buff_counts": buff_counts.duplicate(true),
		"background_scroll": background_scroll
	})


func _pause_panel() -> Rect2:
	return Rect2(size.x * 0.18, size.y * 0.25, size.x * 0.64, size.y * 0.5)


func _pause_option_rect(index: int) -> Rect2:
	return Rect2(size.x * 0.24, size.y * 0.39 + float(index) * 62.0, size.x * 0.52, 48.0)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if intro_time > 0.0 and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		intro_time = 0.0
		AudioManager.play_sfx("click")
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if intro_time > 0.0:
		return
	if paused:
		if event.keycode == KEY_ESCAPE:
			paused = false
			AudioManager.play_sfx("click")
		elif event.keycode in [KEY_UP, KEY_DOWN]:
			pause_selection = posmod(pause_selection + (1 if event.keycode == KEY_DOWN else -1), 3)
			AudioManager.play_sfx("select")
		elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			AudioManager.play_sfx("click")
			match pause_selection:
				0:
					paused = false
				1:
					replay_requested.emit(mode, difficulty)
				2:
					home_requested.emit()
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if event.keycode == KEY_ESCAPE and not game_over:
		paused = true
		pause_selection = 0
		AudioManager.play_sfx("click")
		queue_redraw()
		get_viewport().set_input_as_handled()


func _center_text(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_buff_icon(center: Vector2, kind: String) -> void:
	if kind == "fan":
		var pivot := center + Vector2(0.0, 4.0)
		for angle in [-0.72, -0.36, 0.0, 0.36, 0.72]:
			var tip := pivot + Vector2(sin(float(angle)), -cos(float(angle))) * 9.0
			draw_line(pivot, tip, Color("ffd34d"), 2.2)
		draw_arc(pivot, 9.0, -2.35, -0.79, 12, Color("ffd34d"), 1.5)
	elif kind == "b":
		draw_circle(center, 9.0, Color("10294a"))
		draw_circle(center, 9.0, Color("8af8ff"), false, 2.0)
		var font := get_theme_default_font()
		if font != null:
			draw_string(font, center + Vector2(-4.0, 5.0), "B", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("e8ffff"))
	elif kind == "shield":
		var points := PackedVector2Array([center + Vector2(0, -10), center + Vector2(9, -6), center + Vector2(7, 4), center + Vector2(0, 10), center + Vector2(-7, 4), center + Vector2(-9, -6)])
		draw_colored_polygon(points, Color(0.27, 0.61, 1.0, 0.45))
		draw_polyline(points, Color("9bceff"), 2.0, true)
	elif kind == "heart":
		var heart_color := Color("ff6288")
		draw_circle(center + Vector2(-4.0, -3.0), 5.5, heart_color)
		draw_circle(center + Vector2(4.0, -3.0), 5.5, heart_color)
		draw_colored_polygon(PackedVector2Array([center + Vector2(-9.0, -1.0), center + Vector2(9.0, -1.0), center + Vector2(0.0, 9.0)]), heart_color)
	else:
		var shoe := PackedVector2Array([center + Vector2(-6, -9), center + Vector2(1, -9), center + Vector2(3, -2), center + Vector2(9, 2), center + Vector2(9, 7), center + Vector2(-8, 7), center + Vector2(-8, 3), center + Vector2(-4, 1)])
		draw_colored_polygon(shoe, Color("ffd34d"))
		draw_polyline(shoe, Color("fff1a6"), 1.5, true)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("100d22"))
	# Twilight gradients, drifting sakura and shrine silhouettes give the danmaku
	# field a hand-crafted, late-90s Japanese arcade mood without external art.
	var bands := [Color("17102f"), Color("1b1537"), Color("11182f"), Color("0b1428")]
	for band in range(bands.size()):
		var band_height := size.y / float(bands.size())
		draw_rect(Rect2(0.0, float(band) * band_height, size.x, band_height + 1.0), bands[band])
	var moon := Vector2(size.x * 0.82, size.y * 0.31)
	draw_circle(moon, 61.0, Color(0.9, 0.71, 0.67, 0.09))
	draw_circle(moon, 46.0, Color(0.88, 0.75, 0.72, 0.12))
	var gate_y := size.y * 0.62
	draw_rect(Rect2(size.x * 0.68, gate_y, size.x * 0.025, size.y * 0.21), Color(0.58, 0.21, 0.35, 0.15))
	draw_rect(Rect2(size.x * 0.91, gate_y, size.x * 0.025, size.y * 0.21), Color(0.58, 0.21, 0.35, 0.15))
	draw_rect(Rect2(size.x * 0.65, gate_y, size.x * 0.31, 5.0), Color(0.85, 0.43, 0.47, 0.25))
	draw_rect(Rect2(size.x * 0.67, gate_y - 8.0, size.x * 0.27, 4.0), Color(0.92, 0.73, 0.43, 0.32))
	# Repeating downward star trails make the ship feel like it is rushing forward.
	for i in range(68):
		var x := fmod(float(i * 79 + 33), size.x)
		var speed := 34.0 + float(i % 6) * 15.0
		var y := fmod(float(i * 137 + 17) + background_scroll * (speed / 100.0), size.y)
		var trail := 3.0 + float(i % 5) * 2.5
		var tint := Color("f2c66d") if i % 13 == 0 else Color("8997cd")
		draw_line(Vector2(x, y - trail), Vector2(x, y), Color(tint.r, tint.g, tint.b, 0.68), 1.0 if i % 4 else 1.5)
	for i in range(19):
		var x := fmod(float(i * 83 + 41), size.x)
		var y := fmod(float(i * 127 + 53) + background_scroll * 0.34, size.y)
		var petal := Vector2(x, y)
		var petal_shape := PackedVector2Array([petal + Vector2(0, -4), petal + Vector2(3, 0), petal + Vector2(0, 4), petal + Vector2(-3, 0)])
		draw_colored_polygon(petal_shape, Color(0.96, 0.46, 0.64, 0.63))
	for y in range(145, int(size.y), 110):
		draw_line(Vector2(14, y), Vector2(size.x - 14, y), Color(0.58, 0.32, 0.59, 0.19), 1.0)

	draw_rect(Rect2(12, 12, size.x - 24, 108), Color("1a142f"))
	draw_rect(Rect2(12, 12, size.x - 24, 108), Color("a17b6b"), false, 1.0)
	var font := get_theme_default_font()
	var minutes := int(floor(elapsed / 60.0))
	var seconds := int(elapsed) % 60
	if font != null:
		draw_string(font, Vector2(25, 43), "分數 %06d" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("fff0da"))
		draw_string(font, Vector2(25, 75), "時間 %02d:%02d" % [minutes, seconds], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("d1c1d0"))
		var life_label := "生命 ∞" if mode == "no_life" else "生命 %d/%d" % [lives, max_lives]
		var b_color := Color("f0c36d") if burst_charges > 0 or b_value > 0 else Color("b3a9c5")
		draw_string(font, Vector2(size.x * 0.38, 43), "B %d/3" % b_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, b_color)
		draw_string(font, Vector2(size.x * 0.55, 43), life_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("f0c36d"))
		draw_string(font, Vector2(size.x * 0.38, 75), "%s・%s（彈幕 ×%d）　關卡 %02d" % [str(MODE_NAMES.get(mode, "故事模式")), str(DIFFICULTY_NAMES.get(difficulty, "簡單")), _bullet_density(), level], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("d1c1d0"))
		var buff_line := "道具：扇形可疊加（每次 +2 條）　／　護盾每次 +3 秒"
		if spread_buff_time > 0.0 or shield_buff_time > 0.0 or speed_buff_time > 0.0:
			buff_line = "強化中："
			if spread_buff_time > 0.0:
				buff_line += "扇形 %d 條・%.1f 秒　" % [1 + spread_buff_stacks * 2, spread_buff_time]
			if shield_buff_time > 0.0:
				buff_line += "無敵 %.1f 秒" % shield_buff_time
			if speed_buff_time > 0.0:
				buff_line += "移速 ×%.1f・%.1f 秒" % [1.5 if speed_buff_level == 1 else 2.0, speed_buff_time]
		draw_string(font, Vector2(25, 104), buff_line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 160.0, 11, Color("ffd34d") if spread_buff_time > 0.0 or shield_buff_time > 0.0 or speed_buff_time > 0.0 else Color("87a9d0"))
		draw_string(font, Vector2(size.x - 106.0, 42.0), "Esc 暫停", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("ffd34d"))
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
		var bullet_color := Color("ffe17a") if special_bullet or bool(bullet.get("fan", false)) else Color("8fc2ff")
		var bullet_pos := Vector2(float(bullet["x"]), float(bullet["y"]))
		var bullet_direction := Vector2(sin(float(bullet.get("angle", 0.0))), -cos(float(bullet.get("angle", 0.0))))
		draw_line(bullet_pos - bullet_direction * bullet_length * 0.5, bullet_pos + bullet_direction * bullet_length * 0.5, bullet_color, bullet_width)

	for powerup in powerups:
		var item_pos := Vector2(float(powerup["x"]), float(powerup["y"]))
		var powerup_type := str(powerup["type"])
		var item_color := Color("ff7189") if powerup_type == "heart" else (Color("ffd34d") if powerup_type in ["fan", "speed"] else (Color("8af8ff") if powerup_type == "b" else Color("72afff")))
		draw_circle(item_pos, 17.0 + sin(float(powerup["phase"])) * 2.0, Color(item_color.r, item_color.g, item_color.b, 0.2))
		draw_circle(item_pos, 12.0, Color("10294a"))
		draw_circle(item_pos, 12.0, item_color, false, 2.5)
		_draw_buff_icon(item_pos, powerup_type)
	for bullet in enemy_bullets:
		draw_circle(Vector2(float(bullet["x"]), float(bullet["y"])), 5.0, Color("ff7189"))
	for enemy in enemies:
		var enemy_pos := Vector2(float(enemy["x"]), float(enemy["y"]))
		var is_elite := bool(enemy.get("elite", false))
		var half_width := 27.0 if is_elite else 19.0
		var half_height := 21.0 if is_elite else 15.0
		var color := Color("f0c36d") if is_elite else (Color("bb75df") if int(enemy["kind"]) == 0 else (Color("ef785f") if int(enemy["kind"]) == 1 else Color("db648d")))
		var shell := PackedVector2Array([enemy_pos + Vector2(0, -half_height), enemy_pos + Vector2(half_width, -3), enemy_pos + Vector2(half_width * 0.64, half_height), enemy_pos + Vector2(0, half_height * 0.66), enemy_pos + Vector2(-half_width * 0.64, half_height), enemy_pos + Vector2(-half_width, -3)])
		draw_colored_polygon(shell, Color("22192e"))
		draw_polyline(PackedVector2Array([shell[0], shell[1], shell[2], shell[3], shell[4], shell[5], shell[0]]), color, 2.5 if is_elite else 1.8, true)
		draw_line(enemy_pos + Vector2(-half_width * 0.52, -4), enemy_pos + Vector2(half_width * 0.52, -4), color, 2.0)
		draw_circle(enemy_pos + Vector2(-7, 5), 3.0 if is_elite else 2.5, Color("ffe6c2"))
		draw_circle(enemy_pos + Vector2(7, 5), 3.0 if is_elite else 2.5, Color("ffe6c2"))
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
		draw_colored_polygon(PackedVector2Array([boss_pos + Vector2(0, -49), boss_pos + Vector2(58, -16), boss_pos + Vector2(46, 38), boss_pos + Vector2(0, 51), boss_pos + Vector2(-46, 38), boss_pos + Vector2(-58, -16)]), Color("30172f"))
		draw_arc(boss_pos, 56.0, PI * 0.11, PI * 0.89, 28, Color("f0c36d"), 2.5)
		draw_rect(Rect2(boss_pos.x - 48, boss_pos.y - 18, 96, 12), Color("432048"))
		draw_rect(Rect2(boss_pos.x - 48, boss_pos.y - 18, 96, 12), Color("4b9cff"))
		draw_circle(boss_pos + Vector2(-28, 12), 6, Color("ffd34d"))
		draw_circle(boss_pos + Vector2(28, 12), 6, Color("ffd34d"))
		if font != null:
			_center_text("GLITCH", boss_pos.y + 34, 14, Color("e5eeff"))
		if str(boss.get("dash_state", "idle")) == "warning":
			var dash_target: Vector2 = boss["dash_target"]
			draw_line(boss_pos, dash_target, Color(1.0, 0.83, 0.3, 0.62), 2.0)
			var marker := Rect2(dash_target - Vector2(30.0, 23.0), Vector2(60.0, 46.0))
			draw_rect(marker, Color(1.0, 0.24, 0.31, 0.13))
			draw_rect(marker, Color("ff7189"), false, 2.0)

	if shield_buff_time > 0.0:
		var shield_center := Vector2(player_x, player_y)
		draw_circle(shield_center, 37.0, Color(0.22, 0.56, 1.0, 0.12))
		draw_circle(shield_center, 37.0, Color("ffd34d"), false, 2.0)
		draw_circle(shield_center, 31.0, Color("72afff"), false, 1.0)
	if (player_invulnerable <= 0.0 and shield_buff_time <= 0.0) or int(elapsed * 12.0) % 2 == 0:
		var center := Vector2(player_x, player_y)
		draw_circle(center, 27.0, Color(0.62, 0.43, 0.86, 0.12))
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -27), center + Vector2(-10, -8), center + Vector2(-28, 12), center + Vector2(-21, 21), center + Vector2(-5, 14), center + Vector2(0, 20), center + Vector2(5, 14), center + Vector2(21, 21), center + Vector2(28, 12), center + Vector2(10, -8)]), Color("6589d5"))
		draw_polyline(PackedVector2Array([center + Vector2(0, -27), center + Vector2(-10, -8), center + Vector2(-28, 12), center + Vector2(-21, 21), center + Vector2(-5, 14), center + Vector2(0, 20), center + Vector2(5, 14), center + Vector2(21, 21), center + Vector2(28, 12), center + Vector2(10, -8), center + Vector2(0, -27)]), Color("eacb92"), 1.2, true)
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -16), center + Vector2(-6, 3), center + Vector2(6, 3)]), Color("fff0da"))
		draw_colored_polygon(PackedVector2Array([center + Vector2(-22, 16), center + Vector2(-10, 17), center + Vector2(-5, 23), center + Vector2(-17, 22)]), Color("d95b72"))
		draw_colored_polygon(PackedVector2Array([center + Vector2(22, 16), center + Vector2(10, 17), center + Vector2(5, 23), center + Vector2(17, 22)]), Color("d95b72"))
	var hitbox_rect := _player_hitbox_rect()
	draw_rect(hitbox_rect, Color(1.0, 0.16, 0.24, 0.26))
	draw_rect(hitbox_rect, Color("ff304f"), false, 1.5)

	for effect in effects:
		var alpha := clampf(float(effect["time"]) / 0.8, 0.0, 1.0)
		var color: Color = effect["color"]
		var faded := Color(color.r, color.g, color.b, alpha)
		if font != null:
			draw_string(font, Vector2(float(effect["x"]), float(effect["y"])), str(effect["label"]), HORIZONTAL_ALIGNMENT_CENTER, 110, 15, faded)

	if stage_banner_time > 0.0:
		var banner := "GLITCH 入侵！" if boss_active else "第 %d 關" % level
		_center_text(banner, size.y * 0.31, 25, Color("ffd34d"))

	var burst_ready := burst_charges > 0 and burst_cooldown_time <= 0.0
	if font != null:
		var burst_label := "B 鍵釋放！" if burst_ready else ("B 冷卻 %.1f 秒" % burst_cooldown_time if burst_cooldown_time > 0.0 else "B 鍵：%d/3" % b_value)
		var burst_detail := "可用次數 %d" % burst_charges if burst_charges > 0 and burst_cooldown_time <= 0.0 else "B 值累積中"
		draw_string(font, Vector2(size.x - 200.0, size.y - 42.0), burst_label, HORIZONTAL_ALIGNMENT_RIGHT, 180.0, 15, Color("ffd34d") if burst_ready else Color("b4c9e4"))
		draw_string(font, Vector2(size.x - 200.0, size.y - 22.0), burst_detail, HORIZONTAL_ALIGNMENT_RIGHT, 180.0, 11, Color("ffd34d") if burst_charges > 0 else Color("87a9d0"))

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
		var panel := _pause_panel()
		draw_rect(panel, Color("10264a"))
		draw_rect(panel, Color("ffd34d"), false, 2.0)
		_center_text("暫停", panel.position.y + 38.0, 24, Color("e8fbff"))
		var pause_labels := ["繼續遊玩", "重新開始", "回到首頁"]
		for i in range(pause_labels.size()):
			var option := _pause_option_rect(i)
			draw_rect(option, Color("2878e6") if i == pause_selection else Color("18273d"))
			draw_rect(option, Color("ffd34d") if i == pause_selection else Color("47627a"), false, 2.0 if i == pause_selection else 1.0)
			_center_text(pause_labels[i], option.position.y + 31.0, 17, Color("fff6dc"))
		_center_text("↑／↓ 選擇　Enter 確認　Esc 繼續", panel.end.y - 14.0, 11, Color("c1b2ca"))

	if intro_time > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.78))
		var intro_panel := Rect2(size.x * 0.13, size.y * 0.31, size.x * 0.74, size.y * 0.38)
		draw_rect(intro_panel, Color("10264a"))
		draw_rect(intro_panel, Color("ffd34d"), false, 2.0)
		_center_text("操作說明", intro_panel.position.y + 40.0, 25, Color("ffd34d"))
		_center_text("W A S D：全方向移動", intro_panel.position.y + 82.0, 16, Color("fff0da"))
		_center_text("空白鍵：射擊　B：釋放 B 值", intro_panel.position.y + 111.0, 16, Color("fff0da"))
		_center_text("閃避敵方攻擊並打倒 GLITCH！", intro_panel.position.y + 144.0, 15, Color("b9cbd8"))
		_center_text("♥ 心心：小兵 10% 掉落；滿血時永久 +1 生命上限", intro_panel.position.y + 169.0, 13, Color("ff9ab4"))
		_center_text("%.1f 秒後開始　・　按 Enter 立即開始" % intro_time, intro_panel.end.y - 17.0, 13, Color("ffd34d"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		player_x = clampf(player_x, 32.0, maxf(32.0, size.x - 32.0))
		player_y = clampf(player_y, 132.0, maxf(132.0, size.y - 34.0))
		queue_redraw()
