class_name FireballProjectile
extends Node2D

const HIT_RADIUS_PX: float = 22.0
const MAX_LIFETIME_SECONDS: float = 1.6

var _board: Board = null
var _tokens: TokenSystem = null
var _actors: Array = []
var _shooter: Node2D = null
var _velocity: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _bursting: bool = false
var _burst_elapsed: float = 0.0
var _cannon_style: bool = false


func setup(
	board: Board,
	tokens: TokenSystem,
	actors: Array,
	shooter: Node2D,
	start_global: Vector2,
	dir_vector: Vector2,
	speed_override: float = -1.0,
	cannon_style: bool = false
) -> void:
	z_index = 23
	_board = board
	_tokens = tokens
	_actors = actors
	_shooter = shooter
	global_position = start_global
	var spd: float = speed_override if speed_override > 0.0 else Constants.FIREBALL_SPEED
	_velocity = dir_vector.normalized() * spd
	_cannon_style = cannon_style
	_elapsed = 0.0
	_bursting = false
	_burst_elapsed = 0.0
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _bursting:
		_burst_elapsed += delta
		queue_redraw()
		if _burst_elapsed >= 0.20:
			queue_free()
		return

	_elapsed += delta
	if _elapsed >= MAX_LIFETIME_SECONDS or _board == null or _board.grid == null:
		_start_burst()
		return

	global_position += _velocity * delta
	queue_redraw()

	# 1) 检查是否命中任意其他存活角色（合作模式跳过同队队友，直接穿友命中 Boss）
	for actor_value: Variant in _actors:
		var actor: Player = actor_value as Player
		if actor == null or not is_instance_valid(actor) or not actor.alive or actor == _shooter:
			continue
		if actor.co_op_ally_team and _shooter is Player and (_shooter as Player).co_op_ally_team:
			continue
		if global_position.distance_to(actor.global_position) <= HIT_RADIUS_PX:
			actor.set_pending_attacker(_shooter, false)
			actor.take_damage()
			_start_burst()
			return

	# 2) 检查当前格子地形与炸弹（若命中 Boss 合作突袭本体则造成炎爆伤害）
	var cell: Vector2i = _board.global_to_grid(global_position)
	if not _board.grid.is_inside(cell):
		_start_burst()
		return
	if _tokens != null and _tokens.has_boss_at(cell):
		_tokens.notify_boss_weapon_hit(_shooter, &"fireball", global_position)
		_start_burst()
		return
	var cell_type: int = _board.grid.get_cell(cell)
	if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cell):
		_start_burst()
		return
	if cell_type == Grid.CellType.CRATE:
		_board.grid.set_cell(cell, Grid.CellType.FLOOR)
		_board.sync_grid()
		if _tokens != null:
			_tokens.spawn_crate_break_at(cell)
		Events.crate_destroyed.emit(cell)
		_start_burst()
		return
	if _tokens != null:
		var hit_token: Token = _tokens.get_token_at(cell)
		if hit_token != null and not hit_token.exploded:
			_tokens.trigger_token_chain(hit_token)
			_start_burst()
			return


func _start_burst() -> void:
	if _bursting:
		return
	_bursting = true
	_burst_elapsed = 0.0
	queue_redraw()


func _draw() -> void:
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	if _bursting:
		var p: float = clampf(_burst_elapsed / 0.20, 0.0, 1.0)
		var alpha: float = 1.0 - p
		var r: float = (12.0 + 18.0 * p) * tile_scale
		draw_circle(Vector2.ZERO, r * 0.72, Color(1.0, 0.62, 0.24, 0.55 * alpha))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 20, Color(1.0, 0.88, 0.42, 0.90 * alpha), 3.0 * tile_scale, true)
		return

	var back: Vector2 = -_velocity.normalized()
	var pulse: float = 0.90 + 0.14 * sin(_elapsed * 26.0)
	if _cannon_style:
		# 蔷薇花瓣炮台专属：玫瑰金粉樱花瓣彗星炮弹（柔和浪漫又高辨识度）
		draw_line(Vector2.ZERO, back * (30.0 * tile_scale), Color(0.96, 0.44, 0.62, 0.56), 16.0 * tile_scale * pulse, true)
		draw_line(Vector2.ZERO, back * (20.0 * tile_scale), Color(1.0, 0.84, 0.52, 0.90), 9.5 * tile_scale * pulse, true)
		draw_circle(Vector2.ZERO, 13.5 * tile_scale * pulse, Color(0.94, 0.42, 0.60, 0.96))
		draw_circle(Vector2.ZERO, 9.6 * tile_scale * pulse, Color(1.0, 0.86, 0.56, 0.98))
		draw_arc(Vector2.ZERO, 13.5 * tile_scale * pulse, 0.0, TAU, 18, Color(1.0, 0.94, 0.86, 0.92), 2.2 * tile_scale, true)
		draw_circle(Vector2(-2.0, -2.0), 4.6 * tile_scale, Color(1.0, 0.99, 0.96, 1.0))
		return
	# 火焰尾焰
	draw_line(Vector2.ZERO, back * (24.0 * tile_scale), Color(1.0, 0.36, 0.18, 0.55), 14.0 * tile_scale * pulse, true)
	draw_line(Vector2.ZERO, back * (16.0 * tile_scale), Color(1.0, 0.76, 0.26, 0.85), 8.0 * tile_scale * pulse, true)
	# 火球核心
	draw_circle(Vector2.ZERO, 12.0 * tile_scale * pulse, Color(1.0, 0.42, 0.20, 0.92))
	draw_circle(Vector2.ZERO, 8.0 * tile_scale * pulse, Color(1.0, 0.84, 0.32, 0.96))
	draw_circle(Vector2(-1.5, -1.5), 4.2 * tile_scale, Color(1.0, 0.99, 0.90, 0.98))
