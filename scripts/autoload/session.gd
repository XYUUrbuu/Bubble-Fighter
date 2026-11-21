extends Node

const SETTINGS_PATH = "user://settings.cfg"
const DEFAULT_CHARACTER_ID: StringName = &"claude"
const DEFAULT_MAP_ID: StringName = &"garden_arena"
const DEFAULT_BOT_DIFFICULTY: StringName = &"normal"
const DEFAULT_VOLUME: float = 1.0
const VALID_MAP_IDS: Array[StringName] = [
	&"garden_arena",
	&"rose_corridor",
	&"terraced_nursery",
	&"starleaf_plaza",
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

var selected_character_id: StringName = DEFAULT_CHARACTER_ID
var selected_map_id: StringName = DEFAULT_MAP_ID
var bot_difficulty: StringName = DEFAULT_BOT_DIFFICULTY
var master: float = DEFAULT_VOLUME
var music: float = DEFAULT_VOLUME
var sfx: float = DEFAULT_VOLUME
var ui: float = DEFAULT_VOLUME
var muted: bool = false


func _ready() -> void:
	load_settings()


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

	master = _read_volume(config, "master")
	music = _read_volume(config, "music")
	sfx = _read_volume(config, "sfx")
	ui = _read_volume(config, "ui")

	var muted_value: Variant = config.get_value("audio", "muted", false)
	if typeof(muted_value) == TYPE_BOOL:
		muted = muted_value


func save_settings(path: String = SETTINGS_PATH) -> void:
	var config := ConfigFile.new()
	config.set_value("audio", "master", master)
	config.set_value("audio", "music", music)
	config.set_value("audio", "sfx", sfx)
	config.set_value("audio", "ui", ui)
	config.set_value("audio", "muted", muted)
	config.set_value("selection", "character_id", String(selected_character_id))
	config.set_value("selection", "map_id", String(selected_map_id))
	config.set_value("selection", "bot_difficulty", String(bot_difficulty))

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
	save_settings()
	return valid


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


func _reset_defaults() -> void:
	selected_character_id = DEFAULT_CHARACTER_ID
	selected_map_id = DEFAULT_MAP_ID
	bot_difficulty = DEFAULT_BOT_DIFFICULTY
	master = DEFAULT_VOLUME
	music = DEFAULT_VOLUME
	sfx = DEFAULT_VOLUME
	ui = DEFAULT_VOLUME
	muted = false


func _read_volume(config: ConfigFile, key: String) -> float:
	var value: Variant = config.get_value("audio", key, DEFAULT_VOLUME)
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return DEFAULT_VOLUME

	var numeric_value := float(value)
	if not is_finite(numeric_value) or numeric_value < 0.0 or numeric_value > 1.0:
		return DEFAULT_VOLUME
	return numeric_value