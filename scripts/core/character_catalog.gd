class_name CharacterCatalog
extends RefCounted

const DEFAULT_ID: StringName = &"claude"
const CHARACTER_IDS: Array[StringName] = [&"gpt", &"claude", &"grok", &"deepseek"]
const WALK_FRAME_COUNT: int = 3
const WALK_FPS: float = 8.0
const IDLE_FPS: float = 1.0

const CHARACTERS: Dictionary = {
	&"gpt": {
		"id": &"gpt",
		"display_name": "GPT",
		"title": "白龙少女",
		"talent_tag": "火力",
		"talent_desc": "开局爆炸范围 +1 格",
		"portrait_select": "res://art/characters/gpt/portrait_select.png",
		"portrait_victory": "res://art/characters/gpt/portrait_victory.png",
		"portrait_defeat": "res://art/characters/gpt/portrait_defeat.png",
		"accent_color": Color(0.76, 0.68, 0.94),
	},
	&"claude": {
		"id": &"claude",
		"display_name": "Claude",
		"title": "星芒书使",
		"talent_tag": "稳健",
		"talent_desc": "开局自带 1 层护盾",
		"portrait_select": "res://art/characters/claude/portrait_select.png",
		"portrait_victory": "res://art/characters/claude/portrait_victory.png",
		"portrait_defeat": "res://art/characters/claude/portrait_defeat.png",
		"accent_color": Color(0.97, 0.75, 0.55),
	},
	&"grok": {
		"id": &"grok",
		"display_name": "Grok",
		"title": "皇冠战姬",
		"talent_tag": "鬼才",
		"talent_desc": "开局自带踢弹能力",
		"portrait_select": "res://art/characters/grok/portrait_select.png",
		"portrait_victory": "res://art/characters/grok/portrait_victory.png",
		"portrait_defeat": "res://art/characters/grok/portrait_defeat.png",
		"accent_color": Color(0.85, 0.66, 0.36),
	},
	&"deepseek": {
		"id": &"deepseek",
		"display_name": "DeepSeek",
		"title": "鲸尾女仆",
		"talent_tag": "灵动",
		"talent_desc": "开局移速更快",
		"portrait_select": "res://art/characters/deepseek/portrait_select.png",
		"portrait_victory": "res://art/characters/deepseek/portrait_victory.png",
		"portrait_defeat": "res://art/characters/deepseek/portrait_defeat.png",
		"accent_color": Color(0.44, 0.66, 0.92),
	},
}


static func get_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(CHARACTER_IDS)
	return ids


static func is_valid(id: StringName) -> bool:
	return CHARACTERS.has(id)


static func get_info(id: StringName) -> Dictionary:
	if not CHARACTERS.has(id):
		return {}
	var info: Dictionary = CHARACTERS[id]
	return info.duplicate(true)


static func build_sprite_frames(id: StringName) -> SpriteFrames:
	var resolved_id: StringName = id if is_valid(id) else DEFAULT_ID
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	_add_animation(frames, &"idle_down", resolved_id, "idle_down", 1, IDLE_FPS)
	_add_animation(frames, &"idle_side", resolved_id, "idle_side", 1, IDLE_FPS)
	_add_animation(frames, &"idle_up", resolved_id, "idle_up", 1, IDLE_FPS)
	_add_animation(frames, &"walk_down", resolved_id, "walk_down", WALK_FRAME_COUNT, WALK_FPS)
	_add_animation(frames, &"walk_side", resolved_id, "walk_side", WALK_FRAME_COUNT, WALK_FPS)
	_add_animation(frames, &"walk_up", resolved_id, "walk_up", WALK_FRAME_COUNT, WALK_FPS)
	return frames


static func _add_animation(
	frames: SpriteFrames,
	animation_name: StringName,
	character_id: StringName,
	base_name: String,
	frame_count: int,
	speed: float
) -> void:
	frames.add_animation(animation_name)
	frames.set_animation_loop(animation_name, true)
	frames.set_animation_speed(animation_name, speed)
	for index: int in range(frame_count):
		var suffix: String = "" if frame_count == 1 else "_%02d" % (index + 1)
		var path: String = "res://art/characters/%s/%s%s.png" % [
			String(character_id), base_name, suffix
		]
		if not ResourceLoader.exists(path):
			push_error("CharacterCatalog: missing character texture %s." % path)
			continue
		var texture := load(path) as Texture2D
		if texture != null:
			frames.add_frame(animation_name, texture)