extends Control

const HOME_SCENE: PackedScene = preload("res://scenes/home.tscn")
const GAME_SCENE: PackedScene = preload("res://scenes/gameplay.tscn")
const VERSUS_SCENE: PackedScene = preload("res://scenes/versus.tscn")
const VERSUS_MENU_SCENE: PackedScene = preload("res://scenes/versus_menu.tscn")
const RESULT_SCENE: PackedScene = preload("res://scenes/result.tscn")

var current_screen: Control


func _ready() -> void:
	_show_home()


func _mount(screen: Control) -> void:
	if is_instance_valid(current_screen):
		remove_child(current_screen)
		current_screen.queue_free()
	current_screen = screen
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)


func _show_home() -> void:
	AudioManager.play_bgm("menu")
	var screen := HOME_SCENE.instantiate() as Control
	screen.start_requested.connect(_defer_start_game)
	_mount(screen)


func _defer_start_game(mode: String, difficulty: String = "easy") -> void:
	call_deferred("_start_game", mode, difficulty)


func _defer_show_home() -> void:
	call_deferred("_show_home")


func _defer_show_versus_menu() -> void:
	call_deferred("_show_versus_menu")


func _defer_start_versus_offline() -> void:
	call_deferred("_start_versus_offline")


func _defer_start_versus_host(room_code: String) -> void:
	call_deferred("_start_versus_host", room_code)


func _defer_start_versus_join(room_code: String) -> void:
	call_deferred("_start_versus_join", room_code)


func _defer_start_versus(network_mode: String, role: String, room_code: String) -> void:
	call_deferred("_start_versus", network_mode, role, room_code)


func _defer_show_result(data: Dictionary) -> void:
	call_deferred("_show_result", data)


func _start_game(mode: String, difficulty: String = "easy") -> void:
	if mode in ["versus", "versus_online"]:
		_show_versus_menu()
		return
	AudioManager.play_bgm("battle")
	var screen: Control
	screen = GAME_SCENE.instantiate() as Control
	screen.configure(mode, difficulty)
	screen.finished.connect(_defer_show_result)
	screen.replay_requested.connect(_defer_start_game)
	screen.home_requested.connect(_defer_show_home)
	_mount(screen)


func _show_versus_menu() -> void:
	AudioManager.play_bgm("menu")
	var screen := VERSUS_MENU_SCENE.instantiate() as Control
	screen.offline_requested.connect(_defer_start_versus_offline)
	screen.host_requested.connect(_defer_start_versus_host)
	screen.join_requested.connect(_defer_start_versus_join)
	screen.back_requested.connect(_defer_show_home)
	_mount(screen)


func _start_versus_offline() -> void:
	_start_versus("offline", "", "")


func _start_versus_host(room_code: String) -> void:
	_start_versus("online", "host", room_code)


func _start_versus_join(room_code: String) -> void:
	_start_versus("online", "guest", room_code)


func _start_versus(network_mode: String, role: String, room_code: String) -> void:
	AudioManager.play_bgm("battle")
	var screen := VERSUS_SCENE.instantiate() as Control
	screen.configure(network_mode, role, room_code)
	screen.finished.connect(_defer_show_result)
	screen.back_to_lobby.connect(_defer_show_versus_menu)
	screen.retry_requested.connect(_defer_start_versus)
	screen.home_requested.connect(_defer_show_home)
	_mount(screen)


func _show_result(data: Dictionary) -> void:
	AudioManager.play_bgm("menu")
	var screen := RESULT_SCENE.instantiate() as Control
	screen.configure(data)
	screen.replay_requested.connect(_start_game)
	screen.home_requested.connect(_show_home)
	_mount(screen)
