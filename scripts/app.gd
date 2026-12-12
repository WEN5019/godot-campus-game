extends Control

const HOME_SCENE: PackedScene = preload("res://scenes/home.tscn")
const CONTROLS_SCENE: PackedScene = preload("res://scenes/controls.tscn")
const GAME_SCENE: PackedScene = preload("res://scenes/gameplay.tscn")
const VERSUS_SCENE: PackedScene = preload("res://scenes/versus.tscn")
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
	screen.start_requested.connect(_start_game)
	screen.controls_requested.connect(_show_controls)
	_mount(screen)


func _show_controls() -> void:
	AudioManager.play_bgm("menu")
	var screen := CONTROLS_SCENE.instantiate() as Control
	screen.back_requested.connect(_show_home)
	_mount(screen)


func _start_game(mode: String) -> void:
	AudioManager.play_bgm("battle")
	var screen: Control
	if mode == "versus":
		screen = VERSUS_SCENE.instantiate() as Control
	else:
		screen = GAME_SCENE.instantiate() as Control
		screen.configure(mode)
	screen.finished.connect(_show_result)
	_mount(screen)


func _show_result(data: Dictionary) -> void:
	AudioManager.play_bgm("menu")
	var screen := RESULT_SCENE.instantiate() as Control
	screen.configure(data)
	screen.replay_requested.connect(_start_game)
	screen.home_requested.connect(_show_home)
	_mount(screen)
