extends Node
## Manages background music and pooled SFX playback with web audio unlock.

const BGM_PATH := "res://assets/audio/bazaar_bgm.ogg"

const SFX_PATHS := {
	"tap": "res://assets/audio/sfx_tap.wav",
	"kettle_brew": "res://assets/audio/sfx_kettle_brew.wav",
	"perfect_pour": "res://assets/audio/sfx_perfect_pour.wav",
	"sizzle": "res://assets/audio/sfx_sizzle.wav",
	"samosa_plate": "res://assets/audio/sfx_samosa_plate.wav",
	"pani_stuff": "res://assets/audio/sfx_pani_stuff.wav",
	"pani_serve": "res://assets/audio/sfx_pani_serve.wav",
	"serve_coin": "res://assets/audio/sfx_serve_coin.wav",
	"combo": "res://assets/audio/sfx_combo.wav",
	"fever": "res://assets/audio/sfx_fever.wav",
	"burn": "res://assets/audio/sfx_burn.wav",
	"angry": "res://assets/audio/sfx_angry.wav",
	"upgrade": "res://assets/audio/sfx_upgrade.wav",
	"event_monsoon": "res://assets/audio/sfx_event_monsoon.wav",
	"event_festival": "res://assets/audio/sfx_event_festival.wav",
	"mission_done": "res://assets/audio/sfx_mission_done.wav",
}

var _sfx_streams: Dictionary = {}

var _bgm_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _fever_active: bool = false
var _music_started: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for key in SFX_PATHS.keys():
		_sfx_streams[key] = load(SFX_PATHS[key])

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.stream = load(BGM_PATH)
	_bgm_player.volume_db = -8.0
	_bgm_player.autoplay = false
	add_child(_bgm_player)
	_bgm_player.finished.connect(_on_bgm_finished)

	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPlayer_%d" % i
		p.volume_db = -3.0
		add_child(p)
		_sfx_pool.append(p)

	GameState.stats_changed.connect(_apply_mute_state)
	_apply_mute_state()
	call_deferred("_deferred_start_bgm")


func _deferred_start_bgm() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	if not GameState.muted and not _bgm_player.playing:
		_bgm_player.play()
		_music_started = true


func _input(event: InputEvent) -> void:
	# Unlock WebAudio on first user gesture
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		if event.is_pressed() and not GameState.muted:
			if not _bgm_player.playing:
				_bgm_player.play()
				_music_started = true


func _on_bgm_finished() -> void:
	if not GameState.muted and is_inside_tree():
		_bgm_player.play()


func _apply_mute_state() -> void:
	if GameState.muted:
		_bgm_player.volume_db = -80.0
	else:
		_bgm_player.volume_db = -6.5 if _fever_active else -8.5
		if _music_started and not _bgm_player.playing:
			_bgm_player.play()


func set_fever_music(active: bool) -> void:
	_fever_active = active
	_bgm_player.pitch_scale = 1.07 if active else 1.0
	_apply_mute_state()


func play_sfx(sfx_name: String, pitch_jitter: float = 0.04, volume_offset_db: float = 0.0) -> void:
	if GameState.muted:
		return
	if not _sfx_streams.has(sfx_name):
		return
	var p: AudioStreamPlayer = _sfx_pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _sfx_pool.size()
	p.stream = _sfx_streams[sfx_name]
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.volume_db = -2.5 + volume_offset_db
	p.play()
