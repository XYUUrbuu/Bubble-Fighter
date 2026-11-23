class_name Board
extends Node2D

const GRASS_A: Texture2D = preload("res://art/tiles/tile_grass_01.png")
const GRASS_B: Texture2D = preload("res://art/tiles/tile_grass_02.png")
const STONE_A: Texture2D = preload("res://art/tiles/tile_stone_01.png")
const STONE_B: Texture2D = preload("res://art/tiles/tile_stone_02.png")
const BORDER_WALL: Texture2D = preload("res://art/tiles/wall_border.png")
const INNER_WALL: Texture2D = preload("res://art/tiles/wall_pillar.png")
const FALLING_STONE: Texture2D = preload("res://art/gimmicks/falling_stone.png")
const CRATE: Texture2D = preload("res://art/tiles/crate_intact.png")
const STONE_BLOCK: Texture2D = preload("res://art/gimmicks/stone_block_idle.png")
const TILE_THEMES: Dictionary = {
	&"garden": {
		"border": preload("res://art/tiles/wall_border.png"),
		"pillar": preload("res://art/tiles/wall_pillar.png"),
		"crate": preload("res://art/tiles/crate_intact.png"),
	},
	&"rose": {
		"border": preload("res://art/tiles/wall_border_rose.png"),
		"pillar": preload("res://art/tiles/wall_pillar_rose.png"),
		"crate": preload("res://art/tiles/crate_rose.png"),
	},
	&"nursery": {
		"border": preload("res://art/tiles/wall_border_nursery.png"),
		"pillar": preload("res://art/tiles/wall_pillar_nursery.png"),
		"crate": preload("res://art/tiles/crate_nursery.png"),
	},
	&"starleaf": {
		"border": preload("res://art/tiles/wall_border_starleaf.png"),
		"pillar": preload("res://art/tiles/wall_pillar_starleaf.png"),
		"crate": preload("res://art/tiles/crate_starleaf.png"),
	},
}
const PORTAL_FRAMES = [
	preload("res://art/gimmicks/portal_01.png"),
	preload("res://art/gimmicks/portal_02.png"),
	preload("res://art/gimmicks/portal_03.png"),
]
const CONVEYOR_FRAMES = [
	preload("res://art/gimmicks/conveyor_01.png"),
	preload("res://art/gimmicks/conveyor_02.png"),
	preload("res://art/gimmicks/conveyor_03.png"),
]
const BOOST_FRAMES = [
	preload("res://art/gimmicks/boost_01.png"),
	preload("res://art/gimmicks/boost_02.png"),
	preload("res://art/gimmicks/boost_03.png"),
]
const GATE_OPEN: Texture2D = preload("res://art/gimmicks/gate_open.png")
const GATE_WARNING: Texture2D = preload("res://art/gimmicks/gate_warning.png")
const GATE_CLOSED: Texture2D = preload("res://art/gimmicks/gate_closed.png")
const ANIMATION_INTERVAL: float = 0.15

var map_id: StringName = &"garden_arena"
var map_info: Dictionary = {}
var grid: Grid = null
var _collision_body: StaticBody2D = null
var _animation_elapsed: float = 0.0
var _animation_frame: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	load_map(Session.selected_map_id)


func _process(delta: float) -> void:
	if grid == null:
		return
	_animation_elapsed += delta
	if _animation_elapsed < ANIMATION_INTERVAL:
		return
	_animation_elapsed = fmod(_animation_elapsed, ANIMATION_INTERVAL)
	_animation_frame = (_animation_frame + 1) % PORTAL_FRAMES.size()
	queue_redraw()


func load_map(selected_id: StringName, randomize_layout: bool = true) -> bool:
	var next_info: Dictionary = MapCatalog.get_map_info(selected_id)
	var next_grid: Grid = null
	if not next_info.is_empty():
		next_grid = MapLoader.load_map(next_info.get("path", ""))
	map_id = selected_id
	map_info = {}
	grid = next_grid
	_animation_elapsed = 0.0
	_animation_frame = 0
	if grid == null:
		_clear_collision()
		queue_redraw()
		push_error("Board: 地图加载失败，棋盘保持空白。")
		return false
	map_info = next_info
	if randomize_layout:
		_randomize_obstacles()
	sync_grid()
	return true


func _randomize_obstacles() -> void:
	if grid == null:
		return
	var protected_floor: Dictionary = {}
	var protected_keep: Dictionary = {}

	# 保护四角出生点及其 L 形撤离安全区，避免开局被封死。
	for spawn: Vector2i in grid.spawn_points:
		protected_floor[spawn] = true
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n1: Vector2i = spawn + dir
			if _is_interior(n1):
				protected_floor[n1] = true
			var n2: Vector2i = spawn + dir * 2
			if _is_interior(n2):
				protected_floor[n2] = true

	# 保护地图机关所在格及传送带出口/滑门相邻格。
	for g_val: Variant in grid.gimmicks.keys():
		var g_cell: Vector2i = Vector2i(g_val)
		protected_floor[g_cell] = true
		var g_info: Dictionary = grid.get_gimmick(g_cell)
		var g_dir: Vector2i = g_info.get("direction", Vector2i.ZERO)
		if g_dir != Vector2i.ZERO and _is_interior(g_cell + g_dir):
			protected_floor[g_cell + g_dir] = true
		if int(g_info.get("type", -1)) == Grid.GimmickType.GATE or int(g_info.get("type", -1)) == Grid.GimmickType.PORTAL:
			for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if _is_interior(g_cell + dir):
					protected_floor[g_cell + dir] = true

	# 保留左上角 (2,2) 石柱与少量原型特征石块作为拐角/推箱锚点。
	if _is_interior(Vector2i(2, 2)) and not protected_floor.has(Vector2i(2, 2)):
		protected_keep[Vector2i(2, 2)] = Grid.CellType.HARD_WALL

	# 统计并清空可随机的内部格，重新进行非工整随机散落。
	var stone_target: int = 0
	var candidates: Array[Vector2i] = []
	for y: int in range(1, grid.size.y - 1):
		for x: int in range(1, grid.size.x - 1):
			var cell := Vector2i(x, y)
			if grid.get_cell(cell) == Grid.CellType.STONE_BLOCK:
				stone_target += 1
			if protected_keep.has(cell):
				grid.set_cell(cell, int(protected_keep[cell]))
				continue
			if protected_floor.has(cell):
				grid.set_cell(cell, Grid.CellType.FLOOR)
				continue
			grid.set_cell(cell, Grid.CellType.FLOOR)
			candidates.append(cell)

	_shuffle_cells(candidates)

	# 1) 非工整随机散落内部硬墙石柱（避免 2x2 实心块且保证全图连通）。
	var pillars_placed: int = 0
	var remaining: Array[Vector2i] = []
	for cell: Vector2i in candidates:
		if pillars_placed < Constants.RANDOM_INNER_PILLAR_COUNT and not _would_form_block2x2(cell):
			grid.set_cell(cell, Grid.CellType.HARD_WALL)
			if _spawns_connected():
				pillars_placed += 1
				continue
			grid.set_cell(cell, Grid.CellType.FLOOR)
		remaining.append(cell)

	# 2) 随机散落地图专属可推石块（同样保证不会堵死出生点与机关连通通道）。
	_shuffle_cells(remaining)
	var stones_placed: int = 0
	var after_stones: Array[Vector2i] = []
	for cell: Vector2i in remaining:
		if stones_placed < stone_target:
			grid.set_cell(cell, Grid.CellType.STONE_BLOCK)
			if _spawns_connected():
				stones_placed += 1
				continue
			grid.set_cell(cell, Grid.CellType.FLOOR)
		after_stones.append(cell)

	# 3) 高密度随机散落可破坏木箱（约 52% 剩余空地）。
	_shuffle_cells(after_stones)
	var crate_target: int = roundi(float(after_stones.size()) * Constants.RANDOM_CRATE_FILL_RATIO)
	for index: int in range(mini(crate_target, after_stones.size())):
		grid.set_cell(after_stones[index], Grid.CellType.CRATE)


func _is_interior(cell: Vector2i) -> bool:
	return cell.x >= 1 and cell.x < grid.size.x - 1 and cell.y >= 1 and cell.y < grid.size.y - 1


func _shuffle_cells(cells: Array[Vector2i]) -> void:
	for i: int in range(cells.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp


func _would_form_block2x2(cell: Vector2i) -> bool:
	for ox: int in [-1, 0]:
		for oy: int in [-1, 0]:
			var solid_count: int = 0
			for dx: int in [0, 1]:
				for dy: int in [0, 1]:
					var check: Vector2i = Vector2i(cell.x + ox + dx, cell.y + oy + dy)
					if check == cell or grid.get_cell(check) == Grid.CellType.HARD_WALL:
						solid_count += 1
			if solid_count >= 4:
				return true
	return false


func _spawns_connected() -> bool:
	if grid.spawn_points.is_empty():
		return true
	var start: Vector2i = grid.spawn_points[0]
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head: int = 0
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = current + dir
			if visited.has(next) or not _is_interior(next):
				continue
			var cell_type: int = grid.get_cell(next)
			if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK:
				continue
			visited[next] = true
			queue.append(next)
	for spawn: Vector2i in grid.spawn_points:
		if not visited.has(spawn):
			return false
	for g_val: Variant in grid.gimmicks.keys():
		if not visited.has(Vector2i(g_val)):
			return false
	return true


func grid_to_local(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * Constants.TILE_SIZE


func grid_to_global(cell: Vector2i) -> Vector2:
	return to_global(grid_to_local(cell))


func global_to_grid(world_position: Vector2) -> Vector2i:
	var local_position: Vector2 = to_local(world_position) / Constants.TILE_SIZE
	return Vector2i(floori(local_position.x), floori(local_position.y))


func sync_grid() -> void:
	if grid == null:
		return
	_rebuild_collision()
	queue_redraw()


func _clear_collision() -> void:
	if _collision_body == null:
		return
	for child in _collision_body.get_children():
		_collision_body.remove_child(child)
		child.queue_free()


func _rebuild_collision() -> void:
	if _collision_body == null:
		_collision_body = StaticBody2D.new()
		_collision_body.collision_layer = 1
		_collision_body.collision_mask = 0
		add_child(_collision_body)
	_clear_collision()
	var tile: float = Constants.TILE_SIZE
	var shape := RectangleShape2D.new()
	shape.size = Vector2(tile, tile)
	for y in range(grid.size.y):
		for x in range(grid.size.x):
			var cell := Vector2i(x, y)
			var cell_type: int = grid.get_cell(cell)
			var blocks_movement: bool = (
				cell_type == Grid.CellType.HARD_WALL
				or cell_type == Grid.CellType.CRATE
				or cell_type == Grid.CellType.STONE_BLOCK
				or grid.is_gate_closed(cell)
			)
			if not blocks_movement:
				continue
			var collision := CollisionShape2D.new()
			collision.shape = shape
			collision.position = grid_to_local(cell)
			_collision_body.add_child(collision)


func get_theme_textures() -> Dictionary:
	var theme_id: StringName = StringName(map_info.get("tile_theme", &"garden"))
	if TILE_THEMES.has(theme_id):
		return TILE_THEMES[theme_id] as Dictionary
	return TILE_THEMES[&"garden"] as Dictionary


func _draw() -> void:
	if grid == null:
		return
	var tile: float = Constants.TILE_SIZE
	var floor_set: StringName = StringName(map_info.get("floor_set", &"grass"))
	var floor_a: Texture2D = GRASS_A if floor_set == &"grass" else STONE_A
	var floor_b: Texture2D = GRASS_B if floor_set == &"grass" else STONE_B
	var floor_tint: Color = map_info.get("floor_tint", Color.WHITE)
	var theme: Dictionary = get_theme_textures()
	var border_tex: Texture2D = theme.get("border", BORDER_WALL) as Texture2D
	var pillar_tex: Texture2D = theme.get("pillar", INNER_WALL) as Texture2D
	var crate_tex: Texture2D = theme.get("crate", CRATE) as Texture2D
	for y in range(grid.size.y):
		for x in range(grid.size.x):
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(x, y) * tile, Vector2(tile, tile))
			# 绘制层级严格遵守：地板底层 -> 地面机关 -> 实体障碍物（防止地面机关盖在障碍物上）。
			var floor_texture: Texture2D = floor_a if (x + y) % 2 == 0 else floor_b
			draw_texture_rect(floor_texture, rect, false, floor_tint)
			_draw_gimmick(cell, rect)
			var obstacle_texture: Texture2D = null
			match grid.get_cell(cell):
				Grid.CellType.HARD_WALL:
					if grid.is_falling_stone(cell):
						obstacle_texture = FALLING_STONE
					else:
						var is_border: bool = x == 0 or y == 0 or x == grid.size.x - 1 or y == grid.size.y - 1
						obstacle_texture = border_tex if is_border else pillar_tex
				Grid.CellType.CRATE:
					obstacle_texture = crate_tex
				Grid.CellType.STONE_BLOCK:
					obstacle_texture = STONE_BLOCK
			if obstacle_texture != null:
				draw_texture_rect(obstacle_texture, rect, false)


func _draw_gimmick(cell: Vector2i, rect: Rect2) -> void:
	match grid.get_gimmick_type(cell):
		Grid.GimmickType.PORTAL:
			draw_texture_rect(PORTAL_FRAMES[_animation_frame], rect, false)
		Grid.GimmickType.CONVEYOR:
			var gimmick: Dictionary = grid.get_gimmick(cell)
			var direction: Vector2i = gimmick.get("direction", Vector2i.RIGHT)
			var centered_rect := Rect2(-rect.size * 0.5, rect.size)
			draw_set_transform(rect.get_center(), Vector2(direction).angle(), Vector2.ONE)
			draw_texture_rect(CONVEYOR_FRAMES[_animation_frame], centered_rect, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Grid.GimmickType.BOOST_PAD:
			draw_texture_rect(BOOST_FRAMES[_animation_frame], rect, false)
		Grid.GimmickType.GATE:
			var gate_texture: Texture2D = GATE_OPEN
			match grid.get_gate_state(cell):
				Grid.GateState.WARNING:
					gate_texture = GATE_WARNING
				Grid.GateState.CLOSED:
					gate_texture = GATE_CLOSED
			draw_texture_rect(gate_texture, rect, false)