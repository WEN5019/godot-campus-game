extends Node

const SAMPLE_RATE := 22050

var players: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}
var sound_levels := {
	"shoot": -19.0,
	"hit": -11.0,
	"destroy": -9.0,
	"hurt": -7.0,
	"boss_clear": -5.0,
	"burst": -6.0,
	"powerup": -8.0
}


func _ready() -> void:
	for i in range(6):
		var player := AudioStreamPlayer.new()
		player.bus = "Master"
		add_child(player)
		players.append(player)
	for kind in ["shoot", "hit", "destroy", "hurt", "boss_clear", "burst", "powerup"]:
		sounds[kind] = _make_tone(kind)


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
	player.volume_db = float(sound_levels.get(kind, -10.0))
	player.play()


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
			duration = 0.28
			start_frequency = 240.0
			end_frequency = 1380.0
		"powerup":
			duration = 0.32
			start_frequency = 620.0
			end_frequency = 1500.0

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
		elif kind == "powerup":
			frequency = lerpf(start_frequency, end_frequency, progress * progress)
		var envelope := pow(1.0 - progress, 1.7)
		var wave := sin(TAU * frequency * time)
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
