extends Node
# Synthesizes simple SFX on the fly so no audio assets are needed.

var _players: Array[AudioStreamPlayer] = []
const POOL_SIZE := 6
const SAMPLE_RATE := 22050.0

func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)

func _get_free_player() -> AudioStreamPlayer:
	for p in _players:
		if not p.playing:
			return p
	return _players[0]

func play_tone(freq_start: float, freq_end: float, duration: float, volume_db: float = -12.0, wave_type: String = "sine") -> void:
	var master_vol: float = SaveManager.settings.get("master_volume", 0.75)
	if master_vol <= 0.01:
		return
	var player := _get_free_player()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = SAMPLE_RATE
	gen.buffer_length = maxf(duration + 0.05, 0.1)
	player.stream = gen
	player.volume_db = volume_db + linear_to_db(master_vol)
	player.play()
	var playback := player.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var total_frames := int(SAMPLE_RATE * duration)
	var phase := 0.0
	for i in range(total_frames):
		var t := float(i) / float(total_frames)
		var freq := lerpf(freq_start, freq_end, t)
		var env := (1.0 - t) * (1.0 - t)
		phase += freq / SAMPLE_RATE
		var sample := 0.0
		if wave_type == "square":
			sample = (1.0 if fmod(phase, 1.0) < 0.5 else -1.0) * 0.45
		elif wave_type == "noise":
			sample = randf_range(-0.5, 0.5)
		else:
			sample = sin(phase * TAU)
		playback.push_frame(Vector2.ONE * sample * env * 0.45)

func play_click() -> void:
	play_tone(640.0, 820.0, 0.05, -14.0)

func play_build() -> void:
	play_tone(260.0, 520.0, 0.12, -10.0)

func play_upgrade() -> void:
	play_tone(420.0, 880.0, 0.18, -10.0)

func play_shoot(tower_id: String) -> void:
	match tower_id:
		"arrow":
			play_tone(780.0, 320.0, 0.05, -18.0)
		"cannon":
			play_tone(140.0, 45.0, 0.14, -12.0, "noise")
		"frost":
			play_tone(920.0, 1200.0, 0.10, -17.0)
		"tesla":
			play_tone(520.0, 190.0, 0.09, -15.0, "square")
		"sniper":
			play_tone(1100.0, 220.0, 0.11, -13.0, "square")
		"alchemist":
			play_tone(320.0, 480.0, 0.09, -16.0)

func play_wave_start() -> void:
	play_tone(330.0, 495.0, 0.20, -10.0)

func play_boss_warning() -> void:
	play_tone(180.0, 95.0, 0.35, -8.0, "square")
