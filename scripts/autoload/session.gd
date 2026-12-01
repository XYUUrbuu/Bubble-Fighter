extends Node

signal fullscreen_changed(enabled: bool)

const SETTINGS_PATH = "user://settings.cfg"
const DEFAULT_CHARACTER_ID: StringName = &"claude"
const DEFAULT_P2_CHARACTER_ID: StringName = &"gpt"
const DEFAULT_MAP_ID: StringName = &"garden_arena"
const DEFAULT_BOT_DIFFICULTY: StringName = &"normal"
const DEFAULT_BOT_COUNT: int = 3
const DEFAULT_GAME_MODE: StringName = &"survival"
const DEFAULT_VOLUME: float = 1.0
const VALID_MAP_IDS: Array[StringName] = [
	&"garden_arena",
	&"rose_corridor",
	&"terraced_nursery",
	&"starleaf_plaza",
	&"newyear_fair",
	&"christmas_town",
]
const VALID_BOT_DIFFICULTIES: Array[StringName] = [
	&"easy",
	&"normal",
	&"hard",
]
const BOT_DIFFICULTY_LABELS: Dictionary = {
	&"easy": "简单",
	&"normal": "普通",
	&"hard": "困难",
}
const VALID_GAME_MODES: Array[StringName] = [
	&"survival",
	&"gold_rush",
	&"king_of_garden",
	&"sky_drop",
	&"boss_raid",
]
const GAME_MODE_LABELS: Dictionary = {
	&"survival": "生存战",
	&"gold_rush": "淘金战 90s",
	&"king_of_garden": "王座争夺 90s",
	&"sky_drop": "落板求生",
	&"boss_raid": "Boss 合作突袭",
}

var selected_character_id: StringName = DEFAULT_CHARACTER_ID
var selected_p2_character_id: StringName = DEFAULT_P2_CHARACTER_ID
var two_player_enabled: bool = false
var selected_map_id: StringName = DEFAULT_MAP_ID
var bot_difficulty: StringName = DEFAULT_BOT_DIFFICULTY
var bot_count: int = DEFAULT_BOT_COUNT
var game_mode: StringName = DEFAULT_GAME_MODE
var master: float = DEFAULT_VOLUME
var music: float = DEFAULT_VOLUME
var sfx: float = DEFAULT_VOLUME
var ui: float = DEFAULT_VOLUME
var muted: bool = false
var matches_played: int = 0
var wins: int = 0
var win_streak: int = 0
var best_win_streak: int = 0
var total_eliminations: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	var is_f11: bool = (
		key_event.keycode == KEY_F11
		and not key_event.alt_pressed
		and not key_event.ctrl_pressed
		and not key_event.shift_pressed
	)
	var is_alt_enter: bool = (
		key_event.alt_pressed
		and (key_event.keycode == KEY_ENTER or key_event.keycode == KEY_KP_ENTER)
	)
	if is_f11 or is_alt_enter:
		toggle_fullscreen()
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func is_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var mode: int = DisplayServer.window_get_mode()
	return (
		mode == DisplayServer.WINDOW_MODE_FULLSCREEN
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	)


func set_fullscreen(enabled: bool) -> void:
	if DisplayServer.get_name() == "headless":
		fullscreen_changed.emit(enabled)
		return
	var target_mode: int = (
		DisplayServer.WINDOW_MODE_FULLSCREEN if enabled else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
	fullscreen_changed.emit(is_fullscreen())


func toggle_fullscreen() -> void:
	set_fullscreen(not is_fullscreen())


func load_settings(path: String = SETTINGS_PATH) -> void:
	_reset_defaults()
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return

	var character_value: Variant = config.get_value(
		"selection", "character_id", DEFAULT_CHARACTER_ID
	)
	if typeof(character_value) in [TYPE_STRING, TYPE_STRING_NAME]:
		var character_id := StringName(String(character_value))
		selected_character_id = character_id if CharacterCatalog.is_valid(character_id) \
			else DEFAULT_CHARACTER_ID

	var p2_char_value: Variant = config.get_value(
		"selection", "p2_character_id", DEFAULT_P2_CHARACTER_ID
	)
	if typeof(p2_char_value) in [TYPE_STRING, TYPE_STRING_NAME]:
		var p2_id := StringName(String(p2_char_value))
		selected_p2_character_id = p2_id if CharacterCatalog.is_valid(p2_id) \
			else DEFAULT_P2_CHARACTER_ID
	ensure_distinct_p2_character()

	var two_p_value: Variant = config.get_value("selection", "two_player_enabled", false)
	if typeof(two_p_value) == TYPE_BOOL:
		two_player_enabled = two_p_value

	var map_value: Variant = config.get_value("selection", "map_id", DEFAULT_MAP_ID)
	if typeof(map_value) in [TYPE_STRING, TYPE_STRING_NAME]:
		var map_id := StringName(String(map_value))
		if map_id in VALID_MAP_IDS:
			selected_map_id = map_id

	var diff_value: Variant = config.get_value("selection", "bot_difficulty", DEFAULT_BOT_DIFFICULTY)
	if typeof(diff_value) in [TYPE_STRING, TYPE_STRING_NAME]:
		var diff_id := StringName(String(diff_value))
		if diff_id in VALID_BOT_DIFFICULTIES:
			bot_difficulty = diff_id

	var bot_count_value: Variant = config.get_value("selection", "bot_count", DEFAULT_BOT_COUNT)
	if typeof(bot_count_value) == TYPE_INT:
		bot_count = clampi(int(bot_count_value), 0, 3)

	var mode_value: Variant = config.get_value("selection", "game_mode", DEFAULT_GAME_MODE)
	if typeof(mode_value) in [TYPE_STRING, TYPE_STRING_NAME]:
		var mode_id := StringName(String(mode_value))
		if mode_id in VALID_GAME_MODES:
			game_mode = mode_id

	master = _read_volume(config, "master")
	music = _read_volume(config, "music")
	sfx = _read_volume(config, "sfx")
	ui = _read_volume(config, "ui")

	var muted_value: Variant = config.get_value("audio", "muted", false)
	if typeof(muted_value) == TYPE_BOOL:
		muted = muted_value

	matches_played = _read_non_negative_int(config, "stats", "matches_played")
	wins = _read_non_negative_int(config, "stats", "wins")
	win_streak = _read_non_negative_int(config, "stats", "win_streak")
	best_win_streak = _read_non_negative_int(config, "stats", "best_win_streak")
	total_eliminations = _read_non_negative_int(config, "stats", "total_eliminations")


func save_settings(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", master)
	config.set_value("audio", "music", music)
	config.set_value("audio", "sfx", sfx)
	config.set_value("audio", "ui", ui)
	config.set_value("audio", "muted", muted)
	config.set_value("selection", "character_id", String(selected_character_id))
	config.set_value("selection", "p2_character_id", String(selected_p2_character_id))
	config.set_value("selection", "two_player_enabled", two_player_enabled)
	config.set_value("selection", "map_id", String(selected_map_id))
	config.set_value("selection", "bot_difficulty", String(bot_difficulty))
	config.set_value("selection", "bot_count", bot_count)
	config.set_value("selection", "game_mode", String(game_mode))
	config.set_value("stats", "matches_played", matches_played)
	config.set_value("stats", "wins", wins)
	config.set_value("stats", "win_streak", win_streak)
	config.set_value("stats", "best_win_streak", best_win_streak)
	config.set_value("stats", "total_eliminations", total_eliminations)

	var error := config.save(path)
	if error != OK:
		push_error("无法保存设置：%s（错误码 %d）" % [path, error])


func apply_audio_settings() -> void:
	Audio.set_volume(&"Master", master)
	Audio.set_volume(&"Music", music)
	Audio.set_volume(&"SFX", sfx)
	Audio.set_volume(&"UI", ui)
	Audio.set_muted(muted)


func set_volume(bus_name: StringName, value: float) -> void:
	var applied_value := DEFAULT_VOLUME if not is_finite(value) else clampf(value, 0.0, 1.0)
	match bus_name:
		&"Master":
			master = applied_value
		&"Music":
			music = applied_value
		&"SFX":
			sfx = applied_value
		&"UI":
			ui = applied_value
		_:
			push_error("未知音频总线：%s" % bus_name)
			return

	Audio.set_volume(bus_name, applied_value)
	save_settings()


func set_muted(value: bool) -> void:
	muted = value
	Audio.set_muted(muted)
	save_settings()


func set_selected_character(character_id: StringName) -> bool:
	var valid := CharacterCatalog.is_valid(character_id)
	selected_character_id = character_id if valid else DEFAULT_CHARACTER_ID
	ensure_distinct_p2_character()
	save_settings()
	return valid


func set_selected_p2_character(character_id: StringName) -> bool:
	var valid := CharacterCatalog.is_valid(character_id)
	selected_p2_character_id = character_id if valid else DEFAULT_P2_CHARACTER_ID
	if selected_p2_character_id == selected_character_id:
		ensure_distinct_p2_character()
	save_settings()
	return valid


func ensure_distinct_p2_character() -> void:
	if selected_p2_character_id != selected_character_id and CharacterCatalog.is_valid(selected_p2_character_id):
		return
	for cid: StringName in CharacterCatalog.get_ids():
		if cid != selected_character_id:
			selected_p2_character_id = cid
			return
	selected_p2_character_id = DEFAULT_P2_CHARACTER_ID


func set_two_player_enabled(enabled: bool) -> void:
	two_player_enabled = enabled
	ensure_distinct_p2_character()
	save_settings()


func set_selected_map(map_id: StringName) -> void:
	selected_map_id = map_id if map_id in VALID_MAP_IDS else DEFAULT_MAP_ID
	save_settings()


func is_valid_bot_difficulty(difficulty_id: StringName) -> bool:
	return difficulty_id in VALID_BOT_DIFFICULTIES


func set_bot_difficulty(difficulty_id: StringName) -> bool:
	var valid: bool = is_valid_bot_difficulty(difficulty_id)
	bot_difficulty = difficulty_id if valid else DEFAULT_BOT_DIFFICULTY
	save_settings()
	return valid


func get_bot_difficulty_label(difficulty_id: StringName = &"") -> String:
	var resolved: StringName = bot_difficulty if difficulty_id == &"" else difficulty_id
	return String(BOT_DIFFICULTY_LABELS.get(resolved, "普通"))


func is_bot_count_configurable(mode_id: StringName = &"") -> bool:
	var resolved: StringName = game_mode if mode_id == &"" else mode_id
	return resolved != &"sky_drop"


func get_allowed_bot_counts(mode_id: StringName = &"", is_two_player: int = -1) -> Array[int]:
	var resolved: StringName = game_mode if mode_id == &"" else mode_id
	if resolved == &"sky_drop":
		return []
	var is_2p: bool = two_player_enabled if is_two_player < 0 else (is_two_player > 0)
	if is_2p:
		return [0, 1, 2]
	if resolved == &"boss_raid":
		return [0, 1, 2, 3]
	return [1, 2, 3]


func get_effective_bot_count(mode_id: StringName = &"", is_two_player: int = -1) -> int:
	var allowed: Array[int] = get_allowed_bot_counts(mode_id, is_two_player)
	if allowed.is_empty():
		var is_2p: bool = two_player_enabled if is_two_player < 0 else (is_two_player > 0)
		return 14 if is_2p else 15
	return clampi(bot_count, allowed[0], allowed[allowed.size() - 1])


func set_bot_count(count: int) -> int:
	var allowed: Array[int] = get_allowed_bot_counts()
	if allowed.is_empty():
		bot_count = clampi(count, 0, 3)
	else:
		bot_count = clampi(count, allowed[0], allowed[allowed.size() - 1])
	save_settings()
	return bot_count


func is_valid_game_mode(mode_id: StringName) -> bool:
	return mode_id in VALID_GAME_MODES


func set_game_mode(mode_id: StringName) -> bool:
	var valid: bool = is_valid_game_mode(mode_id)
	game_mode = mode_id if valid else DEFAULT_GAME_MODE
	save_settings()
	return valid


func get_game_mode_label(mode_id: StringName = &"") -> String:
	var resolved: StringName = game_mode if mode_id == &"" else mode_id
	return String(GAME_MODE_LABELS.get(resolved, "生存战"))


func is_gold_rush_mode() -> bool:
	return game_mode == &"gold_rush"


func is_king_of_garden_mode() -> bool:
	return game_mode == &"king_of_garden"


func is_sky_drop_mode() -> bool:
	return game_mode == &"sky_drop"


func is_boss_raid_mode() -> bool:
	return game_mode == &"boss_raid"


func record_match_result(won: bool, round_eliminations: int = 0) -> void:
	matches_played += 1
	total_eliminations += maxi(round_eliminations, 0)
	if won:
		wins += 1
		win_streak += 1
		best_win_streak = maxi(best_win_streak, win_streak)
	else:
		win_streak = 0
	save_settings()


func _reset_defaults() -> void:
	selected_character_id = DEFAULT_CHARACTER_ID
	selected_p2_character_id = DEFAULT_P2_CHARACTER_ID
	two_player_enabled = false
	selected_map_id = DEFAULT_MAP_ID
	bot_difficulty = DEFAULT_BOT_DIFFICULTY
	bot_count = DEFAULT_BOT_COUNT
	game_mode = DEFAULT_GAME_MODE
	master = DEFAULT_VOLUME
	music = DEFAULT_VOLUME
	sfx = DEFAULT_VOLUME
	ui = DEFAULT_VOLUME
	muted = false
	matches_played = 0
	wins = 0
	win_streak = 0
	best_win_streak = 0
	total_eliminations = 0


func _read_non_negative_int(config: ConfigFile, section: String, key: String) -> int:
	var value: Variant = config.get_value(section, key, 0)
	if typeof(value) == TYPE_INT:
		return maxi(int(value), 0)
	return 0


func _read_volume(config: ConfigFile, key: String) -> float:
	var value: Variant = config.get_value("audio", key, DEFAULT_VOLUME)
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return DEFAULT_VOLUME

	var numeric_value := float(value)
	if not is_finite(numeric_value) or numeric_value < 0.0 or numeric_value > 1.0:
		return DEFAULT_VOLUME
	return numeric_value