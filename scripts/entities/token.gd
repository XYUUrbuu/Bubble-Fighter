class_name Token
extends StaticBody2D

const ORANGE_FRAMES: Array[Texture2D] = [
	preload("res://art/bombs/token_orange_01.png"),
	preload("res://art/bombs/token_orange_02.png"),
	preload("res://art/bombs/token_orange_03.png"),
]
const MEGA_TEXTURE: Texture2D = preload("res://art/bombs/token_mega.png")
const BASE_SPRITE_SCALE: float = 0.74
const MEGA_SPRITE_SCALE: float = 0.86

var cell: Vector2i
var placed_by: Node2D = null
var owner_id: int = 0
var blast_range: int = Constants.INITIAL_BLAST_RANGE
var fuse_remaining: float = Constants.TOKEN_FUSE_SECONDS
var exploded: bool = false
var slide_direction: Vector2i = Vector2i.ZERO
var wind_direction: Vector2i = Vector2i.ZERO
var wind_steps_remaining: int = 0
var is_mega: bool = false
var is_ghost_bomb: bool = false

var _elapsed: float = 0.0
var _urgent_applied: bool = false
var _pass_through_actors: Array[Node2D] = []

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	z_index = 2
	if _sprite != null:
		_ensure_urgent_animation()
		_sprite.scale = Vector2.ONE * (BASE_SPRITE_SCALE * 0.68)
		var pop_tween: Tween = create_tween()
		pop_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		pop_tween.tween_property(_sprite, "scale", Vector2.ONE * BASE_SPRITE_SCALE, 0.14)


func setup(token_cell: Vector2i, owner_node: Node2D, range: int) -> void:
	cell = token_cell
	placed_by = owner_node
	owner_id = owner_node.get_instance_id()
	blast_range = maxi(range, 1)
	fuse_remaining = Constants.TOKEN_FUSE_SECONDS
	slide_direction = Vector2i.ZERO
	wind_direction = Vector2i.ZERO
	wind_steps_remaining = 0
	is_mega = false
	is_ghost_bomb = false
	collision_layer = 0
	_elapsed = 0.0
	_urgent_applied = false
	_pass_through_actors.clear()


func upgrade_to_mega(merged_range: int, merged_by: Node2D = null) -> void:
	is_mega = true
	blast_range = mini(maxi(merged_range, blast_range), Constants.MEGA_TOKEN_MAX_RANGE)
	fuse_remaining = minf(fuse_remaining, Constants.MEGA_TOKEN_FUSE_SECONDS)
	if merged_by != null and is_instance_valid(merged_by):
		placed_by = merged_by
	if _sprite != null and _sprite.sprite_frames != null:
		if not _sprite.sprite_frames.has_animation(&"mega"):
			_sprite.sprite_frames.add_animation(&"mega")
			_sprite.sprite_frames.set_animation_loop(&"mega", true)
			_sprite.sprite_frames.set_animation_speed(&"mega", 6.0)
			_sprite.sprite_frames.add_frame(&"mega", MEGA_TEXTURE)
		_sprite.play(&"mega")
		_sprite.modulate = Color(1.06, 1.02, 0.92, 1.0)
		_sprite.scale = Vector2.ONE * (MEGA_SPRITE_SCALE * 1.32)
		var pop: Tween = create_tween()
		pop.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		pop.tween_property(_sprite, "scale", Vector2.ONE * MEGA_SPRITE_SCALE, 0.18)
	queue_redraw()


func mark_as_ghost_bomb() -> void:
	is_ghost_bomb = true
	if _sprite != null:
		_sprite.modulate = Color(0.76, 0.88, 1.0, 0.92)
	queue_redraw()


func _draw() -> void:
	if exploded:
		return
	if is_mega:
		var pulse: float = 0.90 + 0.12 * sin(_elapsed * 12.0)
		draw_circle(Vector2.ZERO, 24.0 * pulse, Color(1.0, 0.82, 0.24, 0.30))
		draw_arc(Vector2.ZERO, 22.0 * pulse, 0.0, TAU, 28, Color(1.0, 0.94, 0.56, 0.88), 2.4, true)
	elif is_ghost_bomb:
		var gpulse: float = 0.90 + 0.10 * sin(_elapsed * 10.0)
		draw_circle(Vector2.ZERO, 20.0 * gpulse, Color(0.62, 0.72, 1.0, 0.28))
		draw_arc(Vector2.ZERO, 18.0 * gpulse, 0.0, TAU, 24, Color(0.84, 0.90, 1.0, 0.76), 1.8, true)


func _process(delta: float) -> void:
	if exploded or _sprite == null:
		return
	_elapsed += delta
	var urgent: bool = fuse_remaining <= Constants.TOKEN_URGENT_FUSE_SECONDS
	if urgent and not _urgent_applied and not is_mega:
		_urgent_applied = true
		if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(&"urgent"):
			_sprite.play(&"urgent")
	# 泡泡堂式充气呼吸与临爆微颤反馈，便于余光判断引爆节奏。
	if _elapsed >= 0.14:
		var base_scale: float = MEGA_SPRITE_SCALE if is_mega else BASE_SPRITE_SCALE
		var pulse_freq: float = 18.0 if (urgent or is_mega) else 7.5
		var pulse_amp: float = 0.12 if (urgent or is_mega) else 0.055
		var wave: float = sin(_elapsed * pulse_freq)
		var stretch: Vector2 = Vector2(1.0 + wave * pulse_amp, 1.0 - wave * pulse_amp)
		if is_sliding():
			stretch = Vector2(1.14, 0.88) if slide_direction.x != 0 else Vector2(0.88, 1.14)
		_sprite.scale = stretch * base_scale
		_sprite.position = Vector2(sin(_elapsed * 48.0) * 1.6, 0.0) if urgent else Vector2.ZERO
	if is_mega or is_ghost_bomb:
		queue_redraw()


func is_sliding() -> bool:
	return slide_direction != Vector2i.ZERO


func start_slide(direction: Vector2i) -> void:
	slide_direction = direction
	wind_direction = Vector2i.ZERO
	wind_steps_remaining = 0
	_clear_pass_through_exceptions()
	collision_layer = 4


func start_wind_drift(direction: Vector2i, max_steps: int) -> void:
	if exploded or is_sliding() or direction == Vector2i.ZERO or max_steps <= 0:
		return
	wind_direction = direction
	wind_steps_remaining = max_steps


func is_wind_drifting() -> bool:
	return wind_direction != Vector2i.ZERO and wind_steps_remaining > 0


func stop_wind_drift(board: Board) -> void:
	wind_direction = Vector2i.ZERO
	wind_steps_remaining = 0
	if board != null and not is_sliding():
		global_position = board.grid_to_global(cell)


func stop_slide(board: Board) -> void:
	slide_direction = Vector2i.ZERO
	if board != null:
		global_position = board.grid_to_global(cell)


func update_owner_passage(board: Board, actors: Array = []) -> void:
	_prune_pass_through_exceptions(board)
	if collision_layer != 0:
		return
	if not is_instance_valid(placed_by):
		_enable_collision_safely(board, actors)
		return
	var distance: float = placed_by.global_position.distance_to(global_position)
	if distance < Constants.TILE_SIZE * 0.8:
		return
	if board.global_to_grid(placed_by.global_position) == cell:
		return
	_enable_collision_safely(board, actors)


func blocks_actor(actor: Node2D) -> bool:
	if exploded or collision_layer == 0:
		return false
	if actor != null and _pass_through_actors.has(actor):
		return false
	return true


func push_to(target_cell: Vector2i, board: Board) -> void:
	slide_direction = Vector2i.ZERO
	cell = target_cell
	global_position = board.grid_to_global(target_cell)
	_clear_pass_through_exceptions()
	collision_layer = 4


func _enable_collision_safely(board: Board, actors: Array) -> void:
	for actor_value: Variant in actors:
		var actor: Node2D = actor_value as Node2D
		if actor == null or not is_instance_valid(actor) or actor == placed_by:
			continue
		if actor is Player and not (actor as Player).alive:
			continue
		var overlaps_cell: bool = board.global_to_grid(actor.global_position) == cell
		var close_enough: bool = actor.global_position.distance_to(global_position) < Constants.TILE_SIZE * 0.8
		if overlaps_cell or close_enough:
			if not _pass_through_actors.has(actor):
				add_collision_exception_with(actor)
				_pass_through_actors.append(actor)
	collision_layer = 4


func _prune_pass_through_exceptions(board: Board) -> void:
	if _pass_through_actors.is_empty():
		return
	var remaining: Array[Node2D] = []
	for actor: Node2D in _pass_through_actors:
		if not is_instance_valid(actor):
			continue
		var distance: float = actor.global_position.distance_to(global_position)
		if distance < Constants.TILE_SIZE * 0.8 or board.global_to_grid(actor.global_position) == cell:
			remaining.append(actor)
		else:
			remove_collision_exception_with(actor)
	_pass_through_actors = remaining


func _clear_pass_through_exceptions() -> void:
	for actor: Node2D in _pass_through_actors:
		if is_instance_valid(actor):
			remove_collision_exception_with(actor)
	_pass_through_actors.clear()


func _ensure_urgent_animation() -> void:
	if _sprite.sprite_frames == null:
		return
	if _sprite.sprite_frames.has_animation(&"urgent"):
		return
	var frames: SpriteFrames = _sprite.sprite_frames.duplicate() as SpriteFrames
	if frames == null:
		return
	frames.add_animation(&"urgent")
	frames.set_animation_loop(&"urgent", true)
	frames.set_animation_speed(&"urgent", 12.0)
	for texture: Texture2D in ORANGE_FRAMES:
		frames.add_frame(&"urgent", texture)
	_sprite.sprite_frames = frames