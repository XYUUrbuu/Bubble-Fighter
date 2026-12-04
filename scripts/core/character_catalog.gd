class_name CharacterCatalog
extends RefCounted

const DEFAULT_ID: StringName = &"claude"
const CHARACTER_IDS: Array[StringName] = [&"gpt", &"claude", &"grok", &"deepseek", &"doubao", &"chinatsu"]
const WALK_FRAME_COUNT: int = 12
const WALK_FPS: float = 16.0
const IDLE_FRAME_COUNT: int = 6
const IDLE_FPS: float = 6.0
const TITLE_PORTRAIT_FRAME_COUNT: int = 3
const HOVER_BOUNCE_CYCLE: float = 0.84

const CHARACTERS: Dictionary = {
	&"gpt": {
		"id": &"gpt",
		"display_name": "GPT",
		"title": "白龙少女",
		"talent_tag": "火力",
		"talent_desc": "开局爆炸范围 +1 格",
		"ultimate_name": "炎龙十字爆",
		"ultimate_desc": "四向齐射烈焰火球清场破箱",
		"portrait_select": "res://art/characters/gpt/portrait_select.png",
		"portrait_victory": "res://art/characters/gpt/portrait_victory.png",
		"portrait_defeat": "res://art/characters/gpt/portrait_defeat.png",
		"portrait_title_frames": [
			"res://art/characters/gpt/portrait_title_01.png",
			"res://art/characters/gpt/portrait_title_02.png",
			"res://art/characters/gpt/portrait_title_03.png",
		],
		"accent_color": Color(0.76, 0.68, 0.94),
	},
	&"claude": {
		"id": &"claude",
		"display_name": "Claude",
		"title": "星芒书使",
		"talent_tag": "稳健",
		"talent_desc": "开局自带 1 层护盾",
		"ultimate_name": "星芒领域",
		"ultimate_desc": "护盾净化加速并震飞周围炸弹",
		"portrait_select": "res://art/characters/claude/portrait_select.png",
		"portrait_victory": "res://art/characters/claude/portrait_victory.png",
		"portrait_defeat": "res://art/characters/claude/portrait_defeat.png",
		"portrait_title_frames": [
			"res://art/characters/claude/portrait_title_01.png",
			"res://art/characters/claude/portrait_title_02.png",
			"res://art/characters/claude/portrait_title_03.png",
		],
		"accent_color": Color(0.97, 0.75, 0.55),
	},
	&"grok": {
		"id": &"grok",
		"display_name": "Grok",
		"title": "皇冠战姬",
		"talent_tag": "鬼才",
		"talent_desc": "开局自带踢弹能力",
		"ultimate_name": "皇冠巨弹",
		"ultimate_desc": "召唤巨型黄金穿透弹并强力踢出",
		"portrait_select": "res://art/characters/grok/portrait_select.png",
		"portrait_victory": "res://art/characters/grok/portrait_victory.png",
		"portrait_defeat": "res://art/characters/grok/portrait_defeat.png",
		"portrait_title_frames": [
			"res://art/characters/grok/portrait_title_01.png",
			"res://art/characters/grok/portrait_title_02.png",
			"res://art/characters/grok/portrait_title_03.png",
		],
		"accent_color": Color(0.85, 0.66, 0.36),
	},
	&"deepseek": {
		"id": &"deepseek",
		"display_name": "DeepSeek",
		"title": "鲸尾女仆",
		"talent_tag": "灵动",
		"talent_desc": "开局移速更快",
		"ultimate_name": "潮汐瞬影",
		"ultimate_desc": "穿越障碍瞬移 3 格并在原地留雷",
		"portrait_select": "res://art/characters/deepseek/portrait_select.png",
		"portrait_victory": "res://art/characters/deepseek/portrait_victory.png",
		"portrait_defeat": "res://art/characters/deepseek/portrait_defeat.png",
		"portrait_title_frames": [
			"res://art/characters/deepseek/portrait_title_01.png",
			"res://art/characters/deepseek/portrait_title_02.png",
			"res://art/characters/deepseek/portrait_title_03.png",
		],
		"accent_color": Color(0.44, 0.66, 0.92),
	},
	&"doubao": {
		"id": &"doubao",
		"display_name": "豆包",
		"title": "元气团子",
		"talent_tag": "连弹",
		"talent_desc": "双弹连放 · 1.7s 速爆",
		"ultimate_name": "元气连环阵",
		"ultimate_desc": "前方三叉瞬铺 3 颗增幅金弹，连爆回能并获无敌加速",
		"portrait_select": "res://art/characters/doubao/portrait_select.png",
		"portrait_victory": "res://art/characters/doubao/portrait_victory.png",
		"portrait_defeat": "res://art/characters/doubao/portrait_defeat.png",
		"portrait_title_frames": [
			"res://art/characters/doubao/portrait_title_01.png",
			"res://art/characters/doubao/portrait_title_02.png",
			"res://art/characters/doubao/portrait_title_03.png",
		],
		"accent_color": Color(0.95, 0.76, 0.22),
	},
	&"chinatsu": {
		"id": &"chinatsu",
		"display_name": "千夏",
		"title": "音浪天使",
		"talent_tag": "音浪",
		"talent_desc": "2发火炮 · 轻盈移速",
		"ultimate_name": "天使音浪炮",
		"ultimate_desc": "向前轰出穿透音浪激光并震飞周围炸弹，附带天使疾跑",
		"portrait_select": "res://art/characters/chinatsu/portrait_select.png",
		"portrait_victory": "res://art/characters/chinatsu/portrait_victory.png",
		"portrait_defeat": "res://art/characters/chinatsu/portrait_defeat.png",
		"portrait_title_frames": [
			"res://art/characters/chinatsu/portrait_title_01.png",
			"res://art/characters/chinatsu/portrait_title_02.png",
			"res://art/characters/chinatsu/portrait_title_03.png",
		],
		"accent_color": Color(0.94, 0.50, 0.68),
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


static func get_title_portrait_textures(id: StringName) -> Array[Texture2D]:
	var resolved_id: StringName = id if is_valid(id) else DEFAULT_ID
	var info: Dictionary = CHARACTERS.get(resolved_id, {})
	var out: Array[Texture2D] = []
	var paths_val: Variant = info.get("portrait_title_frames", [])
	if paths_val is Array:
		for p_var: Variant in (paths_val as Array):
			var p: String = String(p_var)
			if not p.is_empty() and ResourceLoader.exists(p):
				var tex := ResourceLoader.load(p) as Texture2D
				if tex != null:
					out.append(tex)
	if out.is_empty():
		var fallback_path: String = String(info.get("portrait_select", ""))
		if not fallback_path.is_empty() and ResourceLoader.exists(fallback_path):
			var fb := ResourceLoader.load(fallback_path) as Texture2D
			if fb != null:
				out.append(fb)
	return out


## 仿照预览视频的 3 帧悬停欢快跳跃循环：
## 0.00-0.13s 蓄力轻蹲 (Frame 0) -> 0.13-0.48s 腾空欢呼 (Frame 1) ->
## 0.48-0.64s 柔和闭眼缓冲落地 (Frame 2) -> 0.64-0.84s 平滑起身回正 (Frame 0)
static func sample_hover_bounce(elapsed: float) -> Dictionary:
	var t: float = fposmod(maxf(elapsed, 0.0), HOVER_BOUNCE_CYCLE)
	if t < 0.13:
		var u: float = sin((t / 0.13) * PI * 0.5)
		return {
			"frame": 0,
			"offset_y": lerpf(0.0, 5.5, u),
			"scale": Vector2(lerpf(1.0, 1.07, u), lerpf(1.0, 0.92, u)),
			"rotation": 0.0,
		}
	if t < 0.48:
		var u: float = (t - 0.13) / 0.35
		var arc: float = sin(u * PI)
		var stretch: float = sin(minf(u * 2.0, 1.0) * PI)
		return {
			"frame": 1,
			"offset_y": -19.0 * arc,
			"scale": Vector2(1.0 - 0.03 * stretch + 0.02 * arc, 1.0 + 0.06 * stretch + 0.02 * arc),
			"rotation": sin(u * PI * 2.0) * 0.035,
		}
	if t < 0.64:
		var u: float = (t - 0.48) / 0.16
		var cushion: float = sin(u * PI)
		return {
			"frame": 2,
			"offset_y": 4.5 * cushion,
			"scale": Vector2(1.0 + 0.06 * cushion, 1.0 - 0.06 * cushion),
			"rotation": 0.0,
		}
	var rec: float = (t - 0.64) / 0.20
	var ease_out: float = 1.0 - pow(1.0 - rec, 2.0)
	return {
		"frame": 0,
		"offset_y": lerpf(1.2, 0.0, ease_out),
		"scale": Vector2(lerpf(1.02, 1.0, ease_out), lerpf(0.98, 1.0, ease_out)),
		"rotation": 0.0,
	}


static func build_sprite_frames(id: StringName) -> SpriteFrames:
	var resolved_id: StringName = id if is_valid(id) else DEFAULT_ID
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	_add_animation(frames, &"idle_down", resolved_id, "idle_down", IDLE_FRAME_COUNT, IDLE_FPS)
	_add_animation(frames, &"idle_side", resolved_id, "idle_side", IDLE_FRAME_COUNT, IDLE_FPS)
	_add_animation(frames, &"idle_up", resolved_id, "idle_up", IDLE_FRAME_COUNT, IDLE_FPS)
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