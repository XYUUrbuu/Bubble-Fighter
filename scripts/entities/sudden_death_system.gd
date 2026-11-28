class_name SuddenDeathSystem
extends Node2D

signal stone_landed(cell: Vector2i)

const WARNING_TEXTURE: Texture2D = preload("res://art/gimmicks/falling_stone_warning.png")
const STONE_TEXTURE: Texture2D = preload("res://art/gimmicks/falling_stone.png")
const FALL_VISUAL_WINDOW_SECONDS: float = 0.34
const FALL_START_HEIGHT_PX: float = 170.0
const SAFE_CENTER_HALF_X: int = 2
const SAFE_CENTER_HALF_Y: int = 2

var _board: Board = null
var _tokens: TokenSystem = null
var _pickups: PickupSystem = null
var _gimmicks: GimmickSystem = null
var _actors: Array = []

var _active: bool = false
var _spiral_cells: Array[Vector2i] = []
var _next_index: int = 0
var _drop_cooldown: float = 0.0
var _warnings: Dictionary = {}
var _landed_count: int = 0
var _visual_elapsed: float = 0.0


func _ready() -> void:
	z_index = 20
	set_physics_process(false)
	set_process(false)


func setup(
	board: Board,
	tokens: TokenSystem,
	pickups: PickupSystem,
	actors: Array,
	gimmicks: GimmickSystem = null
) -> void:
	_board = board
	_tokens = tokens
	_pickups = pickups
	_gimmicks = gimmicks
	_actors = actors
	_active = false
	_next_index = 0
	_drop_cooldown = 0.0
	_warnings.clear()
	_landed_count = 0
	_visual_elapsed = 0.0
	_spiral_cells = _build_spiral_cells()
	set_physics_process(false)
	set_process(false)
	queue_redraw()


func start() -> void:
	if _active or _board == null or _board.grid == null:
		return
	_active = true
	_drop_cooldown = Constants.SUDDEN_DEATH_GRACE_SECONDS
	set_physics_process(true)
	set_process(true)


func stop() -> void:
	_active = false
	set_physics_process(false)
	set_process(false)


func is_active() -> bool:
	return _active


func get_warning_cells() -> Dictionary:
	return _warnings.duplicate()


func get_landed_count() -> int:
	return _landed_count


func _process(delta: float) -> void:
	_visual_elapsed += delta
	if not _warnings.is_empty():
		queue_redraw()


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return

	_drop_cooldown = maxf(_drop_cooldown - delta, 0.0)
	if _drop_cooldown <= 0.0:
		if _schedule_next_drop():
			_drop_cooldown = Constants.SUDDEN_DEATH_DROP_INTERVAL_SECONDS

	var landed_cells: Array[Vector2i] = []
	for cell_value: Variant in _warnings.keys():
		var cell: Vector2i = Vector2i(cell_value)
		var remaining: float = maxf(float(_warnings[cell]) - delta, 0.0)
		_warnings[cell] = remaining
		if remaining <= 0.0:
			landed_cells.append(cell)

	if not landed_cells.is_empty():
		for cell: Vector2i in landed_cells:
			_warnings.erase(cell)
			_land_stone(cell)
		queue_redraw()


func _schedule_next_drop() -> bool:
	while _next_index < _spiral_cells.size():
		var candidate: Vector2i = _spiral_cells[_next_index]
		_next_index += 1
		if _warnings.has(candidate):
			continue
		if _board.grid.get_cell(candidate) == Grid.CellType.HARD_WALL:
			continue
		_warnings[candidate] = Constants.SUDDEN_DEATH_WARNING_SECONDS
		queue_redraw()
		return true
	return false


func _land_stone(cell: Vector2i) -> void:
	_board.grid.clear_gimmick(cell)
	if _gimmicks != null:
		_gimmicks.invalidate_gimmick(cell)
	if _pickups != null:
		_pickups.remove_pickup_at(cell)
	if _tokens != null:
		_tokens.destroy_token_at(cell)

	_board.grid.falling_stones[cell] = true
	_board.grid.set_cell(cell, Grid.CellType.HARD_WALL)
	_board.sync_grid()
	_landed_count += 1
	Audio.play_sfx(&"stone_drop")
	stone_landed.emit(cell)

	for actor_value: Variant in _actors:
		var actor: Player = actor_value as Player
		if actor == null or not is_instance_valid(actor) or not actor.alive:
			continue
		if actor.grid_position != cell:
			continue
		actor.take_damage()
		if not actor.alive:
			continue
		var escape_cell: Vector2i = _find_nearest_safe_cell(cell)
		if escape_cell.x >= 0:
			actor.teleport_to(escape_cell)
		else:
			actor.health = 1
			actor.invincible_remaining = 0.0
			actor.take_damage()


func _find_nearest_safe_cell(origin: Vector2i) -> Vector2i:
	var board_center: Vector2 = Vector2(_board.grid.size) * 0.5
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var candidate: Vector2i = Vector2i(x, y)
			if not _board.grid.is_walkable(candidate):
				continue
			if _tokens != null and _tokens.has_token(candidate):
				continue
			var dist_origin: float = Vector2(candidate - origin).length()
			var dist_center: float = Vector2(candidate).distance_to(board_center)
			var warning_penalty: float = 4.0 if _warnings.has(candidate) else 0.0
			var score: float = dist_origin * 2.5 + dist_center * 0.6 + warning_penalty
			if score < best_score:
				best_score = score
				best_cell = candidate
	return best_cell


func _build_spiral_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if _board == null or _board.grid == null:
		return result

	var left: int = 1
	var right: int = _board.grid.size.x - 2
	var top: int = 1
	var bottom: int = _board.grid.size.y - 2
	var center_x: int = _board.grid.size.x / 2
	var center_y: int = _board.grid.size.y / 2

	while left <= right and top <= bottom:
		for x: int in range(left, right + 1):
			_append_if_outside_safe_center(result, Vector2i(x, top), center_x, center_y)
		for y: int in range(top + 1, bottom + 1):
			_append_if_outside_safe_center(result, Vector2i(right, y), center_x, center_y)
		if top < bottom:
			for x: int in range(right - 1, left - 1, -1):
				_append_if_outside_safe_center(result, Vector2i(x, bottom), center_x, center_y)
		if left < right:
			for y: int in range(bottom - 1, top, -1):
				_append_if_outside_safe_center(result, Vector2i(left, y), center_x, center_y)
		left += 1
		right -= 1
		top += 1
		bottom -= 1
	return result


func _append_if_outside_safe_center(
	target: Array[Vector2i],
	cell: Vector2i,
	center_x: int,
	center_y: int
) -> void:
	if absi(cell.x - center_x) <= SAFE_CENTER_HALF_X and absi(cell.y - center_y) <= SAFE_CENTER_HALF_Y:
		return
	target.append(cell)


func _draw() -> void:
	if _board == null or _warnings.is_empty():
		return

	var tile: float = float(Constants.TILE_SIZE)
	for cell_value: Variant in _warnings.keys():
		var cell: Vector2i = Vector2i(cell_value)
		var remaining: float = float(_warnings[cell])
		var center: Vector2 = to_local(_board.grid_to_global(cell))
		var pulse: float = 0.88 + 0.12 * sin(_visual_elapsed * 16.0)
		var warn_size: Vector2 = Vector2(tile, tile) * pulse
		var warn_rect: Rect2 = Rect2(center - warn_size * 0.5, warn_size)
		var alpha: float = clampf(0.55 + 0.40 * (1.0 - remaining / Constants.SUDDEN_DEATH_WARNING_SECONDS), 0.5, 0.96)
		draw_texture_rect(WARNING_TEXTURE, warn_rect, false, Color(1.0, 1.0, 1.0, alpha))

		if remaining <= FALL_VISUAL_WINDOW_SECONDS:
			var t: float = 1.0 - clampf(remaining / FALL_VISUAL_WINDOW_SECONDS, 0.0, 1.0)
			var eased: float = t * t
			var shadow_radius: float = lerpf(10.0, 26.0, eased)
			draw_set_transform(center + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.45))
			draw_circle(Vector2.ZERO, shadow_radius, Color(0.08, 0.14, 0.10, 0.34 * eased))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

			var drop_y: float = lerpf(-FALL_START_HEIGHT_PX, 0.0, eased)
			var stone_size: Vector2 = Vector2(tile, tile) * lerpf(1.12, 1.0, eased)
			var stone_rect: Rect2 = Rect2(center + Vector2(0.0, drop_y) - stone_size * 0.5, stone_size)
			draw_texture_rect(STONE_TEXTURE, stone_rect, false)
