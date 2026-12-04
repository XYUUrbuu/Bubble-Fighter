class_name Player
extends CharacterBody2D

signal eliminated
signal damaged

const STEP_ARRIVE_EPSILON: float = 0.5
const CORNER_CLIP_MARGIN_PX: float = 9.0
const SHADOW_COLOR: Color = Color(0.24, 0.18, 0.12, 0.24)
const BOOST_TINT: Color = Color(1.08, 1.06, 0.86, 1.0)
const HURT_FLASH_SECONDS: float = 0.12
const TAKEOVER_FOCUS_DURATION: float = 0.80
const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const WALK_FRAME_HOPS: Array[float] = [0.0, 0.36, 0.78, 1.0, 0.72, 0.30, 0.0, 0.36, 0.78, 1.0, 0.72, 0.30]

var health: int = Constants.INITIAL_HEALTH
var max_health: int = Constants.INITIAL_HEALTH
var token_capacity: int = Constants.INITIAL_TOKEN_CAPACITY
var blast_range: int = Constants.INITIAL_BLAST_RANGE
var move_speed: float = Constants.INITIAL_MOVE_SPEED
var grid_position: Vector2i
var spawn_cell: Vector2i = Vector2i.ZERO
var alive: bool = true
var controls_enabled: bool = true
var invincible_remaining: float = 0.0
var facing_direction: Vector2i = Vector2i.DOWN
var push_cooldown_remaining: float = 0.0
var boost_remaining: float = 0.0
var can_kick: bool = false
var has_shield: bool = false
var laser_charges: int = 0
var freeze_charges: int = 0
var fireball_charges: int = 0
var freeze_remaining: float = 0.0
var is_ghost: bool = false
var event_speed_scale: float = 1.0
var dash_remaining: float = 0.0
var dash_cooldown_remaining: float = 0.0
var dash_direction: Vector2i = Vector2i.DOWN
var magnet_remaining: float = 0.0
var remote_charges: int = 0
var ultimate_charge: float = 0.0
var sky_drop_mode: bool = false
var is_human_controlled: bool = false
var player_slot: int = 1
var two_player_input_split: bool = false
var co_op_ally_team: bool = false
var squad_index: int = 1
var is_allied_to_player: bool = false
var jump_active: bool = false
var jump_cooldown_remaining: float = 0.0
var jump_start_pos: Vector2 = Vector2.ZERO
var jump_end_pos: Vector2 = Vector2.ZERO
var jump_target_cell: Vector2i = Vector2i.ZERO
var jump_elapsed: float = 0.0
var jump_duration: float = Constants.SKY_DROP_JUMP_DURATION_SECONDS
var _sky_drop_ref: SkyDropSystem = null
var _christmas_ref: ChristmasTownSystem = null
var _takeover_highlight_remaining: float = 0.0
var _takeover_focus_elapsed: float = 99.0
var _sky_drop_scaled: bool = false
var _ultimate_ring_elapsed: float = 99.0
# 逐格移动状态仅供 Bot 沿格路径使用；玩家本体走 CharacterBody2D 连续移动。
var grid_step_active: bool = false
var step_target_cell: Vector2i

@export var character_id: StringName = &"claude"

var _board: Board = null
var _tokens: TokenSystem = null
var _character_applied: bool = false
var _step_start_cell: Vector2i
var _axis_priority_vertical: bool = false
var _place_buffer_remaining: float = 0.0
var _laser_cooldown_remaining: float = 0.0
var _push_intent_dir: Vector2i = Vector2i.ZERO
var _push_intent_elapsed: float = 0.0
var _hurt_flash_remaining: float = 0.0
var _visual_elapsed: float = 0.0
var _shield_bubble: ShieldBubble = null
var _ice_overlay: IceCubeOverlay = null
var _weapon_display: WeaponDisplay = null
var _prompt_overlay: Node2D = null
var _base_sprite_scale: Vector2 = Vector2.ONE
var _base_sprite_pos: Vector2 = Vector2.ZERO
var _accent_color: Color = Color(0.45, 0.90, 0.56)
var _action_pop: float = 0.0
var _walk_hop_phase: float = 0.0
var _hop_height: float = 0.0
var _dust_timer: float = 0.0
var _dust_puffs: Array[Dictionary] = []
var _dash_ghost_timer: float = 0.0
var _dash_ghosts: Array[Dictionary] = []
var _prev_visual_pos: Vector2 = Vector2.ZERO
var _elimination_tween: Tween = null
var _pending_attacker: Node2D = null
var _pending_attack_was_ghost: bool = false
var _default_collision_layer: int = 0
var _default_collision_mask: int = 0

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	is_human_controlled = not (self is Bot)
	z_index = 6 if is_human_controlled else 3
	_default_collision_layer = collision_layer
	_default_collision_mask = collision_mask
	if _sprite != null:
		_base_sprite_scale = _sprite.scale
		_base_sprite_pos = _sprite.position
	_prev_visual_pos = global_position
	_shield_bubble = ShieldBubble.new()
	_shield_bubble.name = "ShieldBubble"
	add_child(_shield_bubble)
	_ice_overlay = IceCubeOverlay.new()
	_ice_overlay.name = "IceCubeOverlay"
	add_child(_ice_overlay)
	_weapon_display = WeaponDisplay.new()
	_weapon_display.name = "WeaponDisplay"
	add_child(_weapon_display)
	_prompt_overlay = Node2D.new()
	_prompt_overlay.name = "PromptOverlay"
	_prompt_overlay.z_as_relative = false
	_prompt_overlay.z_index = 26
	_prompt_overlay.draw.connect(_draw_prompt_overlay)
	add_child(_prompt_overlay)
	if not _character_applied:
		apply_character(Session.selected_character_id)
	if _sprite.sprite_frames != null and not _sprite.is_playing():
		_play_idle_animation()
	queue_redraw()
	_prompt_overlay.queue_redraw()


func _process(delta: float) -> void:
	if not alive or _sprite == null:
		return
	var moved_dist: float = global_position.distance_to(_prev_visual_pos)
	var is_moving_now: bool = moved_dist > 0.25 or velocity.length() > 6.0 or dash_remaining > 0.0 or jump_active
	_prev_visual_pos = global_position

	_action_pop = maxf(_action_pop - delta * 5.2, 0.0)
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0

	if jump_active:
		var jp: float = clampf(jump_elapsed / maxf(jump_duration, 0.01), 0.0, 1.0)
		var arc_h: float = sin(jp * PI)
		_hop_height = arc_h * 34.0 * tile_scale
		_sprite.position = _base_sprite_pos + Vector2(0.0, -_hop_height)
		_sprite.rotation = float(facing_direction.x) * 0.09 * arc_h
		_sprite.scale = Vector2(
			_base_sprite_scale.x * (1.0 - 0.10 * arc_h),
			_base_sprite_scale.y * (1.0 + 0.15 * arc_h)
		)
	elif is_moving_now and freeze_remaining <= 0.0:
		var spd_ratio: float = clampf(get_current_speed() / Constants.INITIAL_MOVE_SPEED, 0.85, 1.55)
		_sprite.speed_scale = spd_ratio * (1.35 if dash_remaining > 0.0 else 1.0)
		var f_idx: int = clampi(_sprite.frame % WALK_FRAME_HOPS.size(), 0, WALK_FRAME_HOPS.size() - 1)
		var frame_hop: float = WALK_FRAME_HOPS[f_idx]
		var target_hop: float = frame_hop * (1.4 if dash_remaining > 0.0 else 1.9) * tile_scale
		if sky_drop_mode and dash_remaining > 0.0:
			var dp: float = clampf(dash_remaining / maxf(Constants.DASH_DURATION_SECONDS, 0.01), 0.0, 1.0)
			target_hop = sin(dp * PI) * 14.0 * tile_scale
		_hop_height = lerpf(_hop_height, target_hop, clampf(delta * 26.0, 0.0, 1.0))
		_sprite.position = _base_sprite_pos + Vector2(0.0, -_hop_height)

		# 仅水平行进时轻柔前倾，上下移动保持直立零左右晃脑
		var target_rot: float = float(facing_direction.x) * (0.075 if dash_remaining > 0.0 else 0.036)
		_sprite.rotation = lerpf(_sprite.rotation, target_rot, clampf(delta * 16.0, 0.0, 1.0))

		var stride_spring: float = (frame_hop - 0.45) * 0.028
		var dash_stretch: float = 0.08 if dash_remaining > 0.0 else 0.0
		var pop_x: float = 1.0 + _action_pop * 0.14 - stride_spring + dash_stretch
		var pop_y: float = 1.0 - _action_pop * 0.10 + stride_spring - dash_stretch * 0.65
		_sprite.scale = Vector2(_base_sprite_scale.x * pop_x, _base_sprite_scale.y * pop_y)

		_dust_timer += delta
		var dust_interval: float = 0.045 if dash_remaining > 0.0 else (0.08 if boost_remaining > 0.0 else 0.14)
		if _dust_timer >= dust_interval:
			_dust_timer = 0.0
			_spawn_footstep_dust()
		if dash_remaining > 0.0:
			_dash_ghost_timer += delta
			if _dash_ghost_timer >= 0.032:
				_dash_ghost_timer = 0.0
				_spawn_dash_ghost()
	else:
		_sprite.speed_scale = 1.0
		_hop_height = lerpf(_hop_height, 0.0, clampf(delta * 16.0, 0.0, 1.0))
		var breathe_y: float = sin(_visual_elapsed * 2.8) * 0.65 * tile_scale if freeze_remaining <= 0.0 else 0.0
		_sprite.position = _base_sprite_pos + Vector2(0.0, breathe_y - _hop_height)
		_sprite.rotation = lerpf(_sprite.rotation, 0.0, clampf(delta * 14.0, 0.0, 1.0))
		if _action_pop > 0.005:
			_sprite.scale = Vector2(
				_base_sprite_scale.x * (1.0 + _action_pop * 0.14),
				_base_sprite_scale.y * (1.0 - _action_pop * 0.10)
			)
		else:
			_sprite.scale = _base_sprite_scale

	# 更新冲刺幻影残像、阵亡接管聚焦提示与终极技光波
	if _takeover_highlight_remaining > 0.0:
		_takeover_highlight_remaining = maxf(_takeover_highlight_remaining - delta, 0.0)
	if _takeover_focus_elapsed < TAKEOVER_FOCUS_DURATION:
		_takeover_focus_elapsed = minf(_takeover_focus_elapsed + delta, TAKEOVER_FOCUS_DURATION)
	if _ultimate_ring_elapsed < 0.70:
		_ultimate_ring_elapsed += delta
	for g_idx: int in range(_dash_ghosts.size() - 1, -1, -1):
		var gh: Dictionary = _dash_ghosts[g_idx]
		gh["life"] = float(gh["life"]) + delta
		if float(gh["life"]) >= float(gh["max_life"]):
			_dash_ghosts.remove_at(g_idx)

	# 更新脚步尘烟/加速星屑
	for idx: int in range(_dust_puffs.size() - 1, -1, -1):
		var puff: Dictionary = _dust_puffs[idx]
		puff["life"] = float(puff["life"]) + delta
		if float(puff["life"]) >= float(puff["max_life"]):
			_dust_puffs.remove_at(idx)
			continue
		puff["world"] = (puff["world"] as Vector2) + (puff["vel"] as Vector2) * delta
	queue_redraw()
	if _prompt_overlay != null:
		_prompt_overlay.queue_redraw()


func _spawn_dash_ghost() -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	var tex: Texture2D = _sprite.sprite_frames.get_frame_texture(_sprite.animation, _sprite.frame)
	if tex == null:
		return
	if _dash_ghosts.size() >= 6:
		_dash_ghosts.pop_front()
	_dash_ghosts.append({
		"tex": tex,
		"world": global_position + _sprite.position,
		"scale": _sprite.scale,
		"flip_h": _sprite.flip_h,
		"life": 0.0,
		"max_life": 0.22,
	})


func _spawn_footstep_dust() -> void:
	if _dust_puffs.size() >= 12:
		_dust_puffs.pop_front()
	var back_dir: Vector2 = -Vector2(facing_direction).normalized()
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	var is_dashing: bool = dash_remaining > 0.0
	var on_ice: bool = _christmas_ref != null and _christmas_ref.is_ice_cell(grid_position)
	var is_boosted: bool = boost_remaining > 0.0 or is_dashing or on_ice
	var col: Color = _accent_color.lightened(0.32) if is_dashing else (Color(0.56, 0.90, 1.0, 0.88) if on_ice else (Color(1.0, 0.90, 0.42, 0.85) if boost_remaining > 0.0 else Color(0.95, 0.96, 0.90, 0.56)))
	if is_dashing:
		col.a = 0.85
	_dust_puffs.append({
		"world": global_position + Vector2(0.0, 14.0 * tile_scale) + back_dir * (6.0 * tile_scale),
		"vel": back_dir * (24.0 if is_dashing else (16.0 if is_boosted else 9.0)) + Vector2(0.0, -7.0),
		"life": 0.0,
		"max_life": 0.30 if is_boosted else 0.22,
		"r": (5.4 if is_dashing else (4.6 if is_boosted else 3.4)) * tile_scale,
		"color": col,
	})


func trigger_action_pop(strength: float = 0.85) -> void:
	_action_pop = maxf(_action_pop, clampf(strength, 0.0, 1.2))


func _draw() -> void:
	if not alive:
		return
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0

	# 0. 花园冲刺柔和半透明残影
	for gh: Dictionary in _dash_ghosts:
		var t: float = 1.0 - float(gh["life"]) / float(gh["max_life"])
		var tex: Texture2D = gh["tex"] as Texture2D
		if tex == null:
			continue
		var lp: Vector2 = to_local(gh["world"] as Vector2)
		var sc: Vector2 = gh["scale"] as Vector2
		var sx: float = -sc.x if bool(gh["flip_h"]) else sc.x
		var tint: Color = _accent_color.lightened(0.36)
		tint.a = t * 0.48
		draw_set_transform(lp, 0.0, Vector2(sx, sc.y))
		var t_sz: Vector2 = tex.get_size()
		draw_texture_rect(tex, Rect2(-t_sz * 0.5, t_sz), false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 1. 脚步轻盈尘烟 / 冲刺花瓣 / 加速金星拖尾
	for puff: Dictionary in _dust_puffs:
		var t: float = 1.0 - float(puff["life"]) / float(puff["max_life"])
		var local_p: Vector2 = to_local(puff["world"] as Vector2)
		var c: Color = puff["color"] as Color
		c.a *= t
		draw_circle(local_p, float(puff["r"]) * (0.55 + 0.65 * (1.0 - t)), c)

	# 1.5 磁吸祝福金色光环（盲盒触发全图磁吸时呈现）
	if magnet_remaining > 0.0:
		var mp: float = 0.5 + 0.5 * sin(_visual_elapsed * 6.5)
		var mr: float = (28.0 + 14.0 * (1.0 - mp)) * tile_scale
		draw_arc(Vector2(0.0, 8.0 * tile_scale), mr, 0.0, TAU, 28, Color(1.0, 0.86, 0.34, 0.55 * mp), 2.2, true)
		draw_arc(Vector2(0.0, 8.0 * tile_scale), mr * 0.68, _visual_elapsed * 3.0, _visual_elapsed * 3.0 + PI, 18, Color(1.0, 0.96, 0.72, 0.72), 1.8, true)

	# 1.6 终极技释放瞬间扩散光波 & 满能量流光星环提示
	if _ultimate_ring_elapsed < 0.65:
		var ut: float = _ultimate_ring_elapsed / 0.65
		var ur: float = lerpf(16.0, 88.0, 1.0 - pow(1.0 - ut, 2.0)) * tile_scale
		var ucol: Color = _accent_color.lightened(0.28)
		draw_arc(Vector2.ZERO, ur, 0.0, TAU, 32, Color(ucol.r, ucol.g, ucol.b, 0.88 * (1.0 - ut)), 4.0 * (1.0 - ut * 0.5), true)
		draw_circle(Vector2.ZERO, ur * 0.65, Color(1.0, 0.96, 0.72, 0.24 * (1.0 - ut)))
		if character_id == &"chinatsu":
			# 千夏「天使音浪炮」专属粉樱与薄荷双层音浪扩散环
			var c_fade: float = 1.0 - ut
			draw_arc(Vector2.ZERO, ur * 1.25, 0.0, TAU, 36, Color(0.98, 0.54, 0.72, 0.85 * c_fade), 3.4 * c_fade, true)
			draw_arc(Vector2.ZERO, ur * 0.88, 0.0, TAU, 32, Color(0.54, 0.92, 0.78, 0.82 * c_fade), 2.6 * c_fade, true)
		if character_id == &"doubao":
			# 豆包「元气连环阵」专属暖金星芒绽放环
			var s_fade: float = 1.0 - ut
			var spin_u: float = ut * PI * 1.4
			for si: int in range(6):
				var ang: float = spin_u + TAU * float(si) / 6.0
				var sp: Vector2 = Vector2(cos(ang), sin(ang)) * (ur * 0.88)
				var sr: float = (8.0 * s_fade + 2.0) * tile_scale
				var sc: Color = Color(1.0, 0.90, 0.28, 0.94 * s_fade) if si % 2 == 0 else Color(1.0, 0.66, 0.34, 0.90 * s_fade)
				draw_line(sp - Vector2(sr, 0.0), sp + Vector2(sr, 0.0), sc, 2.2, true)
				draw_line(sp - Vector2(0.0, sr), sp + Vector2(0.0, sr), sc, 2.2, true)
				draw_circle(sp, sr * 0.30, Color(1.0, 0.99, 0.88, 0.95 * s_fade))
	elif is_ultimate_ready():
		var up: float = 0.5 + 0.5 * sin(_visual_elapsed * 5.8)
		var ring_alpha: float = 0.78 if is_human_controlled else 0.58
		draw_arc(Vector2(0.0, 12.0 * tile_scale), (27.0 + 3.0 * up) * tile_scale, _visual_elapsed * 2.2, _visual_elapsed * 2.2 + PI * 1.4, 24, Color(1.0, 0.86, 0.28, ring_alpha), 2.2, true)

	# 1.7 落板求生随机接管队友时的金色聚焦双光环，让视线瞬间锁定新角色！
	if _takeover_highlight_remaining > 0.0:
		var tk_p: float = clampf(_takeover_highlight_remaining / 2.2, 0.0, 1.0)
		var pulse_r: float = (26.0 + sin(_visual_elapsed * 14.0) * 6.0) * tile_scale
		draw_arc(Vector2.ZERO, pulse_r, 0.0, TAU, 28, Color(1.0, 0.90, 0.26, 0.94 * tk_p), 3.4, true)
		draw_arc(Vector2.ZERO, pulse_r + 10.0 * tile_scale, -_visual_elapsed * 5.0, -_visual_elapsed * 5.0 + PI * 1.4, 22, Color(0.42, 0.98, 0.78, 0.88 * tk_p), 2.4, true)

	# 2. 随跳跃弹性缩放的脚底投影 + 柔和脚底定位光环（混战/16人局一眼锁定自己）
	var hop_shrink: float = clampf(1.0 - _hop_height * 0.04, 0.78, 1.0)
	draw_set_transform(Vector2(0.0, 18.0 * tile_scale), 0.0, Vector2(hop_shrink, 0.44 * hop_shrink))
	draw_circle(Vector2.ZERO, 17.5 * tile_scale, SHADOW_COLOR)
	var is_human: bool = is_human_controlled
	var ring_col := _accent_color.lightened(0.25)
	if is_human:
		var glow_pulse: float = 0.5 + 0.5 * sin(_visual_elapsed * 4.4)
		var focus_boost: float = 1.0
		if _takeover_focus_elapsed < TAKEOVER_FOCUS_DURATION:
			var ft: float = clampf(_takeover_focus_elapsed / TAKEOVER_FOCUS_DURATION, 0.0, 1.0)
			focus_boost = 1.0 + 0.52 * sin(ft * PI)
		# 柔和多层羽化脚底光晕：1P 暖金薄荷 / 2P 晴空樱粉，同屏双人与 16 人混战均一眼区分！
		var is_p2: bool = player_slot == 2
		var outer_glow: Color = Color(0.56, 0.88, 1.0, 0.18 + 0.06 * glow_pulse) if is_p2 else Color(1.0, 0.95, 0.66, 0.16 + 0.06 * glow_pulse)
		var inner_glow: Color = Color(1.0, 0.62, 0.84, 0.22 + 0.07 * glow_pulse) if is_p2 else Color(0.56, 1.0, 0.76, 0.22 + 0.07 * glow_pulse)
		var soft_ring: Color = Color(0.68, 0.92, 1.0, 0.48 + 0.16 * glow_pulse) if is_p2 else Color(1.0, 0.96, 0.64, 0.42 + 0.16 * glow_pulse)
		var core_ring: Color = Color(0.28, 0.76, 1.0, 0.95) if is_p2 else Color(0.52, 1.0, 0.72, 0.94)
		var arc_a: Color = Color(1.0, 0.62, 0.84, 0.90) if is_p2 else Color(1.0, 0.96, 0.56, 0.88)
		var arc_b: Color = Color(0.72, 0.96, 1.0, 0.84) if is_p2 else Color(1.0, 0.98, 0.74, 0.78)
		draw_circle(Vector2.ZERO, (31.0 * focus_boost) * tile_scale, outer_glow)
		draw_circle(Vector2.ZERO, (24.5 * focus_boost) * tile_scale, inner_glow)
		draw_arc(Vector2.ZERO, (25.5 * focus_boost) * tile_scale, 0.0, TAU, 28, soft_ring, 3.6, true)
		draw_arc(Vector2.ZERO, (22.0 * focus_boost) * tile_scale, 0.0, TAU, 28, core_ring, 2.8, true)
		# 双对称柔光流转弧段
		var rot_a: float = _visual_elapsed * (2.5 if not is_p2 else -2.5)
		draw_arc(Vector2.ZERO, (26.6 * focus_boost) * tile_scale, rot_a, rot_a + PI * 0.72, 18, arc_a, 2.2, true)
		draw_arc(Vector2.ZERO, (26.6 * focus_boost) * tile_scale, rot_a + PI, rot_a + PI * 1.72, 18, arc_b, 2.0, true)
	elif sky_drop_mode and is_allied_to_player:
		# 同阵营存活队友：清亮薄荷金环，一眼识别备选接管队友
		draw_arc(Vector2.ZERO, 19.5 * tile_scale, 0.0, TAU, 20, Color(0.38, 0.90, 0.82, 0.76), 2.2, true)
	else:
		draw_arc(Vector2.ZERO, 19.0 * tile_scale, 0.0, TAU, 20, Color(ring_col.r, ring_col.g, ring_col.b, 0.42), 1.8, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. 落板求生 16 人阵营头顶清晰身份标识（同阵营「友」在此绘制；当前操控「▼ 你」置于高层 PromptOverlay 防遮挡）
	if sky_drop_mode and not is_human and is_allied_to_player:
		var ally_pos := Vector2(0.0, -30.0 * tile_scale - _hop_height)
		var apill := Rect2(ally_pos - Vector2(11.0, 8.0), Vector2(22.0, 14.0))
		draw_rect(apill, Color(0.16, 0.64, 0.56, 0.86), true)
		draw_rect(apill, Color(0.86, 0.99, 0.94, 0.92), false, 1.2)
		draw_string(FONT_BOLD, Vector2(apill.position.x, apill.position.y + 10.6), "友", HORIZONTAL_ALIGNMENT_CENTER, apill.size.x, 9, Color(1.0, 1.0, 1.0, 0.98))


func is_takeover_focus_active() -> bool:
	return _takeover_focus_elapsed < TAKEOVER_FOCUS_DURATION


func get_overhead_prompt_flags() -> Dictionary:
	if not alive or not is_human_controlled or sky_drop_mode:
		return {"ult": false, "remote": false}
	var show_ult: bool = is_ultimate_ready()
	var show_remote: bool = remote_charges > 0 and _tokens != null and _tokens.get_active_token_count(self) > 0
	return {"ult": show_ult, "remote": show_remote}


func _draw_prompt_overlay() -> void:
	if _prompt_overlay == null or not alive or not is_human_controlled:
		return
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0

	# 1. 落板求生接管瞬间 0.8s 放大脉冲 + 收缩聚焦光环（置于高层避免被人群遮挡）
	if _takeover_focus_elapsed < TAKEOVER_FOCUS_DURATION:
		var ft: float = clampf(_takeover_focus_elapsed / TAKEOVER_FOCUS_DURATION, 0.0, 1.0)
		var ease_out: float = 1.0 - pow(1.0 - ft, 2.4)
		var expand_r: float = lerpf(22.0, 88.0, ease_out) * tile_scale
		var converge_r: float = lerpf(78.0, 24.0, ease_out) * tile_scale
		var wave_alpha: float = (1.0 - ft) * 0.94
		var lock_alpha: float = sin(ft * PI) * 0.95
		# 柔和暖金聚焦聚光柔底
		_prompt_overlay.draw_circle(Vector2.ZERO, converge_r * 0.82, Color(1.0, 0.95, 0.54, 0.18 * sin(ft * PI)))
		# 外扩脉冲大光环
		_prompt_overlay.draw_arc(Vector2.ZERO, expand_r, 0.0, TAU, 36, Color(1.0, 0.92, 0.34, wave_alpha), lerpf(5.2, 1.8, ft), true)
		_prompt_overlay.draw_arc(Vector2.ZERO, expand_r * 0.78, 0.0, TAU, 32, Color(0.46, 1.0, 0.78, wave_alpha * 0.76), 2.4, true)
		# 向角色收缩锁定的聚焦星环 + 四向瞄准刻度
		_prompt_overlay.draw_arc(Vector2.ZERO, converge_r, 0.0, TAU, 32, Color(1.0, 0.98, 0.72, lock_alpha), 3.0, true)
		var spin: float = ft * PI * 0.85
		for k: int in range(4):
			var ang: float = spin + float(k) * (PI * 0.5)
			var dir_v := Vector2(cos(ang), sin(ang))
			_prompt_overlay.draw_line(
				dir_v * (converge_r - 7.0 * tile_scale),
				dir_v * (converge_r + 8.0 * tile_scale),
				Color(1.0, 0.90, 0.26, lock_alpha),
				2.6,
				true
			)

	# 1.5 落板求生当前操控「▼ 你 / 1P / 2P」标签置于聚焦环上方，接管瞬间同样清晰锐利
	if sky_drop_mode:
		var sky_bob: float = sin(_visual_elapsed * 6.5) * 2.2 * tile_scale
		var tag_pos := Vector2(0.0, -40.0 * tile_scale - _hop_height + sky_bob)
		var is_p2_sky: bool = player_slot == 2
		var tag_txt: String = ("2P" if is_p2_sky else "1P") if two_player_input_split else "你"
		var pill_fill: Color = Color(0.28, 0.74, 0.98, 0.98) if is_p2_sky else Color(1.0, 0.88, 0.24, 0.98)
		var pill_edge: Color = Color(0.08, 0.30, 0.56, 0.96) if is_p2_sky else Color(0.56, 0.30, 0.04, 0.95)
		var pill_txt_col: Color = Color(1.0, 0.99, 0.96, 1.0) if is_p2_sky else Color(0.24, 0.12, 0.02, 1.0)
		var pill := Rect2(tag_pos - Vector2(18.0, 9.5), Vector2(36.0, 18.0))
		_prompt_overlay.draw_rect(pill.grow(1.2), Color(0.18, 0.12, 0.04, 0.45), true)
		_prompt_overlay.draw_rect(pill, pill_fill, true)
		_prompt_overlay.draw_rect(pill, pill_edge, false, 1.5)
		var tri := PackedVector2Array([
			Vector2(tag_pos.x - 4.5, pill.end.y),
			Vector2(tag_pos.x + 4.5, pill.end.y),
			Vector2(tag_pos.x, pill.end.y + 5.0),
		])
		_prompt_overlay.draw_colored_polygon(tri, pill_fill)
		_prompt_overlay.draw_string(FONT_BOLD, Vector2(pill.position.x, pill.position.y + 13.4), tag_txt, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 12, pill_txt_col)
	elif two_player_input_split:
		# 双人同屏常规/Boss 战：在脚底下方附着清晰 1P / 2P 微标签，零遮挡且不与头顶提示冲突
		var is_p2_tag: bool = player_slot == 2
		var p_rect := Rect2(Vector2(-13.0, 22.0 * tile_scale), Vector2(26.0, 14.0))
		var p_bg: Color = Color(0.18, 0.58, 0.92, 0.94) if is_p2_tag else Color(0.22, 0.66, 0.38, 0.94)
		var p_edge: Color = Color(0.84, 0.96, 1.0, 0.96) if is_p2_tag else Color(0.96, 1.0, 0.84, 0.96)
		_prompt_overlay.draw_rect(p_rect, p_bg, true)
		_prompt_overlay.draw_rect(p_rect, p_edge, false, 1.2)
		_prompt_overlay.draw_string(FONT_BOLD, Vector2(p_rect.position.x, p_rect.position.y + 11.2), "2P" if is_p2_tag else "1P", HORIZONTAL_ALIGNMENT_CENTER, p_rect.size.x, 10, Color(1.0, 0.99, 0.95, 1.0))

	# 2. 局内头顶微提示：大招满 100% 脉冲 [E]/[O] / 持有遥控器且场上有弹提示 [Q]/[P]
	var flags: Dictionary = get_overhead_prompt_flags()
	var show_ult: bool = bool(flags.get("ult", false))
	var show_remote: bool = bool(flags.get("remote", false))
	if not show_ult and not show_remote:
		return

	var ult_key: String = "O" if player_slot == 2 else "E"
	var rem_key: String = "P" if player_slot == 2 else "Q"
	var pulse: float = 0.5 + 0.5 * sin(_visual_elapsed * 6.8)
	var bob: float = sin(_visual_elapsed * 5.2) * 2.2 * tile_scale
	var base_y: float = -48.0 * tile_scale - _hop_height
	if show_ult and show_remote:
		_draw_key_prompt_badge(
			Vector2(-32.0, base_y + bob),
			ult_key,
			"大招",
			Color(1.0, 0.78, 0.16, 0.96),
			Color(0.54, 0.28, 0.04, 0.96),
			Color(1.0, 0.92, 0.42, 0.42),
			pulse
		)
		_draw_key_prompt_badge(
			Vector2(32.0, base_y - bob * 0.7),
			rem_key,
			"引爆",
			Color(0.95, 0.34, 0.30, 0.96),
			Color(0.48, 0.10, 0.10, 0.96),
			Color(1.0, 0.56, 0.48, 0.42),
			1.0 - pulse * 0.65
		)
	elif show_ult:
		_draw_key_prompt_badge(
			Vector2(0.0, base_y + bob),
			ult_key,
			"大招",
			Color(1.0, 0.78, 0.16, 0.96),
			Color(0.54, 0.28, 0.04, 0.96),
			Color(1.0, 0.92, 0.42, 0.46),
			pulse
		)
	else:
		_draw_key_prompt_badge(
			Vector2(0.0, base_y + bob),
			rem_key,
			"引爆",
			Color(0.95, 0.34, 0.30, 0.96),
			Color(0.48, 0.10, 0.10, 0.96),
			Color(1.0, 0.56, 0.48, 0.46),
			pulse
		)


func _draw_key_prompt_badge(
	center: Vector2,
	key_text: String,
	label_text: String,
	fill_col: Color,
	border_col: Color,
	glow_col: Color,
	pulse: float
) -> void:
	var scale_bump: float = 1.0 + 0.06 * pulse
	var w: float = 52.0 * scale_bump
	var h: float = 21.0 * scale_bump
	var rect := Rect2(center - Vector2(w * 0.5, h * 0.5), Vector2(w, h))
	# 外围呼吸光晕
	var aura := glow_col
	aura.a *= (0.55 + 0.45 * pulse)
	_prompt_overlay.draw_rect(rect.grow(2.2 + 1.8 * pulse), aura, true)
	# 柔和投影
	_prompt_overlay.draw_rect(Rect2(rect.position + Vector2(0.0, 1.8), rect.size), Color(0.14, 0.10, 0.06, 0.36), true)
	# 主胶囊底板 + 描边
	_prompt_overlay.draw_rect(rect, fill_col, true)
	_prompt_overlay.draw_rect(rect, border_col, false, 1.6)
	# 底部指向角色的小三角
	var tri := PackedVector2Array([
		Vector2(center.x - 4.0, rect.end.y),
		Vector2(center.x + 4.0, rect.end.y),
		Vector2(center.x, rect.end.y + 4.5),
	])
	_prompt_overlay.draw_colored_polygon(tri, fill_col)
	# 左侧键帽小方块（[E] / [Q]）
	var key_sz: float = h - 4.0
	var key_rect := Rect2(rect.position + Vector2(2.5, 2.0), Vector2(key_sz, key_sz))
	_prompt_overlay.draw_rect(key_rect, Color(1.0, 0.99, 0.94, 0.98), true)
	_prompt_overlay.draw_rect(key_rect, border_col, false, 1.1)
	_prompt_overlay.draw_string(
		FONT_BOLD,
		Vector2(key_rect.position.x, key_rect.position.y + key_sz * 0.78),
		key_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		key_rect.size.x,
		11,
		border_col
	)
	# 右侧动作短字（「大招」 / 「引爆」）
	var txt_x: float = key_rect.end.x + 1.0
	var txt_w: float = rect.end.x - txt_x - 1.5
	var txt_col: Color = Color(0.24, 0.12, 0.02, 1.0) if (key_text == "E" or key_text == "O") else Color(1.0, 0.98, 0.94, 1.0)
	_prompt_overlay.draw_string(
		FONT_BOLD,
		Vector2(txt_x, rect.position.y + h * 0.74),
		label_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		txt_w,
		10,
		txt_col
	)


func apply_character(id: StringName) -> bool:
	var valid: bool = CharacterCatalog.is_valid(id)
	character_id = id if valid else CharacterCatalog.DEFAULT_ID
	_character_applied = true
	var info: Dictionary = CharacterCatalog.get_info(character_id)
	var accent_val: Variant = info.get("accent_color")
	if accent_val is Color:
		_accent_color = accent_val as Color
	_apply_character_talent()
	if _sprite == null:
		return valid

	var frames: SpriteFrames = CharacterCatalog.build_sprite_frames(character_id)
	if frames.get_frame_count(&"idle_down") <= 0:
		push_error("Player: character '%s' has no idle frames, keeping current frames." % character_id)
		return valid
	_sprite.sprite_frames = frames
	_play_idle_animation()
	return valid


func _apply_character_talent() -> void:
	token_capacity = Constants.INITIAL_TOKEN_CAPACITY
	blast_range = Constants.INITIAL_BLAST_RANGE
	move_speed = Constants.INITIAL_MOVE_SPEED
	can_kick = false
	has_shield = false
	laser_charges = 0
	freeze_charges = 0
	fireball_charges = 0
	match character_id:
		&"claude":
			has_shield = true
		&"gpt":
			blast_range = mini(
				Constants.INITIAL_BLAST_RANGE + Constants.TALENT_GPT_RANGE_BONUS,
				Constants.MAX_BLAST_RANGE
			)
		&"grok":
			can_kick = true
		&"deepseek":
			move_speed = minf(
				Constants.INITIAL_MOVE_SPEED + Constants.TALENT_DEEPSEEK_SPEED_BONUS,
				Constants.MAX_MOVE_SPEED
			)
		&"doubao":
			token_capacity = mini(
				Constants.INITIAL_TOKEN_CAPACITY + Constants.TALENT_DOUBAO_CAPACITY_BONUS,
				Constants.MAX_TOKEN_CAPACITY
			)
		&"chinatsu":
			move_speed = minf(
				Constants.INITIAL_MOVE_SPEED + Constants.TALENT_CHINATSU_SPEED_BONUS,
				Constants.MAX_MOVE_SPEED
			)
			fireball_charges = Constants.TALENT_CHINATSU_FIREBALL_AMMO
	_sync_shield_visual()


func setup(board: Board, tokens: TokenSystem) -> void:
	_board = board
	_tokens = tokens
	if not Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.connect(_on_explosion_resolved)


func apply_speed_boost(duration: float) -> void:
	if duration <= 0.0:
		return
	boost_remaining = maxf(boost_remaining, duration)


func apply_magnet(duration: float) -> void:
	if duration <= 0.0:
		return
	magnet_remaining = maxf(magnet_remaining, duration)


func add_ultimate_charge(amount: float) -> void:
	if amount <= 0.0 or not alive:
		return
	var was_ready: bool = is_ultimate_ready()
	ultimate_charge = minf(ultimate_charge + amount, Constants.ULTIMATE_MAX_CHARGE)
	if not was_ready and is_ultimate_ready() and is_human_controlled:
		Audio.play_sfx(&"ui_confirm")
		var key_lbl: String = "O" if player_slot == 2 else "E"
		Events.floating_text_requested.emit(global_position + Vector2(0.0, -24.0), "★ 终极技就绪 [%s]!" % key_lbl, Color(1.0, 0.86, 0.26))


func is_ultimate_ready() -> bool:
	return ultimate_charge >= Constants.ULTIMATE_MAX_CHARGE - 0.01


func get_ultimate_ratio() -> float:
	return clampf(ultimate_charge / maxf(Constants.ULTIMATE_MAX_CHARGE, 1.0), 0.0, 1.0)


func try_remote_detonate() -> bool:
	if not alive or not controls_enabled or freeze_remaining > 0.0 or remote_charges <= 0 or _tokens == null:
		return false
	var count: int = _tokens.detonate_owner_tokens(self)
	if count <= 0:
		return false
	remote_charges = maxi(remote_charges - 1, 0)
	trigger_action_pop(0.85)
	Events.floating_text_requested.emit(global_position + Vector2(0.0, -18.0), "⚡ 遥控引爆 ×%d!" % count, Color(1.0, 0.44, 0.36))
	return true


func try_cast_ultimate() -> bool:
	if not alive or not controls_enabled or not is_ultimate_ready() or _board == null or _board.grid == null or _tokens == null:
		return false
	# Claude 星芒领域可在被冰冻时瞬间净化脱困！
	if freeze_remaining > 0.0 and character_id != &"claude":
		return false

	var info: Dictionary = CharacterCatalog.get_info(character_id)
	var ult_name: String = String(info.get("ultimate_name", "花园终极技"))
	ultimate_charge = 0.0
	_ultimate_ring_elapsed = 0.0
	trigger_action_pop(1.15)

	match character_id:
		&"gpt":
			_tokens.fire_cross_fireballs(self, global_position)
		&"claude":
			freeze_remaining = 0.0
			has_shield = true
			_sync_shield_visual()
			apply_speed_boost(3.2)
			_tokens.repel_nearby_tokens(self, grid_position, 2)
			Audio.play_sfx(&"shield_block")
		&"grok":
			var mega_tok: Token = _tokens.spawn_ultimate_mega_token(self, grid_position, facing_direction)
			if mega_tok == null:
				for alt_dir: Vector2i in [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]:
					if alt_dir == facing_direction:
						continue
					mega_tok = _tokens.spawn_ultimate_mega_token(self, grid_position, alt_dir)
					if mega_tok != null:
						facing_direction = alt_dir
						break
			if mega_tok == null:
				ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
				_ultimate_ring_elapsed = 99.0
				return false
		&"deepseek":
			var origin_cell: Vector2i = grid_position
			var dir: Vector2i = facing_direction if facing_direction != Vector2i.ZERO else Vector2i.DOWN
			var dest: Vector2i = origin_cell
			for step: int in range(1, 4):
				var candidate: Vector2i = origin_cell + dir * step
				if _board.grid.is_inside(candidate) and _board.grid.is_walkable(candidate) and not _tokens.has_token(candidate):
					dest = candidate
			if dest != origin_cell:
				_spawn_dash_ghost()
				teleport_to(dest)
				_tokens.spawn_short_fuse_token(self, origin_cell, blast_range, 1.1)
			else:
				_tokens.spawn_short_fuse_token(self, origin_cell, blast_range, 1.1)
			dash_cooldown_remaining = 0.0
			invincible_remaining = maxf(invincible_remaining, 0.25)
			apply_speed_boost(2.2)
			Audio.play_sfx(&"portal")
		&"doubao":
			var placed_cells: Array[Vector2i] = []
			var lead_dir: Vector2i = facing_direction if facing_direction != Vector2i.ZERO else Vector2i.DOWN
			var perp_a := Vector2i(-lead_dir.y, lead_dir.x)
			var perp_b := Vector2i(lead_dir.y, -lead_dir.x)
			# 前方三叉进攻阵型：优先铺在朝向前方与斜前两翼（保留身后退路防自困！），紧邻 Boss 时优先贴边三连炸！
			var offsets: Array[Vector2i] = [
				lead_dir,
				lead_dir + perp_a,
				lead_dir + perp_b,
				lead_dir * 2,
				perp_a,
				perp_b,
				Vector2i.ZERO,
				-lead_dir,
			]
			var cluster_range: int = mini(
				blast_range + Constants.ULTIMATE_DOUBAO_RANGE_BONUS,
				Constants.MAX_BLAST_RANGE
			)
			# 若正前方即为 Boss 本体（3×3 地标硬墙），优先将 3 颗增幅金弹铺在脚下及紧贴 Boss 边缘的攻击位！
			var facing_boss: bool = _board.grid.landmark_cells.has(grid_position + lead_dir) and co_op_ally_team
			if facing_boss:
				offsets = [
					Vector2i.ZERO,
					perp_a,
					perp_b,
					perp_a * 2,
					perp_b * 2,
					-lead_dir + perp_a,
					-lead_dir + perp_b,
					-lead_dir,
				]
			for off: Vector2i in offsets:
				if placed_cells.size() >= Constants.ULTIMATE_DOUBAO_BOMB_COUNT:
					break
				var cand: Vector2i = grid_position + off
				if not _board.grid.is_inside(cand) or not _board.grid.is_walkable(cand):
					continue
				if _tokens.has_token(cand) or placed_cells.has(cand):
					continue
				if _tokens.spawn_short_fuse_token(self, cand, cluster_range, Constants.ULTIMATE_DOUBAO_FUSE_SECONDS, true) != null:
					placed_cells.append(cand)
			if placed_cells.is_empty():
				ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
				_ultimate_ring_elapsed = 99.0
				return false
			dash_cooldown_remaining = 0.0
			invincible_remaining = maxf(invincible_remaining, Constants.ULTIMATE_DOUBAO_INVINCIBLE_SECONDS)
			apply_speed_boost(Constants.ULTIMATE_DOUBAO_SPEED_DURATION)
			Audio.play_sfx(&"fuse_merge")
			Audio.play_sfx(&"boost")
		&"chinatsu":
			var sonic_dir: Vector2i = facing_direction if facing_direction != Vector2i.ZERO else Vector2i.DOWN
			_tokens.fire_laser(self, grid_position, sonic_dir)
			_tokens.repel_nearby_tokens(self, grid_position, Constants.ULTIMATE_CHINATSU_REPEL_RADIUS)
			invincible_remaining = maxf(invincible_remaining, Constants.ULTIMATE_CHINATSU_INVINCIBLE_SECONDS)
			apply_speed_boost(Constants.ULTIMATE_CHINATSU_SPEED_SECONDS)
		_:
			_tokens.fire_cross_fireballs(self, global_position)

	Events.floating_text_requested.emit(
		global_position + Vector2(0.0, -28.0),
		"★ %s!" % ult_name,
		_accent_color.lightened(0.28)
	)
	_tokens.ultimate_cast.emit(self)
	return true


func set_human_controlled(enabled: bool, with_takeover_fx: bool = false) -> void:
	is_human_controlled = enabled
	if enabled:
		set_physics_process(true)
		grid_step_active = false
		velocity = Vector2.ZERO
		z_index = 6
		if alive:
			controls_enabled = true
		if with_takeover_fx:
			_takeover_highlight_remaining = 2.2
			_takeover_focus_elapsed = 0.0
			invincible_remaining = maxf(invincible_remaining, Constants.SKY_DROP_TAKEOVER_GRACE_SECONDS)
			trigger_action_pop(1.15)
	else:
		z_index = 3
		_takeover_focus_elapsed = 99.0
	queue_redraw()
	if _prompt_overlay != null:
		_prompt_overlay.queue_redraw()


func set_sky_drop_system_ref(sky_drop: SkyDropSystem) -> void:
	_sky_drop_ref = sky_drop


func _act(base_action: StringName) -> StringName:
	if player_slot == 2:
		match base_action:
			&"move_left": return &"p2_move_left"
			&"move_right": return &"p2_move_right"
			&"move_up": return &"p2_move_up"
			&"move_down": return &"p2_move_down"
			&"place_token": return &"p2_place_token"
			&"dash": return &"p2_dash"
			&"ultimate": return &"p2_ultimate"
			&"remote_detonate": return &"p2_remote_detonate"
	elif two_player_input_split:
		match base_action:
			&"move_left": return &"p1_move_left"
			&"move_right": return &"p1_move_right"
			&"move_up": return &"p1_move_up"
			&"move_down": return &"p1_move_down"
	return base_action


func configure_player_slot(slot: int, split_two_player: bool) -> void:
	player_slot = slot
	two_player_input_split = split_two_player
	queue_redraw()
	if _prompt_overlay != null:
		_prompt_overlay.queue_redraw()


func get_sky_jump_preview_direction() -> Vector2i:
	if is_human_controlled:
		var input_vec: Vector2 = Input.get_vector(_act(&"move_left"), _act(&"move_right"), _act(&"move_up"), _act(&"move_down"))
		var d: Vector2i = _resolve_bnb_direction(input_vec)
		if d != Vector2i.ZERO:
			return d
	return facing_direction if facing_direction != Vector2i.ZERO else Vector2i.DOWN


func launch_spring_jump(target_cell: Vector2i, dir: Vector2i, duration: float = Constants.SPRING_PAD_JUMP_DURATION_SECONDS) -> bool:
	if not alive or not controls_enabled or jump_active or _board == null or _board.grid == null:
		return false
	if not _board.grid.is_walkable(target_cell):
		return false
	if dir != Vector2i.ZERO:
		facing_direction = dir
	jump_active = true
	jump_elapsed = 0.0
	jump_duration = maxf(duration, 0.10)
	jump_start_pos = global_position
	jump_end_pos = _board.grid_to_global(target_cell)
	jump_target_cell = target_cell
	grid_step_active = false
	step_target_cell = target_cell
	_step_start_cell = target_cell
	dash_remaining = 0.0
	velocity = Vector2.ZERO
	invincible_remaining = maxf(invincible_remaining, Constants.SPRING_PAD_AIR_INVINCIBILITY_SECONDS)
	_dash_ghost_timer = 0.0
	_spawn_dash_ghost()
	_spawn_footstep_dust()
	trigger_action_pop(1.0)
	return true


func try_sky_jump(preferred_dir: Vector2i = Vector2i.ZERO) -> bool:
	if not alive or not controls_enabled or freeze_remaining > 0.0:
		return false
	if jump_active or jump_cooldown_remaining > 0.0:
		return false
	if _board == null or _board.grid == null or _sky_drop_ref == null:
		return false
	var dir: Vector2i = preferred_dir if preferred_dir != Vector2i.ZERO else facing_direction
	if dir == Vector2i.ZERO:
		dir = Vector2i.DOWN
	facing_direction = dir
	var target_cell: Vector2i = _sky_drop_ref.find_jump_target(grid_position, dir)
	if target_cell == Vector2i(-1, -1):
		return false
	jump_active = true
	jump_elapsed = 0.0
	jump_duration = Constants.SKY_DROP_JUMP_DURATION_SECONDS
	jump_start_pos = global_position
	jump_end_pos = _board.grid_to_global(target_cell)
	jump_target_cell = target_cell
	jump_cooldown_remaining = Constants.SKY_DROP_JUMP_COOLDOWN_SECONDS
	grid_step_active = false
	dash_remaining = 0.0
	_dash_ghost_timer = 0.0
	_spawn_dash_ghost()
	_spawn_footstep_dust()
	trigger_action_pop(0.85)
	Audio.play_sfx(&"boost")
	return true


func _update_sky_jump(delta: float) -> void:
	jump_elapsed += delta
	var p: float = clampf(jump_elapsed / maxf(jump_duration, 0.01), 0.0, 1.0)
	var flight_t: float = lerpf(p, 1.0 - pow(1.0 - p, 2.0), 0.35)
	global_position = jump_start_pos.lerp(jump_end_pos, flight_t)
	sync_grid_position()
	_dash_ghost_timer += delta
	if _dash_ghost_timer >= 0.055:
		_dash_ghost_timer = 0.0
		_spawn_dash_ghost()
	if p >= 1.0:
		jump_active = false
		if not sky_drop_mode and _board != null and _board.grid != null and not _board.grid.is_walkable(jump_target_cell):
			var safe_land: Vector2i = find_nearest_walkable_cell(jump_target_cell)
			if safe_land.x >= 0:
				jump_target_cell = safe_land
				jump_end_pos = _board.grid_to_global(safe_land)
		global_position = jump_end_pos
		grid_position = jump_target_cell
		_step_start_cell = jump_target_cell
		step_target_cell = jump_target_cell
		_prev_visual_pos = global_position
		_sync_depth_order()
		trigger_action_pop(0.95)
		_spawn_footstep_dust()
		_on_jump_landed()
		if _sky_drop_ref != null:
			_sky_drop_ref.on_actor_jump_landed(self, jump_target_cell)


func _on_jump_landed() -> void:
	pass


func _on_teleported() -> void:
	pass


func get_step_start_cell() -> Vector2i:
	return _step_start_cell


func find_nearest_walkable_cell(origin: Vector2i) -> Vector2i:
	if _board == null or _board.grid == null:
		return Vector2i(-1, -1)
	var board_center: Vector2 = Vector2(_board.grid.size) * 0.5
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var cand := Vector2i(x, y)
			if not _board.grid.is_walkable(cand):
				continue
			var open_nb: int = 0
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if _board.grid.is_walkable(cand + d):
					open_nb += 1
			var token_pen: float = 5.0 if (_tokens != null and _tokens.has_token(cand)) else 0.0
			var pocket_pen: float = 12.0 if open_nb == 0 else 0.0
			var score: float = Vector2(cand - origin).length() * 2.2 + Vector2(cand).distance_to(board_center) * 0.5 + token_pen + pocket_pen
			if score < best_score:
				best_score = score
				best_cell = cand
	return best_cell


func set_sky_drop_mode(enabled: bool) -> void:
	sky_drop_mode = enabled
	if enabled:
		has_shield = false
		can_kick = false
		laser_charges = 0
		freeze_charges = 0
		fireball_charges = 0
		remote_charges = 0
		ultimate_charge = 0.0
		move_speed = Constants.INITIAL_MOVE_SPEED + 14.0
		if not _sky_drop_scaled:
			_sky_drop_scaled = true
			_base_sprite_scale *= 0.84
			if _sprite != null:
				_sprite.scale = _base_sprite_scale
		_sync_shield_visual()


func try_dash(preferred_dir: Vector2i = Vector2i.ZERO) -> bool:
	if not alive or not controls_enabled or freeze_remaining > 0.0:
		return false
	if dash_cooldown_remaining > 0.0 or dash_remaining > 0.0:
		return false
	if _board == null or _board.grid == null:
		return false
	var dir: Vector2i = preferred_dir if preferred_dir != Vector2i.ZERO else facing_direction
	if dir == Vector2i.ZERO:
		dir = Vector2i.DOWN
	facing_direction = dir
	dash_direction = dir
	dash_remaining = Constants.DASH_DURATION_SECONDS
	dash_cooldown_remaining = Constants.SKY_DROP_DASH_COOLDOWN_SECONDS if sky_drop_mode else Constants.DASH_COOLDOWN_SECONDS
	invincible_remaining = maxf(invincible_remaining, Constants.DASH_DODGE_GRACE_SECONDS)
	_dash_ghost_timer = 0.0
	_spawn_dash_ghost()
	_spawn_footstep_dust()
	trigger_action_pop(0.75)
	Audio.play_sfx(&"boost")
	return true


func set_christmas_town_system_ref(christmas_sys: ChristmasTownSystem) -> void:
	_christmas_ref = christmas_sys


func get_current_speed() -> float:
	var base: float = maxf(move_speed, Constants.BOOST_PAD_SPEED) if boost_remaining > 0.0 else move_speed
	var ice_scale: float = Constants.CHRISTMAS_ICE_SPEED_MULTIPLIER if (_christmas_ref != null and _christmas_ref.is_ice_cell(grid_position)) else 1.0
	return base * event_speed_scale * ice_scale


func update_boost(delta: float) -> void:
	boost_remaining = maxf(boost_remaining - delta, 0.0)


func is_grid_moving() -> bool:
	return grid_step_active


func teleport_to(cell: Vector2i) -> void:
	if _board == null or _board.grid == null or not _board.grid.is_walkable(cell):
		push_error("Cannot teleport player to invalid cell %s." % cell)
		return

	jump_active = false
	dash_remaining = 0.0
	grid_step_active = false
	step_target_cell = cell
	_step_start_cell = cell
	global_position = _board.grid_to_global(cell)
	_prev_visual_pos = global_position
	grid_position = cell
	velocity = Vector2.ZERO
	_sync_depth_order()
	_on_teleported()


func sync_grid_position() -> void:
	if _board == null or _board.grid == null:
		return
	grid_position = _board.global_to_grid(global_position)
	_sync_depth_order()


func set_pending_attacker(attacker: Node2D, via_ghost: bool = false) -> void:
	_pending_attacker = attacker
	_pending_attack_was_ghost = via_ghost


func equip_weapon(pickup_type: int) -> void:
	laser_charges = 0
	freeze_charges = 0
	fireball_charges = 0
	match pickup_type:
		Pickup.Type.LASER:
			laser_charges = Constants.LASER_MAX_CHARGES
		Pickup.Type.FREEZE:
			freeze_charges = Constants.FREEZE_MAX_CHARGES
		Pickup.Type.FIREBALL:
			fireball_charges = Constants.FIREBALL_MAX_CHARGES


func apply_freeze(duration: float) -> void:
	if not alive or duration <= 0.0:
		return
	freeze_remaining = maxf(freeze_remaining, duration)
	_sync_shield_visual()
	Events.floating_text_requested.emit(global_position, "冰冻!", Color(0.56, 0.90, 1.0))


func _restore_living_visuals() -> void:
	if _elimination_tween != null and _elimination_tween.is_running():
		_elimination_tween.kill()
	_elimination_tween = null
	freeze_remaining = 0.0
	dash_remaining = 0.0
	dash_cooldown_remaining = 0.0
	magnet_remaining = 0.0
	_action_pop = 0.0
	_hop_height = 0.0
	_dust_puffs.clear()
	_dash_ghosts.clear()
	visible = true
	modulate = Color.WHITE
	scale = Vector2.ONE
	if _sprite != null:
		_sprite.scale = _base_sprite_scale
		_sprite.position = _base_sprite_pos
		_sprite.rotation = 0.0
		_sprite.modulate = Color.WHITE


func revive_from_ghost(cell: Vector2i) -> void:
	is_ghost = false
	alive = true
	health = 1
	has_shield = false
	invincible_remaining = Constants.GHOST_REVIVE_INVINCIBILITY_SECONDS
	controls_enabled = true
	_restore_living_visuals()
	collision_layer = _default_collision_layer if _default_collision_layer != 0 else 2
	collision_mask = _default_collision_mask if _default_collision_mask != 0 else 5
	teleport_to(cell)
	_sync_shield_visual()
	_play_idle_animation()
	queue_redraw()
	Audio.play_sfx(&"ghost_revive")
	Events.floating_text_requested.emit(global_position, "幽灵复仇复活!", Color(0.74, 0.86, 1.0))


func configure_max_health(new_max: int) -> void:
	max_health = maxi(new_max, 1)
	health = mini(health, max_health)


func respawn_in_gold_rush(cell: Vector2i) -> void:
	is_ghost = false
	alive = true
	health = max_health
	has_shield = character_id == &"claude"
	invincible_remaining = Constants.GOLD_RUSH_RESPAWN_INVINCIBILITY_SECONDS
	controls_enabled = true
	_restore_living_visuals()
	collision_layer = _default_collision_layer if _default_collision_layer != 0 else 2
	collision_mask = _default_collision_mask if _default_collision_mask != 0 else 5
	teleport_to(cell)
	_sync_shield_visual()
	_play_idle_animation()
	queue_redraw()
	Audio.play_sfx(&"ghost_revive")
	Events.floating_text_requested.emit(global_position, "出生地复活!", Color(1.0, 0.88, 0.36))


func revive_at(cell: Vector2i, restored_hp: int = 2, inv_seconds: float = 2.0) -> void:
	is_ghost = false
	alive = true
	health = clampi(restored_hp, 1, max_health)
	has_shield = character_id == &"claude"
	invincible_remaining = inv_seconds
	controls_enabled = true
	_restore_living_visuals()
	collision_layer = _default_collision_layer if _default_collision_layer != 0 else 2
	collision_mask = _default_collision_mask if _default_collision_mask != 0 else 5
	teleport_to(cell)
	_sync_shield_visual()
	_play_idle_animation()
	queue_redraw()
	if _prompt_overlay != null:
		_prompt_overlay.queue_redraw()


func take_damage() -> bool:
	if not alive or not controls_enabled or invincible_remaining > 0.0:
		_pending_attacker = null
		_pending_attack_was_ghost = false
		return false

	# Boss 合作突袭零友伤：队友（含自身）的炸弹/武器/终极技不伤己方，专注配合打 Boss！
	if co_op_ally_team and _pending_attacker is Player and (_pending_attacker as Player).co_op_ally_team:
		_pending_attacker = null
		_pending_attack_was_ghost = false
		return false

	if has_shield:
		has_shield = false
		_sync_shield_visual()
		invincible_remaining = Constants.HIT_INVINCIBILITY_SECONDS
		_pending_attacker = null
		_pending_attack_was_ghost = false
		Audio.play_sfx(&"shield_block")
		Events.floating_text_requested.emit(global_position, "护盾抵挡!", Color(0.86, 0.76, 1.0))
		return false

	var attacker: Node2D = _pending_attacker
	var via_ghost: bool = _pending_attack_was_ghost
	_pending_attacker = null
	_pending_attack_was_ghost = false

	health = maxi(health - 1, 0)
	invincible_remaining = Constants.HIT_INVINCIBILITY_SECONDS
	_hurt_flash_remaining = HURT_FLASH_SECONDS
	trigger_action_pop(1.15)
	damaged.emit()
	if not sky_drop_mode:
		Events.floating_text_requested.emit(global_position, "-1 生命", Color(1.0, 0.44, 0.42))
	if health == 0:
		alive = false
		controls_enabled = false
		velocity = Vector2.ZERO
		collision_layer = 0
		collision_mask = 0
		_play_elimination_visual()
		eliminated.emit()
		Events.actor_eliminated_by.emit(self, attacker, via_ghost)
		Audio.play_sfx(&"eliminate")
	else:
		Audio.play_sfx(&"hurt")
	return true


func _physics_process(delta: float) -> void:
	_visual_elapsed += delta
	_sync_shield_visual()
	_update_invincibility(delta)
	update_boost(delta)
	push_cooldown_remaining = maxf(push_cooldown_remaining - delta, 0.0)
	_place_buffer_remaining = maxf(_place_buffer_remaining - delta, 0.0)
	_laser_cooldown_remaining = maxf(_laser_cooldown_remaining - delta, 0.0)
	freeze_remaining = maxf(freeze_remaining - delta, 0.0)
	dash_cooldown_remaining = maxf(dash_cooldown_remaining - delta, 0.0)
	jump_cooldown_remaining = maxf(jump_cooldown_remaining - delta, 0.0)
	magnet_remaining = maxf(magnet_remaining - delta, 0.0)
	if alive and controls_enabled and freeze_remaining <= 0.0 and not sky_drop_mode:
		add_ultimate_charge(Constants.ULTIMATE_PASSIVE_CHARGE_PER_SEC * delta)
	velocity = Vector2.ZERO
	if not alive or not controls_enabled or _board == null or _board.grid == null or _tokens == null:
		dash_remaining = 0.0
		jump_active = false
		if alive:
			_update_animation(false)
		return
	if jump_active:
		_update_sky_jump(delta)
		_update_animation(true)
		return
	# Claude 允许冰冻时直接按 E / O 施放星芒领域净化脱困（落板求生无技能）
	if not sky_drop_mode and Input.is_action_just_pressed(_act(&"ultimate")) and is_ultimate_ready():
		try_cast_ultimate()
	if freeze_remaining > 0.0:
		dash_remaining = 0.0
		_update_animation(false)
		return
	if not sky_drop_mode and Input.is_action_just_pressed(_act(&"remote_detonate")):
		try_remote_detonate()

	var input_vector: Vector2 = Input.get_vector(
		_act(&"move_left"), _act(&"move_right"), _act(&"move_up"), _act(&"move_down")
	)
	var move_dir: Vector2i = _resolve_bnb_direction(input_vector)
	if sky_drop_mode:
		if Input.is_action_just_pressed(_act(&"place_token")) or Input.is_action_just_pressed(_act(&"dash")):
			if try_sky_jump(move_dir):
				_update_animation(true)
				return
	elif Input.is_action_just_pressed(_act(&"dash")):
		try_dash(move_dir)

	var is_moving: bool = false
	if dash_remaining > 0.0:
		dash_remaining = maxf(dash_remaining - delta, 0.0)
		facing_direction = dash_direction
		velocity = _compute_bnb_velocity(dash_direction, Constants.DASH_SPEED)
		is_moving = true
	elif move_dir != Vector2i.ZERO:
		facing_direction = move_dir
		velocity = _compute_bnb_velocity(move_dir, get_current_speed())
		is_moving = true
	move_and_slide()
	# 连续移动允许停在格内任意位置，逻辑格每帧按实际位置同步。
	sync_grid_position()

	if not sky_drop_mode:
		_update_walk_push_and_kick(dash_direction if dash_remaining > 0.0 else move_dir, delta)
		_handle_token_and_push_input()
	_update_animation(is_moving)


func _sync_shield_visual() -> void:
	if _shield_bubble != null:
		_shield_bubble.visible = alive and has_shield
	if _ice_overlay != null:
		_ice_overlay.visible = alive and freeze_remaining > 0.0
	if _weapon_display != null:
		_weapon_display.sync_weapon(laser_charges, freeze_charges, fireball_charges, facing_direction, alive)


func _handle_token_and_push_input() -> void:
	# 持有攻击性武器（激光 / 寒冰 / 炎爆）时按 Space 优先释放武器，用尽恢复普通放弹。
	var has_active_weapon: bool = laser_charges > 0 or freeze_charges > 0 or fireball_charges > 0
	if Input.is_action_just_pressed(_act(&"place_token")):
		if laser_charges > 0:
			if _laser_cooldown_remaining <= 0.0 and _tokens.fire_laser(self, grid_position, facing_direction):
				laser_charges -= 1
				_laser_cooldown_remaining = Constants.LASER_COOLDOWN_SECONDS
				trigger_action_pop(0.95)
			return
		if freeze_charges > 0:
			if _laser_cooldown_remaining <= 0.0 and _tokens.fire_freeze_ray(self, grid_position, facing_direction):
				freeze_charges -= 1
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
				trigger_action_pop(0.95)
			return
		if fireball_charges > 0:
			if _laser_cooldown_remaining <= 0.0 and _tokens.fire_fireball_spread(self, global_position, facing_direction):
				fireball_charges -= 1
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
				trigger_action_pop(1.0)
			return
		_place_buffer_remaining = Constants.TOKEN_PLACE_BUFFER_SECONDS

	if _place_buffer_remaining > 0.0 and not has_active_weapon:
		if _tokens.try_place_token(grid_position, self, blast_range, token_capacity):
			_place_buffer_remaining = 0.0
			trigger_action_pop(0.75)


func _update_walk_push_and_kick(move_dir: Vector2i, delta: float) -> void:
	if move_dir == Vector2i.ZERO or _board == null or _board.grid == null or _tokens == null:
		_push_intent_dir = Vector2i.ZERO
		_push_intent_elapsed = 0.0
		return

	# 1) 优先直接检测物理碰撞到的 Token，完全不受水平/垂直微偏影响。
	var collided_token: Token = null
	for index: int in range(get_slide_collision_count()):
		var col: KinematicCollision2D = get_slide_collision(index)
		if col != null and col.get_collider() is Token:
			var candidate: Token = col.get_collider() as Token
			if candidate != null and is_instance_valid(candidate) and not candidate.exploded and not candidate.is_sliding():
				collided_token = candidate
				break

	# 2) 若尚未贴死，也按放宽后的垂直/水平对齐容差（TOKEN_KICK_ALIGN_TOLERANCE_PX）查找正前方炸弹。
	var kick_target: Token = null
	if can_kick:
		kick_target = collided_token if collided_token != null else _tokens.find_kickable_token_ahead(self, global_position, move_dir)

	if kick_target == null:
		_push_intent_dir = Vector2i.ZERO
		_push_intent_elapsed = 0.0
		return

	# 放宽前推判定：只要物理碰到了目标，或已在当前格中后段朝目标前进，即开始计时。
	var center: Vector2 = _board.grid_to_global(grid_position)
	var offset: Vector2 = global_position - center
	var forward_offset: float = offset.x * float(move_dir.x) + offset.y * float(move_dir.y)
	var touching_target: bool = collided_token != null or get_slide_collision_count() > 0
	if not touching_target and forward_offset < -4.0:
		_push_intent_dir = Vector2i.ZERO
		_push_intent_elapsed = 0.0
		return

	if move_dir == _push_intent_dir:
		_push_intent_elapsed += delta
	else:
		_push_intent_dir = move_dir
		_push_intent_elapsed = delta

	if _push_intent_elapsed < Constants.TOKEN_KICK_HOLD_SECONDS or push_cooldown_remaining > 0.0:
		return

	if _tokens.try_kick_token_node(self, kick_target, move_dir):
		push_cooldown_remaining = Constants.PUSH_COOLDOWN_SECONDS
		_push_intent_elapsed = 0.0


func _resolve_bnb_direction(input_vector: Vector2) -> Vector2i:
	var a_left: StringName = _act(&"move_left")
	var a_right: StringName = _act(&"move_right")
	var a_up: StringName = _act(&"move_up")
	var a_down: StringName = _act(&"move_down")
	var horiz: int = int(Input.is_action_pressed(a_right)) - int(Input.is_action_pressed(a_left))
	var vert: int = int(Input.is_action_pressed(a_down)) - int(Input.is_action_pressed(a_up))

	if Input.is_action_just_pressed(a_up) or Input.is_action_just_pressed(a_down):
		_axis_priority_vertical = true
	if Input.is_action_just_pressed(a_left) or Input.is_action_just_pressed(a_right):
		_axis_priority_vertical = false

	if horiz == 0 and vert == 0:
		if input_vector.is_zero_approx():
			return Vector2i.ZERO
		return _direction_from_vector(input_vector)

	if horiz != 0 and vert == 0:
		_axis_priority_vertical = false
		return Vector2i(horiz, 0)
	if vert != 0 and horiz == 0:
		_axis_priority_vertical = true
		return Vector2i(0, vert)

	# 泡泡堂式双键转向：优先切入最新按下的可通行（含拐角吸附）方向，否则沿原方向全速滑行。
	var primary: Vector2i = Vector2i(0, vert) if _axis_priority_vertical else Vector2i(horiz, 0)
	var secondary: Vector2i = Vector2i(horiz, 0) if _axis_priority_vertical else Vector2i(0, vert)
	if _can_advance_or_assist(primary):
		return primary
	return secondary


func _can_advance_or_assist(direction: Vector2i) -> bool:
	if _is_cell_passable_for_player(grid_position + direction):
		return true
	var assist_vec: Vector2 = _adjacent_lane_assist_vector(direction)
	return not assist_vec.is_zero_approx()


func _compute_bnb_velocity(direction: Vector2i, speed: float) -> Vector2:
	var center: Vector2 = _board.grid_to_global(grid_position)
	var offset: Vector2 = global_position - center
	var horizontal: bool = direction.x != 0
	var perp_offset: float = offset.y if horizontal else offset.x
	var perp_vec: Vector2 = Vector2(0.0, 1.0) if horizontal else Vector2(1.0, 0.0)
	var perp_pos: Vector2i = Vector2i.DOWN if horizontal else Vector2i.RIGHT
	var perp_neg: Vector2i = Vector2i.UP if horizontal else Vector2i.LEFT
	var forward_offset: float = offset.x * float(direction.x) + offset.y * float(direction.y)
	var forward_cell: Vector2i = grid_position + direction

	if _is_cell_passable_for_player(forward_cell):
		# 丝滑渐变拐角滑入：按偏移量连续过渡侧滑分量，消除 90° 硬拐顿挫。
		var margin_start: float = CORNER_CLIP_MARGIN_PX - 2.0
		if perp_offset > margin_start and not _is_cell_passable_for_player(forward_cell + perp_pos):
			var t: float = clampf((perp_offset - margin_start) / 8.0, 0.0, 1.0)
			var side_w: float = lerpf(0.42, 0.90, t)
			if forward_offset >= 7.5 and perp_offset > 12.0:
				side_w = 0.97
			var fwd_w: float = sqrt(maxf(1.0 - side_w * side_w, 0.02))
			return (Vector2(direction) * fwd_w - perp_vec * side_w).normalized() * speed
		if perp_offset < -margin_start and not _is_cell_passable_for_player(forward_cell + perp_neg):
			var t: float = clampf((-perp_offset - margin_start) / 8.0, 0.0, 1.0)
			var side_w: float = lerpf(0.42, 0.90, t)
			if forward_offset >= 7.5 and perp_offset < -12.0:
				side_w = 0.97
			var fwd_w: float = sqrt(maxf(1.0 - side_w * side_w, 0.02))
			return (Vector2(direction) * fwd_w + perp_vec * side_w).normalized() * speed
		return Vector2(direction) * speed

	# 若前方格正是可踢炸弹，直接顶向目标，不触发拐角侧滑绕开。
	var forward_is_kickable: bool = can_kick and _tokens != null and _tokens.find_kickable_token_ahead(self, global_position, direction) != null
	if forward_is_kickable:
		return Vector2(direction) * speed

	var assist_vec: Vector2 = _adjacent_lane_assist_vector(direction)
	if not assist_vec.is_zero_approx():
		return assist_vec * speed
	return Vector2(direction) * speed


func _adjacent_lane_assist_vector(direction: Vector2i) -> Vector2:
	var center: Vector2 = _board.grid_to_global(grid_position)
	var offset: Vector2 = global_position - center
	var horizontal: bool = direction.x != 0
	var perp_offset: float = offset.y if horizontal else offset.x
	var perp_vec: Vector2 = Vector2(0.0, 1.0) if horizontal else Vector2(1.0, 0.0)
	var perp_pos: Vector2i = Vector2i.DOWN if horizontal else Vector2i.RIGHT
	var perp_neg: Vector2i = Vector2i.UP if horizontal else Vector2i.LEFT
	var min_offset: float = maxf(
		Constants.CORNER_ASSIST_DEADZONE_PX,
		Constants.TILE_SIZE * 0.5 - Constants.CORNER_ASSIST_TOLERANCE_PX
	)

	if perp_offset >= min_offset:
		if _is_cell_passable_for_player(grid_position + perp_pos) and _is_cell_passable_for_player(grid_position + perp_pos + direction):
			return perp_vec
	if perp_offset <= -min_offset:
		if _is_cell_passable_for_player(grid_position + perp_neg) and _is_cell_passable_for_player(grid_position + perp_neg + direction):
			return -perp_vec
	return Vector2.ZERO


func _is_cell_passable_for_player(cell: Vector2i) -> bool:
	if _board == null or _board.grid == null:
		return false
	if not _board.grid.is_walkable(cell):
		return false
	if _tokens != null and _tokens.is_blocking_token_for(cell, self):
		return false
	return true


func _sync_depth_order() -> void:
	z_index = 3 + clampi(grid_position.y, 0, 15)


func _play_elimination_visual() -> void:
	queue_redraw()
	if _prompt_overlay != null:
		_prompt_overlay.queue_redraw()
	if _sprite == null:
		visible = false
		return
	if _elimination_tween != null and _elimination_tween.is_running():
		_elimination_tween.kill()
	_sprite.stop()
	_elimination_tween = create_tween().set_parallel(true)
	_elimination_tween.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	_elimination_tween.tween_property(_sprite, "scale", Vector2(0.2, 0.2), 0.35)
	_elimination_tween.tween_property(_sprite, "modulate:a", 0.0, 0.35)
	_elimination_tween.chain().tween_callback(_hide_after_elimination)


func _hide_after_elimination() -> void:
	if not alive:
		visible = false


func _direction_from_vector(input_vector: Vector2) -> Vector2i:
	var prefer_horizontal: bool = facing_direction.x != 0
	var abs_x: float = absf(input_vector.x)
	var abs_y: float = absf(input_vector.y)
	if abs_x > abs_y:
		prefer_horizontal = true
	elif abs_y > abs_x:
		prefer_horizontal = false

	if prefer_horizontal:
		return Vector2i.RIGHT if input_vector.x > 0.0 else Vector2i.LEFT
	return Vector2i.DOWN if input_vector.y > 0.0 else Vector2i.UP


func _try_start_step(direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or direction == Vector2i.ZERO:
		return false
	if direction.x != 0 and direction.y != 0:
		return false

	var target_cell: Vector2i = grid_position + direction
	if not _board.grid.is_walkable(target_cell):
		return false
	if _tokens != null and _tokens.has_token(target_cell):
		return false

	_step_start_cell = grid_position
	step_target_cell = target_cell
	grid_position = target_cell
	grid_step_active = true
	_sync_depth_order()
	return true


func _advance_grid_step(delta: float) -> float:
	if _board == null or _board.grid == null:
		_cancel_grid_step()
		return 0.0
	# 若步进目标格中途变为不可通行（如缩圈落石或定时滑门关闭），立即中止步进避免瞬移嵌墙！
	if not _board.grid.is_walkable(step_target_cell):
		_cancel_grid_step()
		return 0.0

	# 实时检测物理脚下格：踩到加速板立刻生效，踩到传送带按同向加速/逆向阻力叠加传送带速度！
	var phys_cell: Vector2i = _board.global_to_grid(global_position)
	if _board.grid.get_gimmick_type(phys_cell) == Grid.GimmickType.BOOST_PAD:
		apply_speed_boost(Constants.BOOST_PAD_DURATION_SECONDS)

	var target_position: Vector2 = _board.grid_to_global(step_target_cell)
	var offset: Vector2 = target_position - global_position
	var speed: float = get_current_speed()
	if _board.grid.get_gimmick_type(phys_cell) == Grid.GimmickType.CONVEYOR and not offset.is_zero_approx():
		var belt_dir: Vector2i = _board.grid.get_gimmick(phys_cell).get("direction", Vector2i.ZERO)
		if belt_dir != Vector2i.ZERO:
			var along: float = offset.normalized().dot(Vector2(belt_dir))
			if along > 0.5:
				speed += Constants.CONVEYOR_SPEED
			elif along < -0.5:
				speed = maxf(speed - Constants.CONVEYOR_SPEED, 64.0)
			else:
				speed *= 0.88

	var max_step: float = speed * delta
	var distance: float = offset.length()
	if distance <= maxf(max_step, STEP_ARRIVE_EPSILON):
		var consumed: float = delta
		if speed > 0.0:
			consumed = minf(distance / speed, delta)
		global_position = target_position
		velocity = Vector2.ZERO
		grid_step_active = false
		if _board.grid.get_gimmick_type(step_target_cell) == Grid.GimmickType.BOOST_PAD:
			apply_speed_boost(Constants.BOOST_PAD_DURATION_SECONDS)
		_sync_depth_order()
		# 把抵达后未用完的帧时间交回调用者，用于立即衔接下一步。
		return maxf(delta - consumed, 0.0)

	velocity = offset.normalized() * speed
	var collision: KinematicCollision2D = move_and_collide(velocity * delta)
	if collision != null:
		# 关键修复：若起格 _step_start_cell 刚刚因缩圈落石变为硬墙而目标格仍畅通，
		# 绝不退回落石墙内，而是顺势落位到安全的目标格中心！
		if (
			not _board.grid.is_walkable(_step_start_cell)
			and _board.grid.is_walkable(step_target_cell)
			and (_tokens == null or not _tokens.has_token(step_target_cell))
		):
			grid_step_active = false
			grid_position = step_target_cell
			_step_start_cell = step_target_cell
			global_position = target_position
			velocity = Vector2.ZERO
			_sync_depth_order()
			return 0.0
		_cancel_grid_step()
	return 0.0


func _cancel_grid_step() -> void:
	grid_step_active = false
	velocity = Vector2.ZERO
	var safe_cell: Vector2i = _step_start_cell
	if _board != null and _board.grid != null:
		if not _board.grid.is_walkable(safe_cell):
			if _board.grid.is_walkable(step_target_cell):
				safe_cell = step_target_cell
			else:
				var fallback: Vector2i = find_nearest_walkable_cell(grid_position)
				if fallback.x >= 0:
					safe_cell = fallback
		global_position = _board.grid_to_global(safe_cell)
	step_target_cell = safe_cell
	_step_start_cell = safe_cell
	grid_position = safe_cell
	_sync_depth_order()


func _settle_grid_step() -> void:
	# 步进中离场（如被淘汰/冰冻）时贴回已确认的安全可行走格中心，绝不落进落石墙内。
	velocity = Vector2.ZERO
	grid_step_active = false
	if _board != null and _board.grid != null:
		if not _board.grid.is_walkable(grid_position):
			if _board.grid.is_walkable(_step_start_cell):
				grid_position = _step_start_cell
			else:
				var fallback: Vector2i = find_nearest_walkable_cell(grid_position)
				if fallback.x >= 0:
					grid_position = fallback
		_step_start_cell = grid_position
		step_target_cell = grid_position
		global_position = _board.grid_to_global(grid_position)
	_sync_depth_order()


func _on_explosion_resolved(cells: Array[Vector2i]) -> void:
	if cells.has(grid_position):
		take_damage()


func _update_invincibility(delta: float) -> void:
	invincible_remaining = maxf(invincible_remaining - delta, 0.0)
	_hurt_flash_remaining = maxf(_hurt_flash_remaining - delta, 0.0)
	if not alive or _sprite == null:
		return

	var tint: Color = Color.WHITE
	if _hurt_flash_remaining > 0.0:
		tint = Color(1.35, 0.65, 0.65, 1.0)
	elif boost_remaining > 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_visual_elapsed * 16.0)
		tint = Color.WHITE.lerp(BOOST_TINT, pulse)
	if invincible_remaining > 0.0 and int(invincible_remaining * 12.0) % 2 == 0:
		tint.a = 0.25
	_sprite.modulate = tint


func _play_idle_animation() -> void:
	_update_animation(false)


func _update_animation(moving: bool) -> void:
	var animation_name: StringName
	if facing_direction.x != 0:
		_sprite.flip_h = facing_direction == Vector2i.LEFT
		animation_name = &"walk_side" if moving else &"idle_side"
	else:
		_sprite.flip_h = false
		if facing_direction == Vector2i.UP:
			animation_name = &"walk_up" if moving else &"idle_up"
		else:
			animation_name = &"walk_down" if moving else &"idle_down"
	_sprite.speed_scale = clampf(get_current_speed() / Constants.INITIAL_MOVE_SPEED, 0.8, 1.6) if moving else 1.0
	_play_animation_if_available(animation_name)


func _play_animation_if_available(animation_name: StringName) -> void:
	if _sprite.sprite_frames == null:
		return
	# 缺失 up 素材时保留当前动画，绝不复用 down 贴图伪装。
	if not _sprite.sprite_frames.has_animation(animation_name):
		return
	if _sprite.sprite_frames.get_frame_count(animation_name) <= 0:
		return
	if _sprite.animation != animation_name or not _sprite.is_playing():
		_sprite.play(animation_name)