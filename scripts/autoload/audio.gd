extends Node
const SFX_POOL_SIZE: int = 8
const UI_POOL_SIZE: int = 4
const SFX_PATH: String = "res://assets/audio/sfx_%s.ogg"
const MUSIC_PATH: String = "res://assets/audio/music_%s.ogg"
const SFX_CUES: Array[StringName] = [
	&"token_place",
	&"explosion",
	&"crate_break",
	&"pickup",
	&"hurt",
	&"eliminate",
	&"push",
	&"portal",
	&"gate_warning",
	&"conveyor",
	&"boost",
	&"ui_hover",
	&"ui_confirm",
	&"round_start",
	&"last_30_warning",
	&"laser",
	&"shield_block",
	&"stone_drop",
	&"fuse_merge",
	&"ghost_revive",
	&"freeze",
	&"fireball",
]
const UI_CUES: Array[StringName] = [&"ui_hover", &"ui_confirm"]
const JITTER_CUES: Array[StringName] = [
	&"token_place",
	&"push",
	&"fireball",
	&"laser",
	&"freeze",
	&"stone_drop",
	&"boost",
]
const COMBO_CUES: Array[StringName] = [&"pickup", &"explosion", &"crate_break"]
# 大调音阶 Do-Re-Mi-Fa-Sol-La-Ti-Do，吃连串金币/礼盒与连爆时音高逐级上扬！
const COMBO_SCALE_RATIOS: Array[float] = [1.0, 1.1225, 1.2599, 1.3348, 1.4983, 1.6818, 1.8877, 2.0]
const COMBO_WINDOW_MSEC: int = 1400
const MUSIC_CUES: Array[StringName] = [
	&"menu",
	&"match",
	&"newyear",
	&"christmas",
	&"sky_drop",
	&"boss",
	&"final_30",
	&"victory",
	&"draw",
]
const LOOPING_MUSIC: Array[StringName] = [&"menu", &"match", &"newyear", &"christmas", &"sky_drop", &"boss", &"final_30"]

var _sfx_players: Array[AudioStreamPlayer] = []
var _ui_players: Array[AudioStreamPlayer] = []
var _sfx_usage: Array[int] = []
var _ui_usage: Array[int] = []
var _music_player: AudioStreamPlayer
var _current_music: StringName = &""
var _playback_order: int = 0
var _muted: bool = false
var _quit_in_progress: bool = false
var _pitch_rng := RandomNumberGenerator.new()
var _combo_steps: Dictionary = {}
var _combo_last_ms: Dictionary = {}
var last_sfx_pitch: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	_pitch_rng.randomize()
	_create_pool(_sfx_players, _sfx_usage, SFX_POOL_SIZE, &"SFX")
	_create_pool(_ui_players, _ui_usage, UI_POOL_SIZE, &"UI")
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = &"Music"
	add_child(_music_player)
	Events.crate_destroyed.connect(_on_crate_destroyed)
	Events.explosion_resolved.connect(_on_explosion_resolved)
	Session.apply_audio_settings()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		stop_all_and_quit()


func _exit_tree() -> void:
	stop_all()


func stop_all_and_quit() -> void:
	if _quit_in_progress:
		return
	_quit_in_progress = true
	get_tree().paused = true
	stop_all()
	await get_tree().create_timer(0.10, true).timeout
	get_tree().quit()


func stop_all() -> void:
	for player: AudioStreamPlayer in _sfx_players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	for player: AudioStreamPlayer in _ui_players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_music_player):
		_music_player.stop()
		_music_player.stream = null
	_current_music = &""


func reset_sfx_combos() -> void:
	_combo_steps.clear()
	_combo_last_ms.clear()
	last_sfx_pitch = 1.0


func resolve_match_music(map_id: StringName, sky_drop_mode: bool = false, boss_raid_mode: bool = false) -> StringName:
	if boss_raid_mode:
		return &"boss"
	if sky_drop_mode:
		return &"sky_drop"
	if map_id == &"newyear_fair":
		return &"newyear"
	if map_id == &"christmas_town":
		return &"christmas"
	return &"match"


func play_sfx(cue: StringName, custom_pitch: float = -1.0) -> void:
	if _quit_in_progress:
		return
	if not SFX_CUES.has(cue):
		push_error("Unknown SFX cue: %s" % String(cue))
		return
	var stream: AudioStream = _load_audio(SFX_PATH % String(cue))
	if stream == null:
		return
	if UI_CUES.has(cue):
		var ui_pitch: float = custom_pitch if custom_pitch > 0.0 else 1.0
		last_sfx_pitch = ui_pitch
		_play_on_pool(_ui_players, _ui_usage, stream, ui_pitch)
	else:
		var pitch: float = custom_pitch
		if pitch <= 0.0:
			if COMBO_CUES.has(cue):
				pitch = _next_combo_pitch(cue)
			elif JITTER_CUES.has(cue):
				pitch = _pitch_rng.randf_range(0.945, 1.055)
			else:
				pitch = 1.0
		last_sfx_pitch = pitch
		_play_on_pool(_sfx_players, _sfx_usage, stream, pitch)


func play_sfx_combo(cue: StringName, combo_channel: StringName = &"") -> float:
	var ch: StringName = cue if combo_channel == &"" else combo_channel
	var pitch: float = _next_combo_pitch(ch)
	play_sfx(cue, pitch)
	return pitch


func _next_combo_pitch(channel: StringName) -> float:
	var now_ms: int = Time.get_ticks_msec()
	var prev_ms: int = int(_combo_last_ms.get(channel, -999999))
	var step: int = 0
	if now_ms - prev_ms <= COMBO_WINDOW_MSEC:
		step = mini(int(_combo_steps.get(channel, 0)) + 1, COMBO_SCALE_RATIOS.size() - 1)
	_combo_steps[channel] = step
	_combo_last_ms[channel] = now_ms
	return COMBO_SCALE_RATIOS[step]


func play_music(cue: StringName) -> void:
	if _quit_in_progress:
		return
	if not MUSIC_CUES.has(cue):
		push_error("Unknown music cue: %s" % String(cue))
		return
	if cue == _current_music and _music_player.playing:
		return
	var stream: AudioStream = _load_audio(MUSIC_PATH % String(cue))
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		var ogg: AudioStreamOggVorbis = stream as AudioStreamOggVorbis
		ogg.loop = LOOPING_MUSIC.has(cue)
	_music_player.stream = stream
	_current_music = cue
	_music_player.play()


func set_volume(bus_name: StringName, linear: float) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_error("Unknown audio bus: %s" % String(bus_name))
		return
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(clampf(linear, 0.0, 1.0)))


func get_volume(bus_name: StringName) -> float:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	if bus_index < 0:
		push_error("Unknown audio bus: %s" % String(bus_name))
		return 0.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(bus_index)), 0.0, 1.0)


func set_muted(muted: bool) -> void:
	_muted = muted
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Master"), muted)


func is_muted() -> bool:
	return _muted


func get_current_music() -> StringName:
	return _current_music


func _create_pool(
	players: Array[AudioStreamPlayer],
	usage: Array[int],
	pool_size: int,
	bus_name: StringName
) -> void:
	for index: int in pool_size:
		var player: AudioStreamPlayer = AudioStreamPlayer.new()
		player.bus = bus_name
		add_child(player)
		players.append(player)
		usage.append(0)


func _load_audio(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_error("Missing audio: %s" % path)
		return null
	var resource: Resource = ResourceLoader.load(path)
	if resource is AudioStream:
		return resource as AudioStream
	push_error("Invalid audio: %s" % path)
	return null


func _play_on_pool(
	players: Array[AudioStreamPlayer],
	usage: Array[int],
	stream: AudioStream,
	pitch_scale: float = 1.0
) -> void:
	var selected_index: int = -1
	for index: int in players.size():
		if not players[index].playing:
			selected_index = index
			break
	if selected_index < 0:
		selected_index = 0
		for index: int in range(1, players.size()):
			if usage[index] < usage[selected_index]:
				selected_index = index
	_playback_order += 1
	usage[selected_index] = _playback_order
	var player: AudioStreamPlayer = players[selected_index]
	player.stop()
	player.stream = stream
	player.pitch_scale = clampf(pitch_scale, 0.5, 2.2)
	player.play()


func _on_crate_destroyed(_cell: Vector2i) -> void:
	play_sfx(&"crate_break")


func _on_explosion_resolved(_cells: Array[Vector2i]) -> void:
	play_sfx(&"explosion")