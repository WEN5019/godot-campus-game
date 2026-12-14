extends Node

const SAMPLE_RATE := 22050

var players: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var music_player: AudioStreamPlayer
var music_streams: Dictionary = {}
var current_music := ""
var sound_levels := {
	"shoot": -19.0,
	"hit": -11.0,
	"destroy": -9.0,
	"hurt": -7.0,
	"boss_clear": -5.0,
	"burst": -6.0,
	"b_denied": -8.0,
	"powerup": -8.0,
	"heal": -6.0,
	"click": -11.0,
	"select": -13.0
}
var music_gain := 1.0
var sfx_gain := 1.0


func _ready() -> void:
	for i in range(6):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		players.append(player)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Master"
	music_player.volume_db = -19.0
	add_child(music_player)
	music_gain = float(GameSettings.music_volume) / 100.0
	sfx_gain = float(GameSettings.sfx_volume) / 100.0
	for kind in ["shoot", "hit", "destroy", "hurt", "boss_clear", "burst", "b_denied", "powerup", "heal", "click", "select"]:
		sounds[kind] = _make_tone(kind)


func play_bgm(track: String) -> void:
	if track not in ["menu", "battle"] or music_player == null:
		return
	if current_music == track and music_player.playing:
		return
	if not music_streams.has(track):
		music_streams[track] = _make_bgm(track)
	current_music = track
	music_player.stop()
	music_player.stream = music_streams[track]
	music_player.volume_db = _music_base_db(track) + _gain_db(music_gain)
	music_player.play()


func set_music_volume(gain: float) -> void:
	music_gain = clampf(gain, 0.0, 1.0)
	if music_player != null and not current_music.is_empty():
		music_player.volume_db = _music_base_db(current_music) + _gain_db(music_gain)


func set_sfx_volume(gain: float) -> void:
	sfx_gain = clampf(gain, 0.0, 1.0)


func play_sfx(kind: String) -> void:
	if not sounds.has(kind) or players.is_empty():
		return
	var player: AudioStreamPlayer
	for candidate in players:
		if not candidate.playing:
			player = candidate
			break
	if player == null:
		player = players[0]
		player.stop()
	player.stream = sounds[kind]
	player.volume_db = float(sound_levels.get(kind, -10.0)) + _gain_db(sfx_gain)
	player.play()


func _music_base_db(track: String) -> float:
	return -21.0 if track == "menu" else -19.0


func _gain_db(gain: float) -> float:
	return -80.0 if gain <= 0.0001 else linear_to_db(gain)


func _make_tone(kind: String) -> AudioStreamWAV:
	var duration := 0.065
	var start_frequency := 960.0
	var end_frequency := 460.0
	match kind:
		"hit":
			duration = 0.11
			start_frequency = 560.0
			end_frequency = 300.0
		"destroy":
			duration = 0.19
			start_frequency = 500.0
			end_frequency = 980.0
		"hurt":
			duration = 0.24
			start_frequency = 260.0
			end_frequency = 100.0
		"boss_clear":
			duration = 0.72
			start_frequency = 500.0
			end_frequency = 1040.0
		"burst":
			duration = 0.48
			start_frequency = 980.0
			end_frequency = 190.0
		"b_denied":
			duration = 0.20
			start_frequency = 820.0
			end_frequency = 610.0
		"powerup":
			duration = 0.32
			start_frequency = 620.0
			end_frequency = 1500.0
		"heal":
			duration = 0.38
			start_frequency = 660.0
			end_frequency = 1320.0
		"click":
			duration = 0.075
			start_frequency = 440.0
			end_frequency = 620.0
		"select":
			duration = 0.095
			start_frequency = 520.0
			end_frequency = 790.0

	var frame_count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(frame_count * 2)
	var melody := [523.25, 659.25, 783.99, 1046.5]
	for i in range(frame_count):
		var time := float(i) / float(SAMPLE_RATE)
		var progress := time / duration
		var frequency := lerpf(start_frequency, end_frequency, progress)
		if kind == "boss_clear":
			var note_index := mini(3, int(progress * 4.0))
			frequency = float(melody[note_index])
		elif kind == "burst":
			frequency = lerpf(start_frequency, end_frequency, progress * progress)
		elif kind in ["powerup", "heal"]:
			frequency = lerpf(start_frequency, end_frequency, progress * progress)
		var envelope := pow(1.0 - progress, 1.7)
		var wave := sin(TAU * frequency * time)
		if kind == "burst":
			var sweep := sin(PI * progress)
			var noise := randf_range(-1.0, 1.0)
			wave = (noise * 0.62 + sin(TAU * frequency * time) * 0.34) * (0.25 + sweep)
			envelope = pow(1.0 - progress, 0.72)
		elif kind == "b_denied":
			wave = (wave + sin(TAU * frequency * 2.02 * time) * 0.24) * 0.8
		if kind == "hurt":
			wave = (wave + sin(TAU * frequency * 1.48 * time) * 0.28) * 0.72
		elif kind == "destroy":
			wave = (wave + sin(TAU * frequency * 2.0 * time) * 0.2) * 0.78
		var sample := int(clampf(wave * envelope * 0.7, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, sample)

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	return stream


func _make_bgm(track: String) -> AudioStreamWAV:
	# Four original synthesized measures; the loop has no third-party samples.
	var menu_chords := [
		[261.63, 329.63, 392.00, 493.88],
		[220.00, 261.63, 329.63, 392.00],
		[174.61, 220.00, 261.63, 329.63],
		[196.00, 246.94, 293.66, 392.00]
	]
	var battle_chords := [
		[220.00, 261.63, 329.63, 440.00],
		[174.61, 220.00, 261.63, 349.23],
		[130.81, 164.81, 196.00, 261.63],
		[196.00, 246.94, 293.66, 392.00]
	]
	var chords := battle_chords if track == "battle" else menu_chords
	var duration := 8.0
	var frame_count := int(SAMPLE_RATE * duration)
	var bytes := PackedByteArray()
	bytes.resize(frame_count * 2)
	for i in range(frame_count):
		var time := float(i) / float(SAMPLE_RATE)
		var measure := mini(3, int(time / 2.0))
		var local_time := fmod(time, 2.0)
		var chord: Array = chords[measure]
		var tone := 0.0
		for note in chord:
			tone += sin(TAU * float(note) * time) * 0.115
		var beat_length := 0.5 if track == "battle" else 1.0
		var beat_index := int(local_time / beat_length) % chord.size()
		var beat_time := fmod(local_time, beat_length)
		var pluck := sin(TAU * float(chord[beat_index]) * time) * exp(-beat_time * (7.0 if track == "battle" else 4.0))
		var bass := sin(TAU * float(chord[0]) * 0.5 * time) * 0.22
		var pulse := 0.24 if track == "battle" else 0.12
		tone += pluck * pulse + bass
		var edge_fade := minf(1.0, minf(time / 0.08, (duration - time) / 0.08))
		var sample := int(clampf(tone * edge_fade * 0.58, -1.0, 1.0) * 32767.0)
		bytes.encode_s16(i * 2, sample)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = frame_count
	return stream
