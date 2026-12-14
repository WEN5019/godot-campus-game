extends Node

const CONFIG_PATH := "user://game_settings.cfg"
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1600, 1200), Vector2i(1440, 1080), Vector2i(1920, 1440)]
const DEFAULT_BINDINGS := {
	"move_up": KEY_W,
	"move_left": KEY_A,
	"move_down": KEY_S,
	"move_right": KEY_D,
	"fire": KEY_SPACE,
	"burst": KEY_B
}

var key_bindings: Dictionary = DEFAULT_BINDINGS.duplicate()
var resolution_index := 0
var target_fps := 60
var music_volume := 100
var sfx_volume := 100
var fullscreen := false


func _ready() -> void:
	_load_settings()
	Engine.max_fps = target_fps
	_apply_resolution()
	_apply_fullscreen(false)


func get_key(action: String) -> int:
	return int(key_bindings.get(action, DEFAULT_BINDINGS.get(action, KEY_NONE)))


func get_key_name(action: String) -> String:
	return OS.get_keycode_string(get_key(action))


func rebind(action: String, keycode: int) -> bool:
	if not DEFAULT_BINDINGS.has(action) or keycode <= KEY_NONE or keycode == KEY_ESCAPE:
		return false
	for other_action in key_bindings:
		if other_action != action and int(key_bindings[other_action]) == keycode:
			return false
	key_bindings[action] = keycode
	_save_settings()
	return true


func set_resolution(index: int) -> void:
	resolution_index = posmod(index, RESOLUTIONS.size())
	_apply_resolution()
	_save_settings()


func set_fps(value: int) -> void:
	target_fps = clampi(value, 1, 120)
	Engine.max_fps = target_fps
	_save_settings()


func set_music_volume(value: int) -> void:
	music_volume = clampi(value, 0, 100)
	if is_instance_valid(AudioManager):
		AudioManager.set_music_volume(music_volume / 100.0)
	_save_settings()


func set_sfx_volume(value: int) -> void:
	sfx_volume = clampi(value, 0, 100)
	if is_instance_valid(AudioManager):
		AudioManager.set_sfx_volume(sfx_volume / 100.0)
	_save_settings()


func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	_apply_fullscreen(true)
	_save_settings()


func resolution_label() -> String:
	var resolution := RESOLUTIONS[resolution_index]
	return "%d × %d" % [resolution.x, resolution.y]


func _apply_resolution() -> void:
	if not fullscreen and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_size(RESOLUTIONS[resolution_index])


func _apply_fullscreen(user_initiated: bool) -> void:
	# Browsers only allow entering fullscreen in response to a user gesture.
	if OS.has_feature("web") and fullscreen and not user_initiated:
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)
	if not fullscreen:
		_apply_resolution()


func _load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return
	resolution_index = clampi(int(config.get_value("display", "resolution", resolution_index)), 0, RESOLUTIONS.size() - 1)
	target_fps = clampi(int(config.get_value("display", "fps", target_fps)), 1, 120)
	music_volume = clampi(int(config.get_value("audio", "music", music_volume)), 0, 100)
	sfx_volume = clampi(int(config.get_value("audio", "sfx", sfx_volume)), 0, 100)
	fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
	for action in DEFAULT_BINDINGS:
		key_bindings[action] = int(config.get_value("bindings", action, DEFAULT_BINDINGS[action]))
	# Recover from an old or manually edited config that assigned duplicate keys.
	var seen: Dictionary = {}
	for action in DEFAULT_BINDINGS:
		var keycode := int(key_bindings[action])
		if keycode <= KEY_NONE or seen.has(keycode):
			key_bindings[action] = DEFAULT_BINDINGS[action]
		seen[key_bindings[action]] = true


func _save_settings() -> void:
	var config := ConfigFile.new()
	for action in key_bindings:
		config.set_value("bindings", action, key_bindings[action])
	config.set_value("display", "resolution", resolution_index)
	config.set_value("display", "fps", target_fps)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sfx", sfx_volume)
	config.save(CONFIG_PATH)
