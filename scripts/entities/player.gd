class_name Player
extends CharacterBody2D

signal eliminated
signal damaged

const STEP_ARRIVE_EPSILON: float = 0.5
const CORNER_CLIP_MARGIN_PX: float = 9.0
const SHADOW_COLOR: Color = Color(0.08, 0.16, 0.12, 0.24)
const BOOST_TINT: Color = Color(1.08, 1.06, 0.86, 1.0)
const HURT_FLASH_SECONDS: float = 0.12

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
var _base_sprite_scale: Vector2 = Vector2.ONE
var _elimination_tween: Tween = null
var _pending_attacker: Node2D = null
var _pending_attack_was_ghost: bool = false
var _default_collision_layer: int = 0
var _default_collision_mask: int = 0

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	z_index = 3
	_default_collision_layer = collision_layer
	_default_collision_mask = collision_mask
	if _sprite != null:
		_base_sprite_scale = _sprite.scale
	_shield_bubble = ShieldBubble.new()
	_shield_bubble.name = "ShieldBubble"
	add_child(_shield_bubble)
	_ice_overlay = IceCubeOverlay.new()
	_ice_overlay.name = "IceCubeOverlay"
	add_child(_ice_overlay)
	if not _character_applied:
		apply_character(Session.selected_character_id)
	if _sprite.sprite_frames != null and not _sprite.is_playing():
		_play_idle_animation()
	queue_redraw()


func _draw() -> void:
	if not alive:
		return
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	# 脚底柔和投影，增强 Q 版角色在草地/石砖上的落地感。
	draw_set_transform(Vector2(0.0, 18.0 * tile_scale), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 17.0 * tile_scale, SHADOW_COLOR)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func apply_character(id: StringName) -> bool:
	var valid: bool = CharacterCatalog.is_valid(id)
	character_id = id if valid else CharacterCatalog.DEFAULT_ID
	_character_applied = true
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
	blast_range = Constants.INITIAL_BLAST_RANGE
	move_speed = Constants.INITIAL_MOVE_SPEED
	can_kick = false
	has_shield = false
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


func get_current_speed() -> float:
	var base: float = maxf(move_speed, Constants.BOOST_PAD_SPEED) if boost_remaining > 0.0 else move_speed
	return base * event_speed_scale


func update_boost(delta: float) -> void:
	boost_remaining = maxf(boost_remaining - delta, 0.0)


func is_grid_moving() -> bool:
	return grid_step_active


func teleport_to(cell: Vector2i) -> void:
	if _board == null or _board.grid == null or not _board.grid.is_walkable(cell):
		push_error("Cannot teleport player to invalid cell %s." % cell)
		return

	grid_step_active = false
	step_target_cell = cell
	_step_start_cell = cell
	global_position = _board.grid_to_global(cell)
	grid_position = cell
	velocity = Vector2.ZERO
	_sync_depth_order()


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
	visible = true
	modulate = Color.WHITE
	scale = Vector2.ONE
	if _sprite != null:
		_sprite.scale = _base_sprite_scale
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


func take_damage() -> bool:
	if not alive or not controls_enabled or invincible_remaining > 0.0:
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
	damaged.emit()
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
	velocity = Vector2.ZERO
	if not alive or not controls_enabled or freeze_remaining > 0.0 or _board == null or _board.grid == null or _tokens == null:
		if alive:
			_update_animation(false)
		return

	var input_vector: Vector2 = Input.get_vector(
		&"move_left", &"move_right", &"move_up", &"move_down"
	)
	var move_dir: Vector2i = _resolve_bnb_direction(input_vector)
	var is_moving: bool = move_dir != Vector2i.ZERO
	if is_moving:
		facing_direction = move_dir
		velocity = _compute_bnb_velocity(move_dir, get_current_speed())
	move_and_slide()
	# 连续移动允许停在格内任意位置，逻辑格每帧按实际位置同步。
	sync_grid_position()

	_update_walk_push_and_kick(move_dir, delta)
	_handle_token_and_push_input()
	_update_animation(is_moving)


func _sync_shield_visual() -> void:
	if _shield_bubble != null:
		_shield_bubble.visible = alive and has_shield
	if _ice_overlay != null:
		_ice_overlay.visible = alive and freeze_remaining > 0.0


func _handle_token_and_push_input() -> void:
	# 持有攻击性武器（激光 / 寒冰 / 炎爆）时按 Space 优先释放武器，用尽恢复普通放弹。
	var has_active_weapon: bool = laser_charges > 0 or freeze_charges > 0 or fireball_charges > 0
	if Input.is_action_just_pressed(&"place_token"):
		if laser_charges > 0:
			if _laser_cooldown_remaining <= 0.0 and _tokens.fire_laser(self, grid_position, facing_direction):
				laser_charges -= 1
				_laser_cooldown_remaining = Constants.LASER_COOLDOWN_SECONDS
			return
		if freeze_charges > 0:
			if _laser_cooldown_remaining <= 0.0 and _tokens.fire_freeze_ray(self, grid_position, facing_direction):
				freeze_charges -= 1
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
			return
		if fireball_charges > 0:
			if _laser_cooldown_remaining <= 0.0 and _tokens.fire_fireball_spread(self, global_position, facing_direction):
				fireball_charges -= 1
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
			return
		_place_buffer_remaining = Constants.TOKEN_PLACE_BUFFER_SECONDS

	if _place_buffer_remaining > 0.0 and not has_active_weapon:
		if _tokens.try_place_token(grid_position, self, blast_range, token_capacity):
			_place_buffer_remaining = 0.0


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

	var adjacent_cell: Vector2i = grid_position + move_dir
	var has_stone_block: bool = _board.grid.get_cell(adjacent_cell) == Grid.CellType.STONE_BLOCK
	if kick_target == null and not has_stone_block:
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

	if kick_target != null and _tokens.try_kick_token_node(self, kick_target, move_dir):
		push_cooldown_remaining = Constants.PUSH_COOLDOWN_SECONDS
		_push_intent_elapsed = 0.0
		return
	if has_stone_block and _tokens.try_push_stone(self, grid_position, move_dir):
		push_cooldown_remaining = Constants.PUSH_COOLDOWN_SECONDS
		_push_intent_elapsed = 0.0


func _resolve_bnb_direction(input_vector: Vector2) -> Vector2i:
	var horiz: int = int(Input.is_action_pressed(&"move_right")) - int(Input.is_action_pressed(&"move_left"))
	var vert: int = int(Input.is_action_pressed(&"move_down")) - int(Input.is_action_pressed(&"move_up"))

	if Input.is_action_just_pressed(&"move_up") or Input.is_action_just_pressed(&"move_down"):
		_axis_priority_vertical = true
	if Input.is_action_just_pressed(&"move_left") or Input.is_action_just_pressed(&"move_right"):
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
		if perp_offset > CORNER_CLIP_MARGIN_PX and not _is_cell_passable_for_player(forward_cell + perp_pos):
			if forward_offset >= 7.0 and perp_offset > 11.0:
				return -perp_vec * speed
			return (Vector2(direction) * 0.55 - perp_vec * 0.835).normalized() * speed
		if perp_offset < -CORNER_CLIP_MARGIN_PX and not _is_cell_passable_for_player(forward_cell + perp_neg):
			if forward_offset >= 7.0 and perp_offset < -11.0:
				return perp_vec * speed
			return (Vector2(direction) * 0.55 + perp_vec * 0.835).normalized() * speed
		return Vector2(direction) * speed

	# 若前方格正是可踢炸弹或可推石块，直接顶向目标，不触发拐角侧滑绕开。
	var forward_is_kickable: bool = can_kick and _tokens != null and _tokens.find_kickable_token_ahead(self, global_position, direction) != null
	var forward_is_stone: bool = _board.grid.get_cell(forward_cell) == Grid.CellType.STONE_BLOCK
	if forward_is_kickable or forward_is_stone:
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

	var target_position: Vector2 = _board.grid_to_global(step_target_cell)
	var offset: Vector2 = target_position - global_position
	var speed: float = get_current_speed()
	var max_step: float = speed * delta
	var distance: float = offset.length()
	if distance <= maxf(max_step, STEP_ARRIVE_EPSILON):
		var consumed: float = delta
		if speed > 0.0:
			consumed = minf(distance / speed, delta)
		global_position = target_position
		velocity = Vector2.ZERO
		grid_step_active = false
		_sync_depth_order()
		# 把抵达后未用完的帧时间交回调用者，用于立即衔接下一步。
		return maxf(delta - consumed, 0.0)

	velocity = offset.normalized() * speed
	var collision: KinematicCollision2D = move_and_collide(velocity * delta)
	if collision != null:
		_cancel_grid_step()
	return 0.0


func _cancel_grid_step() -> void:
	grid_step_active = false
	step_target_cell = _step_start_cell
	grid_position = _step_start_cell
	velocity = Vector2.ZERO
	if _board != null and _board.grid != null:
		global_position = _board.grid_to_global(_step_start_cell)
	_sync_depth_order()


func _settle_grid_step() -> void:
	# 步进中离场（如被淘汰）时贴回已确认的逻辑格中心，避免停在两格之间。
	velocity = Vector2.ZERO
	grid_step_active = false
	if _board != null and _board.grid != null:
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