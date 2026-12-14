extends Control

signal finished(data: Dictionary)
signal back_to_lobby
signal retry_requested(network_mode: String, role: String, room_code: String)
signal home_requested

const ROUND_SECONDS := 90.0

var elapsed := 0.0
var spawn_timer := 0.7
var game_over := false
var paused := false
var pause_selection := 0
var intro_time := 3.0
var players: Array[Dictionary] = []
var enemies: Array[Dictionary] = []
var player_shots: Array[Dictionary] = []
var enemy_shots: Array[Dictionary] = []
var powerups: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var star_time := 0.0
var network_mode := false
var network_role := ""
var room_code := ""
var network_status := ""
var network_connected := false
var network_loading_time := 0.0
var network_sync_timer := 0.0
var copied_notice_time := 0.0
var remote_input: Dictionary = {"left": false, "right": false, "up": false, "down": false, "fire": false, "burst": false}
var peer_script_requested := false
var peer_started := false
var result_payload: Dictionary = {}


func configure(connection_mode: String, role: String = "", code: String = "") -> void:
	network_mode = connection_mode == "online"
	network_role = role
	room_code = code


func _ready() -> void:
	players = [
		{"x": size.x * 0.25, "y": size.y * 0.80, "score": 0, "lives": 3, "fire": 0.0, "invuln": 0.0, "fan_time": 0.0, "fan_stacks": 0, "shield_time": 0.0, "speed_time": 0.0, "speed_level": 0, "buff_counts": {"fan": 0, "shield": 0, "speed": 0}, "b_value": 0, "b_charges": 0, "b_cooldown": 0.0, "b_time": 0.0, "b_fire": 0.0, "b_held": false},
		{"x": size.x * 0.75, "y": size.y * 0.80, "score": 0, "lives": 3, "fire": 0.0, "invuln": 0.0, "fan_time": 0.0, "fan_stacks": 0, "shield_time": 0.0, "speed_time": 0.0, "speed_level": 0, "buff_counts": {"fan": 0, "shield": 0, "speed": 0}, "b_value": 0, "b_charges": 0, "b_cooldown": 0.0, "b_time": 0.0, "b_fire": 0.0, "b_held": false}
	]
	randomize()
	if network_mode:
		_begin_online_setup()
	queue_redraw()


func _process(delta: float) -> void:
	star_time += delta
	copied_notice_time = maxf(0.0, copied_notice_time - delta)
	if network_mode:
		if peer_started:
			_poll_online_connection()
		else:
			_poll_online_setup()
		if not network_connected:
			network_loading_time += delta
			var host_is_waiting := network_role == "host" and network_status.begins_with("房間已建立")
			if network_loading_time > 30.0 and not host_is_waiting and not network_status.begins_with("連線失敗"):
				network_status = "連線逾時，請檢查網路或房號後重試。"
			queue_redraw()
			return
	if network_mode and network_role == "guest":
		_send_guest_input(delta)
		queue_redraw()
		return
	if game_over or paused:
		queue_redraw()
		return
	if intro_time > 0.0:
		intro_time = maxf(0.0, intro_time - delta)
		queue_redraw()
		return
	elapsed += delta
	_update_players(delta)
	_update_spawning(delta)
	_update_enemies(delta)
	_update_shots(delta)
	_update_powerups(delta)
	_update_collisions()
	_update_effects(delta)
	if elapsed >= ROUND_SECONDS:
		_finish_versus()
	if network_mode:
		network_sync_timer -= delta
		if network_sync_timer <= 0.0:
			_send_online_snapshot()
			network_sync_timer = 0.07
	queue_redraw()


func _update_players(delta: float) -> void:
	for index in range(2):
		var player: Dictionary = players[index]
		var controls := _read_controls(index)
		var direction := Vector2.ZERO
		if bool(controls["left"]):
			direction.x -= 1.0
		if bool(controls["right"]):
			direction.x += 1.0
		if bool(controls["up"]):
			direction.y -= 1.0
		if bool(controls["down"]):
			direction.y += 1.0
		if direction != Vector2.ZERO:
			var speed_level := int(player["speed_level"])
			var speed_multiplier := 1.0 if speed_level == 0 else (1.5 if speed_level == 1 else 2.0)
			var step := direction.normalized() * 330.0 * speed_multiplier * delta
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
		player["b_cooldown"] = maxf(0.0, float(player["b_cooldown"]) - delta)
		player["b_time"] = maxf(0.0, float(player["b_time"]) - delta)
		player["b_fire"] = maxf(0.0, float(player["b_fire"]) - delta)
		if float(player["fan_time"]) <= 0.0:
			player["fan_stacks"] = 0
		player["shield_time"] = maxf(0.0, float(player["shield_time"]) - delta)
		player["speed_time"] = maxf(0.0, float(player["speed_time"]) - delta)
		if float(player["speed_time"]) <= 0.0:
			player["speed_level"] = 0
		if bool(controls["fire"]) and float(player["fire"]) <= 0.0:
			_fire_player(index, player)
			player["fire"] = 0.19
		if bool(controls["burst"]) and not bool(player["b_held"]):
			_activate_player_burst(index, player)
		player["b_held"] = bool(controls["burst"])
		if float(player["b_time"]) > 0.0 and float(player["b_fire"]) <= 0.0:
			_spawn_burst_volley(index, player)
			player["b_fire"] = 0.18
		players[index] = player


func _read_controls(index: int) -> Dictionary:
	if network_mode and network_role == "host" and index == 1:
		return remote_input
	if index == 0:
		return {
			"left": Input.is_key_pressed(KEY_A),
			"right": Input.is_key_pressed(KEY_D),
			"up": Input.is_key_pressed(KEY_W),
			"down": Input.is_key_pressed(KEY_S),
			"fire": Input.is_key_pressed(KEY_SPACE),
			"burst": Input.is_key_pressed(KEY_B)
		}
	return {
		"left": Input.is_key_pressed(KEY_LEFT),
		"right": Input.is_key_pressed(KEY_RIGHT),
		"up": Input.is_key_pressed(KEY_UP),
		"down": Input.is_key_pressed(KEY_DOWN),
		"fire": Input.is_key_pressed(KEY_2),
		"burst": Input.is_key_pressed(KEY_5)
	}


func _fire_player(index: int, player: Dictionary) -> void:
	var stack_count := int(player["fan_stacks"]) if float(player["fan_time"]) > 0.0 else 0
	var bullet_count := 1 + stack_count * 2
	for shot_index in range(bullet_count):
		var angle := 0.0
		if bullet_count > 1:
			var max_angle := minf(0.62, 0.30 + float(stack_count - 1) * 0.07)
			angle = lerpf(-max_angle, max_angle, float(shot_index) / float(bullet_count - 1))
		var direction := Vector2(sin(angle), -cos(angle))
		player_shots.append({"x": float(player["x"]), "y": float(player["y"]) - 20.0, "vx": direction.x * 550.0, "vy": direction.y * 550.0, "owner": index, "damage": 1, "special": false, "fan": bullet_count > 1})
	AudioManager.play_sfx("shoot")


func _activate_player_burst(index: int, player: Dictionary) -> void:
	if float(player["b_cooldown"]) > 0.0:
		AudioManager.play_sfx("b_denied")
		return
	if int(player["b_charges"]) <= 0:
		return
	player["b_charges"] = int(player["b_charges"]) - 1
	player["b_cooldown"] = 10.0
	player["b_time"] = 5.0
	player["b_fire"] = 0.0
	_add_effect(Vector2(float(player["x"]), float(player["y"]) - 30.0), "B 值爆發！", index)
	AudioManager.play_sfx("burst")


func _spawn_burst_volley(index: int, player: Dictionary) -> void:
	var lane_width := size.x * 0.5
	var spread_width := lane_width / 3.0
	var lane_left := 0.0 if index == 0 else lane_width
	for i in range(7):
		var x := float(player["x"]) - spread_width * 0.5 + spread_width * float(i) / 6.0
		x = clampf(x, lane_left + 14.0, lane_left + lane_width - 14.0)
		player_shots.append({"x": x, "y": float(player["y"]) - 22.0, "vx": 0.0, "vy": -820.0, "owner": index, "damage": 3, "special": true})


func _begin_online_setup() -> void:
	if not OS.has_feature("web"):
		network_status = "網路房間僅支援 Web 網頁版。"
		return
	network_status = "正在載入 PeerJS 線上連線模組…"
	_poll_online_setup()


func _poll_online_setup() -> void:
	if not OS.has_feature("web"):
		return
	var peer_ready := bool(JavaScriptBridge.eval("typeof window.Peer === 'function'", true))
	if peer_ready:
		_create_peer()
		return
	var js_state := str(JavaScriptBridge.eval("window.__debugHeroesPeerStatus || ''", true))
	if js_state == "error":
		network_status = "PeerJS 載入失敗，請確認可連上 unpkg.com。"
		return
	if peer_script_requested:
		return
	peer_script_requested = true
	JavaScriptBridge.eval("""
	(function () {
	  if (window.__debugHeroesPeerStatus || window.Peer) return;
	  window.__debugHeroesPeerStatus = 'loading';
	  var script = document.createElement('script');
	  script.src = 'https://unpkg.com/peerjs@1.5.5/dist/peerjs.min.js';
	  script.onload = function () { window.__debugHeroesPeerStatus = 'ready'; };
	  script.onerror = function () { window.__debugHeroesPeerStatus = 'error'; };
	  document.head.appendChild(script);
	})();
	""")


func _create_peer() -> void:
	if peer_started:
		return
	peer_started = true
	var host_id := "debugheroes-%s" % room_code
	var peer_options := "{host:'0.peerjs.com', port:443, path:'/', secure:true, debug:1}"
	var is_host := "true" if network_role == "host" else "false"
	var js_host_id := JSON.stringify(host_id)
	var js_script := """
	(function () {
	  try {
	    window.__debugHeroesNetStatus = 'opening';
	    window.__debugHeroesNetIncoming = [];
	    window.__debugHeroesNetConn = null;
	    var options = %s;
	    var isHost = %s;
	    var hostId = %s;
	    var peer = isHost ? new Peer(hostId, options) : new Peer(options);
	    window.__debugHeroesNetPeer = peer;
	    function attach(conn) {
	      if (window.__debugHeroesNetConn && window.__debugHeroesNetConn !== conn) {
	        conn.close();
	        return;
	      }
	      window.__debugHeroesNetConn = conn;
	      conn.on('open', function () { window.__debugHeroesNetStatus = 'connected'; });
	      conn.on('data', function (data) {
	        window.__debugHeroesNetIncoming.push(typeof data === 'string' ? data : JSON.stringify(data));
	      });
	      conn.on('close', function () { window.__debugHeroesNetStatus = 'closed'; });
	      conn.on('error', function (err) {
	        window.__debugHeroesNetStatus = 'error:' + (err.type || err.message || 'connection');
	      });
	    }
	    peer.on('open', function () {
	      if (isHost) {
	        window.__debugHeroesNetStatus = 'waiting';
	      } else {
	        window.__debugHeroesNetStatus = 'connecting';
	        attach(peer.connect(hostId, {reliable:true, serialization:'json'}));
	      }
	    });
	    peer.on('connection', attach);
	    peer.on('error', function (err) {
	      window.__debugHeroesNetStatus = 'error:' + (err.type || err.message || 'peer');
	    });
	  } catch (err) {
	    window.__debugHeroesNetStatus = 'error:' + (err.message || err);
	  }
	})();
	""" % [peer_options, is_host, js_host_id]
	JavaScriptBridge.eval(js_script, true)
	network_status = "正在連接配對服務…"


func _poll_online_connection() -> void:
	if not OS.has_feature("web"):
		return
	var state := str(JavaScriptBridge.eval("window.__debugHeroesNetStatus || ''", true))
	if state == "waiting":
		network_status = "房間已建立，等待另一位玩家加入。"
	elif state == "connecting":
		network_status = "正在加入房間 %s…" % room_code
	elif state == "connected" and not network_connected:
		network_connected = true
		reset_network_clock()
		network_status = "玩家已連線，開始除錯！"
		if network_role == "host":
			_send_online_snapshot()
		else:
			_send_network_packet({"kind": "hello", "version": 1})
	elif state.begins_with("error:"):
		network_status = "連線失敗：%s" % state.trim_prefix("error:")
	elif state == "closed":
		network_status = "對方已離線。"
		if network_connected and not game_over:
			_finish_versus()
		return
	var raw_messages := str(JavaScriptBridge.eval("JSON.stringify((window.__debugHeroesNetIncoming || []).splice(0))", true))
	var messages: Variant = JSON.parse_string(raw_messages)
	if messages is Array:
		for raw_message in messages:
			var packet: Variant = JSON.parse_string(str(raw_message))
			if packet is Dictionary:
				_apply_online_packet(packet)


func reset_network_clock() -> void:
	elapsed = 0.0
	spawn_timer = 0.8


func _send_network_packet(packet: Dictionary) -> void:
	if not network_connected or not OS.has_feature("web"):
		return
	var payload := JSON.stringify(packet)
	var js_payload := JSON.stringify(payload)
	JavaScriptBridge.eval("if (window.__debugHeroesNetConn && window.__debugHeroesNetConn.open) window.__debugHeroesNetConn.send(%s);" % js_payload, true)


func _apply_online_packet(packet: Dictionary) -> void:
	if network_role == "host" and str(packet.get("kind", "")) == "input":
		var received_controls: Variant = packet.get("controls", {})
		if received_controls is Dictionary:
			remote_input = received_controls
		return
	if network_role != "guest" or str(packet.get("kind", "")) != "state":
		return
	players = _dictionary_array(packet.get("players", []))
	enemies = _dictionary_array(packet.get("enemies", []))
	player_shots = _dictionary_array(packet.get("player_shots", []))
	enemy_shots = _dictionary_array(packet.get("enemy_shots", []))
	powerups = _dictionary_array(packet.get("powerups", []))
	effects = _dictionary_array(packet.get("effects", []))
	elapsed = float(packet.get("elapsed", elapsed))
	intro_time = float(packet.get("intro_time", intro_time))
	if bool(packet.get("finished", false)) and not game_over:
		game_over = true
		network_status = "對戰結束"
		finished.emit(packet.get("result", {}))
	queue_redraw()


func _dictionary_array(value: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if value is Array:
		for item in value:
			if item is Dictionary:
				result.append(item)
	return result


func _send_guest_input(delta: float) -> void:
	network_sync_timer -= delta
	if network_sync_timer > 0.0:
		return
	var controls := _read_controls(1)
	if paused:
		controls = {"left": false, "right": false, "up": false, "down": false, "fire": false, "burst": false}
	_send_network_packet({"kind": "input", "controls": controls})
	network_sync_timer = 0.055


func _send_online_snapshot() -> void:
	if not network_mode or network_role != "host" or not network_connected:
		return
	var snapshot := {
		"kind": "state",
		"elapsed": elapsed,
		"intro_time": intro_time,
		"players": players,
		"enemies": enemies,
		"player_shots": player_shots,
		"enemy_shots": enemy_shots,
		"powerups": powerups,
		"effects": effects,
		"finished": game_over,
		"result": result_payload
	}
	_send_network_packet(snapshot)


func _close_peer() -> void:
	if OS.has_feature("web") and peer_started:
		JavaScriptBridge.eval("if (window.__debugHeroesNetPeer) window.__debugHeroesNetPeer.destroy(); window.__debugHeroesNetPeer = null; window.__debugHeroesNetConn = null;", true)
	network_connected = false
	peer_started = false


func _exit_tree() -> void:
	_close_peer()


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
			var kind := str(item["type"])
			var buff_counts: Dictionary = player.get("buff_counts", {"fan": 0, "shield": 0, "speed": 0})
			buff_counts[kind] = int(buff_counts.get(kind, 0)) + 1
			player["buff_counts"] = buff_counts
			if kind == "fan":
				player["fan_stacks"] = mini(5, int(player["fan_stacks"]) + 1)
				player["fan_time"] = 10.0
				_add_effect(Vector2(float(player["x"]), float(player["y"]) - 25.0), "扇形彈幕 %d 條" % (1 + int(player["fan_stacks"]) * 2), lane)
			elif kind == "shield":
				player["shield_time"] = minf(15.0, float(player["shield_time"]) + 3.0)
				_add_effect(Vector2(float(player["x"]), float(player["y"]) - 25.0), "護盾 %.0f 秒" % float(player["shield_time"]), lane)
			else:
				player["speed_level"] = mini(2, int(player["speed_level"]) + 1)
				player["speed_time"] = float(player["speed_time"]) + 5.0
				var multiplier := 1.5 if int(player["speed_level"]) == 1 else 2.0
				_add_effect(Vector2(float(player["x"]), float(player["y"]) - 25.0), "移速 ×%.1f　%.0f 秒" % [multiplier, float(player["speed_time"])], lane)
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
			enemy["hp"] = int(enemy["hp"]) - int(shot.get("damage", 1))
			_add_effect(Vector2(float(enemy["x"]), float(enemy["y"])), "+1", owner)
			AudioManager.play_sfx("hit")
			if int(enemy["hp"]) <= 0:
				player["score"] = int(player["score"]) + 5
				if bool(enemy["elite"]):
					player["b_value"] = int(player["b_value"]) + 1
					if int(player["b_value"]) >= 3:
						player["b_value"] = 0
						player["b_charges"] = int(player["b_charges"]) + 1
						_add_effect(Vector2(float(enemy["x"]), float(enemy["y"]) - 18.0), "B 值充能 +1", owner)
				players[owner] = player
				if randf() < (0.40 if bool(enemy["elite"]) else 0.22):
					var left := 18.0 if owner == 0 else size.x * 0.5 + 18.0
					var right := size.x * 0.5 - 18.0 if owner == 0 else size.x - 18.0
					var roll := randf()
					var kind := "fan" if roll < 0.43 else ("shield" if roll < 0.76 else "speed")
					powerups.append({"x": clampf(float(enemy["x"]), left, right), "y": float(enemy["y"]), "lane": owner, "type": kind, "phase": 0.0})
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
	result_payload = {
		"mode": "versus_online" if network_mode else "versus",
		"outcome": "duel",
		"winner": winner,
		"score": int(p1["score"]) + int(p2["score"]),
		"elapsed": elapsed,
		"level": 1 + int(elapsed / 30.0),
		"bosses": 0,
		"p1_score": int(p1["score"]),
		"p2_score": int(p2["score"]),
		"p1_lives": int(p1["lives"]),
		"p2_lives": int(p2["lives"]),
		"p1_buff_counts": p1.get("buff_counts", {}).duplicate(true),
		"p2_buff_counts": p2.get("buff_counts", {}).duplicate(true)
	}
	if network_mode and network_role == "host":
		_send_online_snapshot()
		await get_tree().create_timer(0.2).timeout
	finished.emit(result_payload)
	AudioManager.play_sfx("boss_clear")


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if network_mode and network_role == "host" and not network_connected and _room_copy_rect().has_point(event.position):
			DisplayServer.clipboard_set(room_code)
			copied_notice_time = 2.0
			AudioManager.play_sfx("click")
			get_viewport().set_input_as_handled()
			queue_redraw()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	# A pending network connection keeps the intro overlay active, so handle
	# Escape first to let the player cancel while waiting for a peer.
	if event.keycode == KEY_ESCAPE and network_mode and not network_connected:
		_close_peer()
		back_to_lobby.emit()
		get_viewport().set_input_as_handled()
		return
	if intro_time > 0.0 and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		intro_time = 0.0
		AudioManager.play_sfx("click")
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if intro_time > 0.0:
		return
	if event.keycode == KEY_ESCAPE:
		if paused:
			paused = false
			AudioManager.play_sfx("click")
		elif game_over:
			return
		else:
			paused = true
			pause_selection = 0
			AudioManager.play_sfx("click")
		get_viewport().set_input_as_handled()
		queue_redraw()
		return
	if not paused:
		return
	if event.keycode in [KEY_UP, KEY_DOWN]:
		pause_selection = posmod(pause_selection + (1 if event.keycode == KEY_DOWN else -1), 3)
		AudioManager.play_sfx("select")
		get_viewport().set_input_as_handled()
		queue_redraw()
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		AudioManager.play_sfx("click")
		get_viewport().set_input_as_handled()
		match pause_selection:
			0:
				paused = false
			1:
				_close_peer()
				retry_requested.emit("online" if network_mode else "offline", network_role, room_code)
			2:
				_close_peer()
				home_requested.emit()
		queue_redraw()


func _center_text(text: String, y: float, font_size: int, color: Color) -> void:
	var font := get_theme_default_font()
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _room_copy_rect() -> Rect2:
	return Rect2(size.x * 0.69, size.y * 0.525, size.x * 0.19, size.y * 0.07)


func _draw_buff_icon(center: Vector2, kind: String) -> void:
	if kind == "fan":
		var pivot := center + Vector2(0.0, 4.0)
		for angle in [-0.72, -0.36, 0.0, 0.36, 0.72]:
			draw_line(pivot, pivot + Vector2(sin(float(angle)), -cos(float(angle))) * 8.0, Color("ffd34d"), 2.0)
		draw_arc(pivot, 8.0, -2.35, -0.79, 12, Color("ffd34d"), 1.5)
	elif kind == "shield":
		var points := PackedVector2Array([center + Vector2(0, -9), center + Vector2(8, -6), center + Vector2(6, 4), center + Vector2(0, 9), center + Vector2(-6, 4), center + Vector2(-8, -6)])
		draw_colored_polygon(points, Color(0.27, 0.61, 1.0, 0.5))
		draw_polyline(points, Color("9bceff"), 1.5, true)
	else:
		var shoe := PackedVector2Array([center + Vector2(-5, -8), center + Vector2(1, -8), center + Vector2(3, -2), center + Vector2(8, 2), center + Vector2(8, 6), center + Vector2(-7, 6), center + Vector2(-7, 3), center + Vector2(-4, 1)])
		draw_colored_polygon(shoe, Color("ffd34d"))
		draw_polyline(shoe, Color("fff1a6"), 1.3, true)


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
	draw_circle(center, 26.0, Color(color.r, color.g, color.b, 0.12))
	var ship := PackedVector2Array([center + Vector2(0, -26), center + Vector2(-10, -8), center + Vector2(-26, 12), center + Vector2(-20, 21), center + Vector2(-5, 14), center + Vector2(0, 20), center + Vector2(5, 14), center + Vector2(20, 21), center + Vector2(26, 12), center + Vector2(10, -8)])
	draw_colored_polygon(ship, color)
	var ship_outline := ship.duplicate()
	ship_outline.append(ship[0])
	draw_polyline(ship_outline, Color("f1d29c"), 1.2, true)
	draw_colored_polygon(PackedVector2Array([center + Vector2(0, -15), center + Vector2(-6, 4), center + Vector2(6, 4)]), Color("fff0da"))
	draw_colored_polygon(PackedVector2Array([center + Vector2(-21, 16), center + Vector2(-9, 17), center + Vector2(-5, 23), center + Vector2(-17, 22)]), Color("d95b72"))
	draw_colored_polygon(PackedVector2Array([center + Vector2(21, 16), center + Vector2(9, 17), center + Vector2(5, 23), center + Vector2(17, 22)]), Color("d95b72"))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("100d22"))
	var backdrops := [Color("17102f"), Color("1b1537"), Color("11182f"), Color("0b1428")]
	for band in range(backdrops.size()):
		var band_height := size.y / float(backdrops.size())
		draw_rect(Rect2(0.0, float(band) * band_height, size.x, band_height + 1.0), backdrops[band])
	draw_circle(Vector2(size.x * 0.86, size.y * 0.40), 58.0, Color(0.91, 0.72, 0.67, 0.09))
	for i in range(70):
		var x := fmod(float(i * 67 + 29), size.x)
		var speed := 35.0 + float(i % 6) * 13.0 + elapsed * 0.06
		var y := fmod(float(i * 131 + 23) + star_time * speed, size.y)
		var color := Color("f0c36d") if i % 15 == 0 else Color("8997cd")
		draw_line(Vector2(x, y - 5.0), Vector2(x, y), Color(color.r, color.g, color.b, 0.7), 1.2)
	for i in range(17):
		var petal_pos := Vector2(fmod(float(i * 89 + 43), size.x), fmod(float(i * 151 + 71) + star_time * 11.0, size.y))
		draw_colored_polygon(PackedVector2Array([petal_pos + Vector2(0, -3), petal_pos + Vector2(3, 0), petal_pos + Vector2(0, 3), petal_pos + Vector2(-3, 0)]), Color(0.95, 0.46, 0.63, 0.65))
	var split_x := size.x * 0.5
	draw_rect(Rect2(Vector2.ZERO, Vector2(split_x, size.y)), Color(0.24, 0.12, 0.29, 0.16))
	draw_rect(Rect2(Vector2(split_x, 0.0), Vector2(split_x, size.y)), Color(0.29, 0.18, 0.10, 0.12))
	draw_line(Vector2(split_x, 118.0), Vector2(split_x, size.y - 12.0), Color("d8a85e"), 2.0)
	draw_rect(Rect2(12.0, 12.0, size.x - 24.0, 91.0), Color("1a142f"))
	draw_rect(Rect2(12.0, 12.0, size.x - 24.0, 91.0), Color("9b786c"), false, 1.0)
	var font := get_theme_default_font()
	if font != null:
		var p1: Dictionary = players[0]
		var p2: Dictionary = players[1]
		draw_string(font, Vector2(25, 40), "玩家 1　分數 %05d" % int(p1["score"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("c9e3ff"))
		var p1_status := "命 %d　B %d/3 +%d" % [int(p1["lives"]), int(p1["b_value"]), int(p1["b_charges"])]
		if float(p1["speed_time"]) > 0.0:
			p1_status += "　移速 ×%.1f" % (1.5 if int(p1["speed_level"]) == 1 else 2.0)
		draw_string(font, Vector2(25, 68), p1_status, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.42, 10, Color("83b8f2"))
		draw_string(font, Vector2(split_x + 13.0, 40), "玩家 2　分數 %05d" % int(p2["score"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ffe494"))
		var p2_status := "命 %d　B %d/3 +%d" % [int(p2["lives"]), int(p2["b_value"]), int(p2["b_charges"])]
		if float(p2["speed_time"]) > 0.0:
			p2_status += "　移速 ×%.1f" % (1.5 if int(p2["speed_level"]) == 1 else 2.0)
		draw_string(font, Vector2(split_x + 13.0, 68), p2_status, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.42, 10, Color("e8c865"))
		var remain := maxi(0, int(ROUND_SECONDS - elapsed))
		_center_text("%02d:%02d" % [remain / 60, remain % 60], 94.0, 12, Color("e8f2ff"))
		var left_controls := "P1 WASD移動　Space射擊　B值爆發"
		var right_controls := "P2 方向鍵移動　2射擊　5爆發"
		if network_mode:
			left_controls = "P1 WASD／Space／B" if network_role == "host" else "對手：WASD／Space／B"
			right_controls = "對手：方向鍵／2／5" if network_role == "host" else "你：方向鍵／2／5"
		draw_string(font, Vector2(18.0, 120.0), left_controls, HORIZONTAL_ALIGNMENT_LEFT, split_x - 28.0, 9, Color("83b8f2"))
		draw_string(font, Vector2(split_x + 13.0, 120.0), right_controls, HORIZONTAL_ALIGNMENT_LEFT, split_x - 24.0, 9, Color("ffe494"))
		_center_text("90 秒生存對戰　・　擦撞敵彈與 BUG 會失去生命　・　Esc 暫停", size.y - 15.0, 11, Color("9bb4d0"))
	if network_mode and not network_connected:
		draw_rect(Rect2(size.x * 0.12, size.y * 0.36, size.x * 0.76, size.y * 0.27), Color("0b1d39"))
		draw_rect(Rect2(size.x * 0.12, size.y * 0.36, size.x * 0.76, size.y * 0.27), Color("ffd34d"), false, 2.0)
		_center_text("網路雙人連線", size.y * 0.43, 22, Color("e8fbff"))
		_center_text(network_status, size.y * 0.49, 13, Color("ffd34d"))
		if network_role == "host":
			if font != null:
				draw_string(font, Vector2(size.x * 0.28, size.y * 0.55), "房間號　%s" % room_code, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("fff0b3"))
			var copy_rect := _room_copy_rect()
			draw_rect(copy_rect, Color("2878e6"))
			draw_rect(copy_rect, Color("ffd34d"), false, 1.5)
			var copy_label := "已複製！" if copied_notice_time > 0.0 else "複製房號"
			var copy_width := font.get_string_size(copy_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x if font != null else 0.0
			if font != null:
				draw_string(font, Vector2(copy_rect.position.x + (copy_rect.size.x - copy_width) * 0.5, copy_rect.position.y + 23.0), copy_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("fff0da"))
		_center_text("Esc 返回房間選單", size.y * 0.60, 11, Color("9bb4d0"))
		if copied_notice_time > 0.0:
			_center_text("房間號已複製到剪貼簿", size.y * 0.635, 12, Color("ffd34d"))
		return

	for index in range(2):
		var player: Dictionary = players[index]
		if float(player["b_time"]) > 0.0:
			var lane_width := size.x * 0.5
			var width := lane_width / 3.0
			var lane_left := 0.0 if index == 0 else lane_width
			var center_x := clampf(float(player["x"]), lane_left + width * 0.5, lane_left + lane_width - width * 0.5)
			var beam := Rect2(center_x - width * 0.5, 132.0, width, size.y - 240.0)
			draw_rect(beam, Color(0.2, 0.45, 1.0, 0.13))
			for j in range(5):
				var beam_x := beam.position.x + width * float(j) / 4.0
				draw_line(Vector2(beam_x, beam.position.y), Vector2(beam_x, beam.end.y), Color(1.0, 0.82, 0.3, 0.42), 2.0)
			_center_text("B 值爆發 %.1f 秒" % float(player["b_time"]), size.y * 0.18 + index * 24.0, 12, Color("ffd34d"))

	for shot in player_shots:
		var color := Color("ffd34d") if bool(shot.get("special", false)) or bool(shot.get("fan", false)) else (Color("86c3ff") if int(shot["owner"]) == 0 else Color("ffe17a"))
		var shot_size := 18.0 if bool(shot.get("special", false)) else 8.0
		draw_line(Vector2(float(shot["x"]), float(shot["y"]) - shot_size), Vector2(float(shot["x"]), float(shot["y"]) + shot_size), color, 5.0 if bool(shot.get("special", false)) else 3.0)
	for shot in enemy_shots:
		draw_circle(Vector2(float(shot["x"]), float(shot["y"])), 4.5, Color("ff7189"))
	for enemy in enemies:
		var center := Vector2(float(enemy["x"]), float(enemy["y"]))
		var radius := 23.0 if bool(enemy["elite"]) else 17.0
		var color := Color("f0c36d") if bool(enemy["elite"]) else Color("c27ad9")
		var shard := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)])
		draw_colored_polygon(shard, Color("25182f"))
		draw_polyline(PackedVector2Array([shard[0], shard[1], shard[2], shard[3], shard[0]]), color, 2.0, true)
		draw_circle(center + Vector2(-6.0, 2.0), 2.5, Color("ffe6c2"))
		draw_circle(center + Vector2(6.0, 2.0), 2.5, Color("ffe6c2"))
		if bool(enemy["elite"]) or int(enemy["hp"]) < int(enemy["max_hp"]):
			var bar := Rect2(center.x - radius, center.y - radius - 8.0, radius * 2.0, 3.0)
			draw_rect(bar, Color("422d41"))
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(enemy["hp"]) / float(enemy["max_hp"]), bar.size.y)), color)
	for item in powerups:
		var center := Vector2(float(item["x"]), float(item["y"]))
		var kind := str(item["type"])
		var color := Color("ffd34d") if kind in ["fan", "speed"] else Color("72afff")
		draw_circle(center, 12.0, Color("10294a"))
		draw_circle(center, 12.0, color, false, 2.0)
		_draw_buff_icon(center, kind)
	for i in range(2):
		_draw_player(i, players[i])
	for effect in effects:
		if font != null:
			var alpha := clampf(float(effect["time"]) / 0.8, 0.0, 1.0)
			var color := Color("86c3ff") if int(effect["lane"]) == 0 else Color("ffe494")
			draw_string(font, Vector2(float(effect["x"]), float(effect["y"])), str(effect["label"]), HORIZONTAL_ALIGNMENT_CENTER, 100.0, 13, Color(color.r, color.g, color.b, alpha))
	if paused:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.75))
		var panel := Rect2(size.x * 0.18, size.y * 0.25, size.x * 0.64, size.y * 0.5)
		draw_rect(panel, Color("10264a"))
		draw_rect(panel, Color("ffd34d"), false, 2.0)
		_center_text("暫停", panel.position.y + 38.0, 24, Color("ffd34d"))
		var labels := ["繼續遊玩", "重新開始", "回到首頁"]
		for i in range(labels.size()):
			var option := Rect2(size.x * 0.24, size.y * 0.39 + float(i) * 62.0, size.x * 0.52, 48.0)
			draw_rect(option, Color("2878e6") if i == pause_selection else Color("18273d"))
			draw_rect(option, Color("ffd34d") if i == pause_selection else Color("47627a"), false, 2.0 if i == pause_selection else 1.0)
			_center_text(labels[i], option.position.y + 31.0, 17, Color("fff6dc"))
		_center_text("↑／↓ 選擇　Enter 確認　Esc 繼續", panel.end.y - 14.0, 11, Color("a8bfd7"))
	if intro_time > 0.0 and network_connected or (intro_time > 0.0 and not network_mode):
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.04, 0.08, 0.78))
		var panel := Rect2(size.x * 0.13, size.y * 0.31, size.x * 0.74, size.y * 0.38)
		draw_rect(panel, Color("10264a"))
		draw_rect(panel, Color("ffd34d"), false, 2.0)
		_center_text("操作說明", panel.position.y + 40.0, 23, Color("ffd34d"))
		_center_text("P1 WASD 移動・Space 射擊・B 爆發", panel.position.y + 82.0, 15, Color("e5fbff"))
		_center_text("P2 方向鍵移動・2 射擊・5 爆發", panel.position.y + 109.0, 15, Color("e5fbff"))
		_center_text("存活並拿下高分！", panel.position.y + 140.0, 14, Color("b9cbd8"))
		_center_text("%.1f 秒後開始　・　按 Enter 立即開始" % intro_time, panel.end.y - 17.0, 13, Color("ffd34d"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and players.size() == 2:
		players[0]["x"] = clampf(float(players[0]["x"]), 36.0, size.x * 0.5 - 24.0)
		players[1]["x"] = clampf(float(players[1]["x"]), size.x * 0.5 + 24.0, size.x - 36.0)
		queue_redraw()
