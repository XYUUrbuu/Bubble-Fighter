class_name TokenSystem
extends Node2D

signal laser_fired(cells: Array[Vector2i])
signal token_merged(cell: Vector2i)
signal ultimate_cast(actor: Node2D)
signal token_placed(token: Token, placed_by: Node2D)

const TOKEN_SCENE: PackedScene = preload("res://scenes/match/token.tscn")
const CRATE_BREAK_TEXTURES: Array[Texture2D] = [
	preload("res://art/tiles/crate_break_01.png"),
	preload("res://art/tiles/crate_break_02.png"),
	preload("res://art/tiles/crate_break_03.png"),
]
const DIRECTIONS: Array[Vector2i] = [
	Vector2i.LEFT,
	Vector2i.RIGHT,
	Vector2i.UP,
	Vector2i.DOWN,
]

var _board: Board = null
var _actors: Array = []
var _pickups: PickupSystem = null
var _boss_raid: BossRaidSystem = null
var _gimmicks: GimmickSystem = null
var _extra_danger_provider: Callable = Callable()
var _tokens: Array[Token] = []
var _token_cells: Dictionary = {}
var _owner_counts: Dictionary = {}
var _chain_queue: Array[Token] = []
var _queued_tokens: Dictionary = {}
var _resolving_chain: bool = false
var _chain_tokens_count: int = 0
var _chain_crates_count: int = 0
var _chain_doubao_owners: Array[Player] = []
var _last_detonation_pos: Vector2 = Vector2.ZERO
var petal_wind_direction: Vector2i = Vector2i.ZERO
var overload_active: bool = false


func setup(board: Board) -> void:
	_board = board


func set_petal_wind(direction: Vector2i) -> void:
	petal_wind_direction = direction
	if _board == null or _board.grid == null:
		return
	for token: Token in _tokens:
		if not is_instance_valid(token) or token.exploded:
			continue
		if direction == Vector2i.ZERO:
			token.stop_wind_drift(_board)
		elif not token.is_sliding():
			token.start_wind_drift(direction, Constants.GARDEN_EVENT_WIND_SLIDE_CELLS)


func set_overload_active(enabled: bool) -> void:
	overload_active = enabled
	if not enabled:
		return
	for token: Token in _tokens:
		if not is_instance_valid(token) or token.exploded:
			continue
		token.fuse_remaining = minf(token.fuse_remaining, Constants.GARDEN_EVENT_OVERLOAD_FUSE_SECONDS)


func set_actors(actors: Array) -> void:
	_actors = actors


func set_pickup_system(pickups: PickupSystem) -> void:
	_pickups = pickups


func set_extra_danger_provider(provider: Callable) -> void:
	_extra_danger_provider = provider


func set_boss_raid_system(boss_sys: BossRaidSystem) -> void:
	_boss_raid = boss_sys


func set_gimmick_system(gimmicks: GimmickSystem) -> void:
	_gimmicks = gimmicks


func fire_turret_cannonball(shooter: Node2D, from_global: Vector2, direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or not DIRECTIONS.has(direction):
		return false
	var dir_vec: Vector2 = Vector2(direction).normalized()
	var spawn_pos: Vector2 = from_global + dir_vec * (float(Constants.TILE_SIZE) * 0.40)
	var cannonball := FireballProjectile.new()
	add_child(cannonball)
	cannonball.setup(
		_board,
		self,
		_actors,
		shooter,
		spawn_pos,
		dir_vec,
		Constants.TURRET_PROJECTILE_SPEED,
		true
	)
	Audio.play_sfx(&"fireball")
	return true


func has_boss_at(cell: Vector2i) -> bool:
	return _boss_raid != null and _boss_raid.is_boss_cell(cell)


func notify_boss_weapon_hit(shooter: Node2D, weapon_kind: StringName, hit_pos: Vector2) -> void:
	if _boss_raid != null and _boss_raid.is_active():
		_boss_raid.apply_weapon_hit(shooter, weapon_kind, hit_pos)


func destroy_token_at(cell: Vector2i) -> void:
	var token: Token = _token_cells.get(cell) as Token
	if token == null:
		return
	token.exploded = true
	_tokens.erase(token)
	_token_cells.erase(cell)
	_queued_tokens.erase(token)
	_chain_queue.erase(token)
	_owner_counts[token.owner_id] = maxi(int(_owner_counts.get(token.owner_id, 0)) - 1, 0)
	if is_instance_valid(token):
		token.queue_free()


func try_place_token(cell: Vector2i, placed_by: Node2D, blast_range: int, capacity: int) -> bool:
	if _board == null or _board.grid == null or placed_by == null:
		return false
	if not _board.grid.is_walkable(cell) or _token_cells.has(cell):
		return false
	if capacity < 1:
		return false
	var owner_id: int = placed_by.get_instance_id()
	if int(_owner_counts.get(owner_id, 0)) >= capacity:
		return false

	var token := TOKEN_SCENE.instantiate() as Token
	if token == null:
		return false
	token.setup(cell, placed_by, blast_range)
	if overload_active:
		token.fuse_remaining = Constants.GARDEN_EVENT_OVERLOAD_FUSE_SECONDS
	elif placed_by is Player and (placed_by as Player).character_id == &"doubao":
		token.fuse_remaining = Constants.TOKEN_FUSE_SECONDS * Constants.TALENT_DOUBAO_FUSE_MULTIPLIER
	if petal_wind_direction != Vector2i.ZERO:
		token.start_wind_drift(petal_wind_direction, Constants.GARDEN_EVENT_WIND_SLIDE_CELLS)
	add_child(token)
	token.global_position = _board.grid_to_global(cell)
	_tokens.append(token)
	_token_cells[cell] = token
	_owner_counts[owner_id] = int(_owner_counts.get(owner_id, 0)) + 1
	Audio.play_sfx(&"token_place")
	token_placed.emit(token, placed_by)
	return true


func try_place_line_tokens(
	start_cell: Vector2i,
	direction: Vector2i,
	placed_by: Node2D,
	blast_range: int,
	count: int
) -> int:
	if _board == null or _board.grid == null or placed_by == null or count <= 0:
		return 0
	var dir: Vector2i = direction if DIRECTIONS.has(direction) else Vector2i.DOWN
	var owner_id: int = placed_by.get_instance_id()
	var placed: int = 0
	for step: int in range(count):
		var target_cell: Vector2i = start_cell + dir * step
		if not _board.grid.is_walkable(target_cell) or _token_cells.has(target_cell):
			if step == 0:
				continue
			break
		var token := TOKEN_SCENE.instantiate() as Token
		if token == null:
			break
		token.setup(target_cell, placed_by, blast_range)
		if overload_active:
			token.fuse_remaining = Constants.GARDEN_EVENT_OVERLOAD_FUSE_SECONDS
		elif placed_by is Player and (placed_by as Player).character_id == &"doubao":
			token.fuse_remaining = Constants.TOKEN_FUSE_SECONDS * Constants.TALENT_DOUBAO_FUSE_MULTIPLIER
		if petal_wind_direction != Vector2i.ZERO:
			token.start_wind_drift(petal_wind_direction, Constants.GARDEN_EVENT_WIND_SLIDE_CELLS)
		add_child(token)
		token.global_position = _board.grid_to_global(target_cell)
		_tokens.append(token)
		_token_cells[target_cell] = token
		_owner_counts[owner_id] = int(_owner_counts.get(owner_id, 0)) + 1
		placed += 1
	if placed > 0:
		Audio.play_sfx(&"token_place")
	return placed


func try_push_from(pushed_by: Node2D, from_cell: Vector2i, direction: Vector2i) -> bool:
	return try_kick_token(pushed_by, from_cell, direction)


func try_kick_token(kicked_by: Node2D, from_cell: Vector2i, direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or kicked_by == null:
		return false
	if not DIRECTIONS.has(direction):
		return false

	var adjacent_cell: Vector2i = from_cell + direction
	var token: Token = _token_cells.get(adjacent_cell) as Token
	return try_kick_token_node(kicked_by, token, direction)


func try_kick_token_node(kicked_by: Node2D, token: Token, direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or kicked_by == null:
		return false
	if not DIRECTIONS.has(direction):
		return false
	if token == null or not is_instance_valid(token) or token.exploded or token.is_sliding():
		return false
	var next_cell: Vector2i = token.cell + direction
	var merge_target: Token = _token_cells.get(next_cell) as Token
	if merge_target != null and merge_target != token and not merge_target.exploded:
		_merge_tokens(token, merge_target, kicked_by)
		return true
	if not _can_slide_into(next_cell, token):
		return false
	token.placed_by = kicked_by
	token.start_slide(direction)
	Audio.play_sfx(&"push")
	return true


func try_place_ghost_token(cell: Vector2i, owner_node: Node2D) -> Token:
	if _board == null or _board.grid == null or owner_node == null:
		return null
	if not _board.grid.is_walkable(cell) or _token_cells.has(cell):
		return null
	var token: Token = TOKEN_SCENE.instantiate() as Token
	token.setup(cell, owner_node, Constants.GHOST_BOMB_RANGE)
	if overload_active:
		token.fuse_remaining = Constants.GARDEN_EVENT_OVERLOAD_FUSE_SECONDS
	if petal_wind_direction != Vector2i.ZERO:
		token.start_wind_drift(petal_wind_direction, Constants.GARDEN_EVENT_WIND_SLIDE_CELLS)
	add_child(token)
	token.global_position = _board.grid_to_global(cell)
	token.mark_as_ghost_bomb()
	_tokens.append(token)
	_token_cells[cell] = token
	_owner_counts[token.owner_id] = int(_owner_counts.get(token.owner_id, 0)) + 1
	Audio.play_sfx(&"token_place")
	return token


func find_kickable_token_ahead(actor: Node2D, world_pos: Vector2, direction: Vector2i) -> Token:
	if _board == null or _board.grid == null or not DIRECTIONS.has(direction):
		return null
	var dir_vec: Vector2 = Vector2(direction)
	var perp_vec: Vector2 = Vector2(-dir_vec.y, dir_vec.x)
	var best_token: Token = null
	var best_score: float = INF
	var max_forward: float = float(Constants.TILE_SIZE) * 1.45
	var max_perp: float = Constants.TOKEN_KICK_ALIGN_TOLERANCE_PX
	for token: Token in _tokens:
		if not is_instance_valid(token) or token.exploded or token.is_sliding():
			continue
		if not token.blocks_actor(actor):
			continue
		var delta: Vector2 = token.global_position - world_pos
		var forward_dist: float = delta.dot(dir_vec)
		var perp_dist: float = absf(delta.dot(perp_vec))
		if forward_dist <= 0.0 or forward_dist > max_forward or perp_dist > max_perp:
			continue
		var score: float = forward_dist + perp_dist * 1.2
		if score < best_score:
			best_score = score
			best_token = token
	return best_token


func try_push_stone(_pushed_by: Node2D, _from_cell: Vector2i, _direction: Vector2i) -> bool:
	# 可推动石块玩法已按用户需求移除，仅保留踢弹滑行与地图特色建筑交互。
	return false


func blow_nearby_tokens(caster: Node2D, center_cell: Vector2i, direction: Vector2i, radius_cells: int = 5) -> int:
	if _board == null or _board.grid == null or not DIRECTIONS.has(direction):
		return 0
	var blown: int = 0
	for token: Token in _tokens.duplicate():
		if not is_instance_valid(token) or token.exploded or token.is_sliding():
			continue
		var diff: Vector2i = token.cell - center_cell
		var dist: int = absi(diff.x) + absi(diff.y)
		if dist > radius_cells:
			continue
		if _can_slide_into(token.cell + direction, token):
			if caster != null:
				token.placed_by = caster
			token.start_slide(direction)
			blown += 1
		else:
			token.start_wind_drift(direction, 2)
			blown += 1
	if blown > 0:
		Audio.play_sfx(&"push")
	return blown


func fire_laser(shooter: Node2D, from_cell: Vector2i, direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or shooter == null:
		return false
	if not DIRECTIONS.has(direction):
		return false

	var hit_cells: Array[Vector2i] = []
	var end_cell: Vector2i = from_cell
	var crate_hit: bool = false
	var step: int = 1
	while true:
		var cell: Vector2i = from_cell + direction * step
		if not _board.grid.is_inside(cell):
			break
		var cell_type: int = _board.grid.get_cell(cell)
		if _boss_raid != null and _boss_raid.is_boss_cell(cell):
			end_cell = cell
			_boss_raid.apply_weapon_hit(shooter, &"laser", _board.grid_to_global(cell))
			break
		if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cell):
			break
		hit_cells.append(cell)
		end_cell = cell
		if cell_type == Grid.CellType.CRATE:
			_board.grid.set_cell(cell, Grid.CellType.FLOOR)
			_spawn_crate_break(cell)
			Events.crate_destroyed.emit(cell)
			crate_hit = true
			break
		var hit_token: Token = _token_cells.get(cell) as Token
		if hit_token != null and not hit_token.exploded:
			_enqueue_token(hit_token)
		step += 1

	if crate_hit:
		_board.sync_grid()

	# 路径上的所有其他存活角色全部受到激光伤害（护盾可抵挡）。
	for actor_value: Variant in _actors:
		var actor: Player = actor_value as Player
		if actor == null or not is_instance_valid(actor) or not actor.alive or actor == shooter:
			continue
		if hit_cells.has(actor.grid_position):
			actor.set_pending_attacker(shooter, false)
			actor.take_damage()

	var start_pos: Vector2 = shooter.global_position + Vector2(direction) * (float(Constants.TILE_SIZE) * 0.25)
	var end_pos: Vector2 = _board.grid_to_global(end_cell) + Vector2(direction) * (float(Constants.TILE_SIZE) * 0.42)
	var beam := LaserBeam.new()
	add_child(beam)
	beam.setup(start_pos, end_pos)

	Audio.play_sfx(&"laser")
	laser_fired.emit(hit_cells)
	if not _chain_queue.is_empty():
		_resolve_chain()

	return true


func fire_freeze_ray(shooter: Node2D, from_cell: Vector2i, direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or shooter == null:
		return false
	if not DIRECTIONS.has(direction):
		return false

	var hit_cells: Array[Vector2i] = []
	var end_cell: Vector2i = from_cell
	var crate_hit: bool = false
	for step: int in range(1, Constants.FREEZE_RANGE_CELLS + 1):
		var cell: Vector2i = from_cell + direction * step
		if not _board.grid.is_inside(cell):
			break
		var cell_type: int = _board.grid.get_cell(cell)
		if _boss_raid != null and _boss_raid.is_boss_cell(cell):
			end_cell = cell
			_boss_raid.apply_weapon_hit(shooter, &"freeze", _board.grid_to_global(cell))
			break
		if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cell):
			break
		hit_cells.append(cell)
		end_cell = cell
		if cell_type == Grid.CellType.CRATE:
			_board.grid.set_cell(cell, Grid.CellType.FLOOR)
			_spawn_crate_break(cell)
			Events.crate_destroyed.emit(cell)
			crate_hit = true
			break
		var hit_token: Token = _token_cells.get(cell) as Token
		if hit_token != null and not hit_token.exploded:
			_enqueue_token(hit_token)

	if crate_hit:
		_board.sync_grid()

	for actor_value: Variant in _actors:
		var actor: Player = actor_value as Player
		if actor == null or not is_instance_valid(actor) or not actor.alive or actor == shooter:
			continue
		if hit_cells.has(actor.grid_position):
			actor.set_pending_attacker(shooter, false)
			var dealt_damage: bool = actor.take_damage()
			if dealt_damage and actor.alive:
				actor.apply_freeze(Constants.FREEZE_DURATION_SECONDS)

	var start_pos: Vector2 = shooter.global_position + Vector2(direction) * (float(Constants.TILE_SIZE) * 0.25)
	var end_pos: Vector2 = _board.grid_to_global(end_cell) + Vector2(direction) * (float(Constants.TILE_SIZE) * 0.42)
	var beam := LaserBeam.new()
	add_child(beam)
	beam.setup(start_pos, end_pos, Color(0.32, 0.68, 1.0), Color(0.68, 0.94, 1.0))

	Audio.play_sfx(&"freeze")
	laser_fired.emit(hit_cells)
	if not _chain_queue.is_empty():
		_resolve_chain()

	return true


func fire_fireball_spread(shooter: Node2D, from_global: Vector2, direction: Vector2i) -> bool:
	if _board == null or _board.grid == null or shooter == null:
		return false
	if not DIRECTIONS.has(direction):
		return false

	var base_dir: Vector2 = Vector2(direction).normalized()
	var spread_rad: float = deg_to_rad(Constants.FIREBALL_SPREAD_DEG)
	for angle_offset: float in [-spread_rad, 0.0, spread_rad]:
		var dir_vec: Vector2 = base_dir.rotated(angle_offset)
		var spawn_pos: Vector2 = from_global + dir_vec * (float(Constants.TILE_SIZE) * 0.38)
		var fireball := FireballProjectile.new()
		add_child(fireball)
		fireball.setup(_board, self, _actors, shooter, spawn_pos, dir_vec)

	Audio.play_sfx(&"fireball")
	var empty_cells: Array[Vector2i] = []
	laser_fired.emit(empty_cells)
	return true


func fire_cross_fireballs(shooter: Node2D, from_global: Vector2) -> bool:
	if _board == null or _board.grid == null or shooter == null:
		return false
	for dir_i: Vector2i in DIRECTIONS:
		var dir_vec: Vector2 = Vector2(dir_i).normalized()
		var spawn_pos: Vector2 = from_global + dir_vec * (float(Constants.TILE_SIZE) * 0.36)
		var fireball := FireballProjectile.new()
		add_child(fireball)
		fireball.setup(_board, self, _actors, shooter, spawn_pos, dir_vec)
	Audio.play_sfx(&"fireball")
	var empty_cells: Array[Vector2i] = []
	laser_fired.emit(empty_cells)
	return true


func detonate_owner_tokens(owner_node: Node2D) -> int:
	if _board == null or _board.grid == null or owner_node == null:
		return 0
	var oid: int = owner_node.get_instance_id()
	var targets: Array[Token] = []
	for token: Token in _tokens:
		if is_instance_valid(token) and not token.exploded and token.owner_id == oid:
			targets.append(token)
	if targets.is_empty():
		return 0
	for token: Token in targets:
		token.stop_slide(_board)
		token.stop_wind_drift(_board)
		_enqueue_token(token)
	if not _chain_queue.is_empty():
		_resolve_chain()

	return targets.size()


func repel_nearby_tokens(caster: Node2D, center_cell: Vector2i, radius_cells: int = 2) -> int:
	if _board == null or _board.grid == null:
		return 0
	var pushed: int = 0
	for token: Token in _tokens.duplicate():
		if not is_instance_valid(token) or token.exploded or token.is_sliding():
			continue
		var diff: Vector2i = token.cell - center_cell
		var dist: int = absi(diff.x) + absi(diff.y)
		if dist == 0 or dist > radius_cells:
			continue
		var push_dir: Vector2i
		if absi(diff.x) >= absi(diff.y):
			push_dir = Vector2i.RIGHT if diff.x > 0 else Vector2i.LEFT
		else:
			push_dir = Vector2i.DOWN if diff.y > 0 else Vector2i.UP
		var next_cell: Vector2i = token.cell + push_dir
		if _can_slide_into(next_cell, token):
			token.placed_by = caster
			token.start_slide(push_dir)
			pushed += 1
	if pushed > 0:
		Audio.play_sfx(&"push")
	return pushed


func spawn_ultimate_mega_token(owner_node: Node2D, start_cell: Vector2i, direction: Vector2i) -> Token:
	if _board == null or _board.grid == null or owner_node == null:
		return null
	var dir: Vector2i = direction if DIRECTIONS.has(direction) else Vector2i.DOWN
	var spawn_cell: Vector2i = start_cell
	if _token_cells.has(spawn_cell) or not _board.grid.is_walkable(spawn_cell):
		var ahead: Vector2i = start_cell + dir
		if _board.grid.is_walkable(ahead) and not _token_cells.has(ahead):
			spawn_cell = ahead
		else:
			return null
	var token := TOKEN_SCENE.instantiate() as Token
	if token == null:
		return null
	token.setup(spawn_cell, owner_node, 7)
	add_child(token)
	token.global_position = _board.grid_to_global(spawn_cell)
	token.upgrade_to_mega(7, owner_node)
	_tokens.append(token)
	_token_cells[spawn_cell] = token
	var oid: int = owner_node.get_instance_id()
	_owner_counts[oid] = int(_owner_counts.get(oid, 0)) + 1
	if _can_slide_into(spawn_cell + dir, token):
		token.start_slide(dir)
	Audio.play_sfx(&"fuse_merge")
	token_merged.emit(spawn_cell)
	return token


func spawn_short_fuse_token(
	owner_node: Node2D,
	cell: Vector2i,
	blast_range: int,
	fuse_sec: float = 1.1,
	is_cluster: bool = false
) -> Token:
	if _board == null or _board.grid == null or owner_node == null:
		return null
	if not _board.grid.is_walkable(cell) or _token_cells.has(cell):
		return null
	var token := TOKEN_SCENE.instantiate() as Token
	if token == null:
		return null
	token.setup(cell, owner_node, blast_range)
	token.fuse_remaining = fuse_sec
	add_child(token)
	token.global_position = _board.grid_to_global(cell)
	if is_cluster:
		token.mark_as_doubao_cluster()
	_tokens.append(token)
	_token_cells[cell] = token
	var oid: int = owner_node.get_instance_id()
	_owner_counts[oid] = int(_owner_counts.get(oid, 0)) + 1
	Audio.play_sfx(&"token_place")
	return token


func spawn_crate_break_at(cell: Vector2i) -> void:
	_spawn_crate_break(cell)


func trigger_token_chain(token: Token) -> void:
	if token == null or not is_instance_valid(token) or token.exploded:
		return
	_enqueue_token(token)
	if not _chain_queue.is_empty():
		_resolve_chain()



func has_token(cell: Vector2i) -> bool:
	return _token_cells.has(cell)


func get_token_at(cell: Vector2i) -> Token:
	return _token_cells.get(cell) as Token


func is_blocking_token_for(cell: Vector2i, actor: Node2D) -> bool:
	var token: Token = _token_cells.get(cell) as Token
	if token == null or not is_instance_valid(token):
		return false
	return token.blocks_actor(actor)


func get_active_tokens() -> Array[Token]:
	return _tokens


func sync_token_cell(token: Token, new_cell: Vector2i) -> bool:
	if token == null or not is_instance_valid(token) or not _tokens.has(token):
		return false
	if _token_cells.has(new_cell):
		return false

	_token_cells.erase(token.cell)
	_token_cells[new_cell] = token
	token.cell = new_cell
	return true


func get_active_token_count(placed_by: Node2D) -> int:
	if placed_by == null:
		return 0
	return int(_owner_counts.get(placed_by.get_instance_id(), 0))


func get_danger_cells() -> Dictionary:
	var danger_cells: Dictionary = {}
	if _board == null or _board.grid == null:
		return danger_cells

	var token_times: Dictionary = {}
	var pending_tokens: Array[Token] = []
	for token in _tokens:
		if token.exploded:
			continue
		token_times[token] = token.fuse_remaining
		pending_tokens.append(token)

	while not pending_tokens.is_empty():
		var token: Token = pending_tokens.pop_front()
		if token.exploded or not token_times.has(token):
			continue
		var fuse_time: float = float(token_times[token])
		var origin_cells: Array[Vector2i] = [token.cell]
		# 若炸弹正在高速滑行，额外预测其沿途路径与停止落点的爆炸危险，帮助 AI 主动规避飞雷。
		if token.is_sliding():
			var slide_cursor: Vector2i = token.cell
			var slide_steps: int = 0
			var max_steps: int = maxi(_board.grid.size.x, _board.grid.size.y)
			while slide_steps < max_steps:
				var next_slide: Vector2i = slide_cursor + token.slide_direction
				if not _board.grid.is_walkable(next_slide):
					break
				var blocker: Token = _token_cells.get(next_slide) as Token
				if blocker != null and blocker != token:
					_record_danger_cell(danger_cells, next_slide, minf(fuse_time, Constants.MEGA_TOKEN_FUSE_SECONDS))
					break
				slide_cursor = next_slide
				slide_steps += 1
				_record_danger_cell(danger_cells, slide_cursor, fuse_time)
			if slide_cursor != token.cell:
				origin_cells.append(slide_cursor)

		var arm_length: int = floori(float(token.blast_range - 1) / 2.0)
		for origin_cell: Vector2i in origin_cells:
			_record_danger_cell(danger_cells, origin_cell, fuse_time)
			for direction in DIRECTIONS:
				for distance in range(1, arm_length + 1):
					var blast_cell: Vector2i = origin_cell + direction * distance
					var cell_type: int = _board.grid.get_cell(blast_cell)
					if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(blast_cell):
						break
					_record_danger_cell(danger_cells, blast_cell, fuse_time)
					if cell_type == Grid.CellType.CRATE and not token.is_mega:
						break

					var chained_token := _token_cells.get(blast_cell) as Token
					if chained_token != null and token_times.has(chained_token):
						if fuse_time < float(token_times[chained_token]):
							token_times[chained_token] = fuse_time
							pending_tokens.append(chained_token)

	if _extra_danger_provider.is_valid():
		var extra: Variant = _extra_danger_provider.call()
		if extra is Dictionary:
			for cell_value: Variant in (extra as Dictionary).keys():
				var extra_cell: Vector2i = Vector2i(cell_value)
				_record_danger_cell(danger_cells, extra_cell, float((extra as Dictionary)[cell_value]))

	return danger_cells


func _physics_process(delta: float) -> void:
	if _board == null or _board.grid == null:
		return

	for token in _tokens:
		token.update_owner_passage(_board, _actors)
		if token.exploded or _queued_tokens.has(token):
			continue
		if token.is_sliding():
			_advance_sliding_token(token, delta)
		elif token.is_wind_drifting():
			_advance_wind_token(token, delta)
		token.fuse_remaining = maxf(token.fuse_remaining - delta, 0.0)
		if token.fuse_remaining <= 0.0:
			token.stop_slide(_board)
			token.stop_wind_drift(_board)
			_enqueue_token(token)

	if not _chain_queue.is_empty():
		_resolve_chain()
	queue_redraw()


func _draw() -> void:
	# 细节手感：为即将引爆（≤ 0.7s）或巨型 Token 在地面绘制柔和半透明精准十字爆炸预览光带，让玩家清晰预判爆炸边界！
	if _board == null or _board.grid == null or _tokens.is_empty():
		return
	var tile: float = float(Constants.TILE_SIZE)
	for token: Token in _tokens:
		if not is_instance_valid(token) or token.exploded:
			continue
		var show_preview: bool = token.fuse_remaining <= Constants.TOKEN_URGENT_FUSE_SECONDS or token.is_mega
		if not show_preview:
			continue
		var urgency: float = clampf(1.0 - token.fuse_remaining / maxf(Constants.TOKEN_URGENT_FUSE_SECONDS, 0.1), 0.0, 1.0)
		var base_a: float = 0.14 + 0.18 * urgency
		var fill_col := Color(1.0, 0.56, 0.24, base_a) if not token.is_mega else Color(1.0, 0.80, 0.22, base_a + 0.06)
		var edge_col := Color(1.0, 0.42, 0.18, base_a * 1.9)
		var arm_len: int = floori(float(token.blast_range - 1) / 2.0)
		var preview_cells: Array[Vector2i] = [token.cell]
		for dir: Vector2i in DIRECTIONS:
			for dist: int in range(1, arm_len + 1):
				var bc: Vector2i = token.cell + dir * dist
				var ct: int = _board.grid.get_cell(bc)
				if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(bc):
					break
				preview_cells.append(bc)
				if ct == Grid.CellType.CRATE and not token.is_mega:
					break
		for pc: Vector2i in preview_cells:
			var lp: Vector2 = to_local(_board.grid_to_global(pc))
			var rect := Rect2(lp - Vector2(tile * 0.46, tile * 0.46), Vector2(tile * 0.92, tile * 0.92))
			draw_rect(rect, fill_col, true)
			draw_rect(rect, edge_col, false, 1.2)


func _advance_sliding_token(token: Token, delta: float) -> void:
	var remaining_dist: float = Constants.TOKEN_SLIDE_SPEED * delta
	while remaining_dist > 0.0 and token.is_sliding() and not token.exploded:
		var next_cell: Vector2i = token.cell + token.slide_direction
		if _boss_raid != null and _boss_raid.is_boss_cell(next_cell):
			token.was_kicked_into_boss = true
			token.stop_slide(_board)
			_enqueue_token(token)
			return
		var merge_target: Token = _token_cells.get(next_cell) as Token
		if merge_target != null and merge_target != token and not merge_target.exploded:
			_merge_tokens(token, merge_target, token.placed_by)
			return
		if not _can_slide_into(next_cell, token):
			token.stop_slide(_board)
			return
		var target_pos: Vector2 = _board.grid_to_global(next_cell)
		var dist_to_next: float = token.global_position.distance_to(target_pos)
		if dist_to_next <= remaining_dist:
			token.global_position = target_pos
			remaining_dist -= dist_to_next
			if not sync_token_cell(token, next_cell):
				token.stop_slide(_board)
				return
			# 抵达新格中心后立即预检下一格：撞上 Boss 立刻触发踢弹/巨弹破甲瞬爆；撞上炸弹触发合体！
			var ahead_cell: Vector2i = token.cell + token.slide_direction
			if _boss_raid != null and _boss_raid.is_boss_cell(ahead_cell):
				token.was_kicked_into_boss = true
				token.stop_slide(_board)
				_enqueue_token(token)
				return
			var ahead_token: Token = _token_cells.get(ahead_cell) as Token
			if ahead_token != null and ahead_token != token and not ahead_token.exploded:
				_merge_tokens(token, ahead_token, token.placed_by)
				return
			if not _can_slide_into(ahead_cell, token):
				token.stop_slide(_board)
				return
		else:
			token.global_position = token.global_position.move_toward(target_pos, remaining_dist)
			remaining_dist = 0.0


func _advance_wind_token(token: Token, delta: float) -> void:
	var remaining_dist: float = Constants.GARDEN_EVENT_WIND_SPEED * delta
	while remaining_dist > 0.0 and token.is_wind_drifting() and not token.exploded and not token.is_sliding():
		var next_cell: Vector2i = token.cell + token.wind_direction
		if not _can_slide_into(next_cell, token):
			token.stop_wind_drift(_board)
			return
		var target_pos: Vector2 = _board.grid_to_global(next_cell)
		var dist_to_next: float = token.global_position.distance_to(target_pos)
		if dist_to_next <= remaining_dist:
			token.global_position = target_pos
			remaining_dist -= dist_to_next
			if not sync_token_cell(token, next_cell):
				token.stop_wind_drift(_board)
				return
			token.wind_steps_remaining -= 1
			if token.wind_steps_remaining <= 0:
				token.stop_wind_drift(_board)
				return
			if not _can_slide_into(token.cell + token.wind_direction, token):
				token.stop_wind_drift(_board)
				return
		else:
			token.global_position = token.global_position.move_toward(target_pos, remaining_dist)
			remaining_dist = 0.0


func _merge_tokens(sliding_token: Token, target_token: Token, merged_by: Node2D) -> void:
	sliding_token.exploded = true
	_tokens.erase(sliding_token)
	if _token_cells.get(sliding_token.cell) == sliding_token:
		_token_cells.erase(sliding_token.cell)
	_owner_counts[sliding_token.owner_id] = maxi(int(_owner_counts.get(sliding_token.owner_id, 0)) - 1, 0)

	var merged_range: int = maxi(sliding_token.blast_range, target_token.blast_range) + Constants.MEGA_TOKEN_RANGE_BONUS
	target_token.upgrade_to_mega(merged_range, merged_by)
	sliding_token.queue_free()

	Audio.play_sfx(&"fuse_merge")
	Events.floating_text_requested.emit(target_token.global_position, "巨型合体!", Color(1.0, 0.86, 0.24))
	token_merged.emit(target_token.cell)


func _can_slide_into(cell: Vector2i, moving_token: Token) -> bool:
	if not _board.grid.is_walkable(cell):
		return false
	var existing: Token = _token_cells.get(cell) as Token
	if existing != null and existing != moving_token:
		return false
	for actor in _actors:
		if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return false
	return true


func _can_push_into(cell: Vector2i) -> bool:
	if not _board.grid.is_walkable(cell) or _token_cells.has(cell):
		return false
	for actor in _actors:
		if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return false
	return true


func _record_danger_cell(danger_cells: Dictionary, cell: Vector2i, fuse_time: float) -> void:
	if not danger_cells.has(cell) or fuse_time < float(danger_cells[cell]):
		danger_cells[cell] = fuse_time


func _enqueue_token(token: Token) -> void:
	if token.exploded or _queued_tokens.has(token):
		return
	_queued_tokens[token] = true
	_chain_queue.append(token)


func _resolve_chain() -> void:
	if _resolving_chain:
		return
	_resolving_chain = true
	_chain_tokens_count = 0
	_chain_crates_count = 0
	_chain_doubao_owners.clear()
	while not _chain_queue.is_empty():
		var token: Token = _chain_queue.pop_front()
		_queued_tokens.erase(token)
		if token.exploded:
			continue
		_detonate_token(token)
	_resolving_chain = false
	_board.sync_grid()
	if _chain_tokens_count >= 2:
		Events.floating_text_requested.emit(
			_last_detonation_pos + Vector2(0.0, -26.0),
			"🔥 ×%d 连锁爆破!" % _chain_tokens_count,
			Color(1.0, 0.62, 0.22)
		)
		# 豆包专属被动「元气连爆回能」：触发 ≥2 弹连锁爆破时额外回复终极技充能！
		for db_owner: Player in _chain_doubao_owners:
			if is_instance_valid(db_owner) and db_owner.alive and not db_owner.sky_drop_mode:
				db_owner.add_ultimate_charge(Constants.TALENT_DOUBAO_CHAIN_ULT_BONUS)
				Events.floating_text_requested.emit(
					db_owner.global_position + Vector2(0.0, -34.0),
					"✦ 元气连爆 +%d%%!" % roundi(Constants.TALENT_DOUBAO_CHAIN_ULT_BONUS),
					Color(1.0, 0.86, 0.26)
				)
	elif _chain_crates_count >= 3:
		Events.floating_text_requested.emit(
			_last_detonation_pos + Vector2(0.0, -24.0),
			"✦ ×%d 连清木箱!" % _chain_crates_count,
			Color(1.0, 0.86, 0.34)
		)


func _detonate_token(token: Token) -> void:
	token.exploded = true
	_chain_tokens_count += 1
	if token.placed_by is Player and is_instance_valid(token.placed_by):
		var owner_p: Player = token.placed_by as Player
		if owner_p.character_id == &"doubao" and not _chain_doubao_owners.has(owner_p):
			_chain_doubao_owners.append(owner_p)
	_last_detonation_pos = _board.grid_to_global(token.cell)
	_tokens.erase(token)
	_token_cells.erase(token.cell)
	_owner_counts[token.owner_id] = maxi(int(_owner_counts.get(token.owner_id, 0)) - 1, 0)

	var blast_cells: Array[Vector2i] = [token.cell]
	var hit_boss: bool = false
	var boss_hit_pos: Vector2 = Vector2.ZERO
	_spawn_explosion(token.cell, Explosion.Piece.CENTER, Vector2i.ZERO)
	var arm_length: int = floori(float(token.blast_range - 1) / 2.0)
	for direction in DIRECTIONS:
		for distance in range(1, arm_length + 1):
			var blast_cell: Vector2i = token.cell + direction * distance
			if _boss_raid != null and _boss_raid.is_boss_cell(blast_cell):
				hit_boss = true
				boss_hit_pos = _board.grid_to_global(blast_cell)
				_spawn_explosion(blast_cell, Explosion.Piece.END, direction)
				break
			var cell_type: int = _board.grid.get_cell(blast_cell)
			if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(blast_cell):
				break

			blast_cells.append(blast_cell)
			var stops_at_crate: bool = cell_type == Grid.CellType.CRATE and not token.is_mega
			var is_end: bool = distance == arm_length or stops_at_crate
			var piece: int = Explosion.Piece.END if is_end else Explosion.Piece.ARM
			_spawn_explosion(blast_cell, piece, direction)
			if cell_type == Grid.CellType.CRATE:
				_chain_crates_count += 1
				if token.placed_by is Player and is_instance_valid(token.placed_by):
					(token.placed_by as Player).add_ultimate_charge(Constants.ULTIMATE_CRATE_CHARGE)
				_board.grid.set_cell(blast_cell, Grid.CellType.FLOOR)
				_spawn_crate_break(blast_cell)
				Events.crate_destroyed.emit(blast_cell)
				if not token.is_mega:
					break

			var chained_token := _token_cells.get(blast_cell) as Token
			if chained_token != null:
				_enqueue_token(chained_token)

	if hit_boss and _boss_raid != null:
		_boss_raid.apply_explosion_hit(token.placed_by, token.is_mega, token.was_kicked_into_boss, boss_hit_pos, token.is_doubao_cluster)
	for actor_value: Variant in _actors:
		var actor: Player = actor_value as Player
		if actor != null and is_instance_valid(actor) and actor.alive and blast_cells.has(actor.grid_position):
			actor.set_pending_attacker(token.placed_by, token.is_ghost_bomb)
	if _gimmicks != null:
		_gimmicks.on_explosion_blast(blast_cells, token.placed_by)
	Events.explosion_resolved.emit(blast_cells)
	token.queue_free()


func _spawn_explosion(cell: Vector2i, piece: int, direction: Vector2i) -> void:
	var explosion := Explosion.new()
	explosion.setup(piece, direction)
	add_child(explosion)
	explosion.global_position = _board.grid_to_global(cell)


func _spawn_crate_break(cell: Vector2i) -> void:
	var vfx := CrateBreakVfx.new()
	var crate_tint := Color(0.94, 0.72, 0.36)
	if _board != null and _board.map_info.has("accent_color"):
		crate_tint = (_board.map_info["accent_color"] as Color).lerp(Color(0.96, 0.78, 0.42), 0.45)
	vfx.setup(crate_tint)
	add_child(vfx)
	vfx.global_position = _board.grid_to_global(cell)

	var frames: SpriteFrames = SpriteFrames.new()
	frames.add_animation(&"break")
	frames.set_animation_loop(&"break", false)
	frames.set_animation_speed(&"break", 14.0)
	for texture: Texture2D in CRATE_BREAK_TEXTURES:
		frames.add_frame(&"break", texture)
	var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
	sprite.z_index = 20
	sprite.scale = Vector2.ONE * (float(Constants.TILE_SIZE) / 64.0)
	sprite.sprite_frames = frames
	sprite.animation = &"break"
	sprite.global_position = _board.grid_to_global(cell)
	add_child(sprite)
	sprite.animation_finished.connect(sprite.queue_free)
	sprite.play()