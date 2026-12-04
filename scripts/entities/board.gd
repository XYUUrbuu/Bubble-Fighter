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
		"decor": preload("res://art/tiles/decor_garden.png"),
		"crate": preload("res://art/tiles/crate_intact.png"),
		"crate_alt": preload("res://art/tiles/crate_alt_garden.png"),
		"stall_a": preload("res://art/landmarks/stall_garden.png"),
		"stall_b": preload("res://art/landmarks/stall_b_garden.png"),
	},
	&"rose": {
		"border": preload("res://art/tiles/wall_border_rose.png"),
		"pillar": preload("res://art/tiles/wall_pillar_rose.png"),
		"decor": preload("res://art/tiles/decor_rose.png"),
		"crate": preload("res://art/tiles/crate_rose.png"),
		"crate_alt": preload("res://art/tiles/crate_alt_rose.png"),
		"stall_a": preload("res://art/landmarks/stall_rose.png"),
		"stall_b": preload("res://art/landmarks/stall_b_rose.png"),
	},
	&"nursery": {
		"border": preload("res://art/tiles/wall_border_nursery.png"),
		"pillar": preload("res://art/tiles/wall_pillar_nursery.png"),
		"decor": preload("res://art/tiles/decor_nursery.png"),
		"crate": preload("res://art/tiles/crate_nursery.png"),
		"crate_alt": preload("res://art/tiles/crate_alt_nursery.png"),
		"stall_a": preload("res://art/landmarks/stall_nursery.png"),
		"stall_b": preload("res://art/landmarks/stall_b_nursery.png"),
	},
	&"starleaf": {
		"border": preload("res://art/tiles/wall_border_starleaf.png"),
		"pillar": preload("res://art/tiles/wall_pillar_starleaf.png"),
		"decor": preload("res://art/tiles/decor_starleaf.png"),
		"crate": preload("res://art/tiles/crate_starleaf.png"),
		"crate_alt": preload("res://art/tiles/crate_alt_starleaf.png"),
		"stall_a": preload("res://art/landmarks/stall_starleaf.png"),
		"stall_b": preload("res://art/landmarks/stall_b_starleaf.png"),
	},
	&"newyear": {
		"border": preload("res://art/tiles/wall_border_newyear.png"),
		"pillar": preload("res://art/tiles/wall_pillar_newyear.png"),
		"decor": preload("res://art/tiles/decor_newyear.png"),
		"crate": preload("res://art/tiles/crate_newyear.png"),
		"crate_alt": preload("res://art/tiles/crate_alt_newyear.png"),
		"stall_a": preload("res://art/landmarks/stall_newyear.png"),
		"stall_b": preload("res://art/landmarks/stall_b_newyear.png"),
	},
	&"christmas": {
		"border": preload("res://art/tiles/wall_border_christmas.png"),
		"pillar": preload("res://art/tiles/wall_pillar_christmas.png"),
		"decor": preload("res://art/tiles/decor_christmas.png"),
		"crate": preload("res://art/tiles/crate_christmas.png"),
		"crate_alt": preload("res://art/tiles/crate_alt_christmas.png"),
		"stall_a": preload("res://art/landmarks/stall_christmas.png"),
		"stall_b": preload("res://art/landmarks/stall_b_christmas.png"),
	},
}
const SIDE_BUILDING_LAYOUTS: Array[Dictionary] = [
	{"origin": Vector2i(3, 7), "size": Vector2i(2, 1), "variant": 0},
	{"origin": Vector2i(12, 7), "size": Vector2i(2, 1), "variant": 1},
]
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
const SPRING_FRAMES: Array[Texture2D] = [
	preload("res://art/gimmicks/spring_pad_01.png"),
	preload("res://art/gimmicks/spring_pad_02.png"),
	preload("res://art/gimmicks/spring_pad_03.png"),
]
const SHRINE_READY: Texture2D = preload("res://art/gimmicks/charge_shrine_ready.png")
const SHRINE_COOLDOWN: Texture2D = preload("res://art/gimmicks/charge_shrine_cooldown.png")
const TURRET_IDLE: Texture2D = preload("res://art/gimmicks/turret_idle.png")
const TURRET_FIRE: Texture2D = preload("res://art/gimmicks/turret_fire.png")
const WINDMILL_BASE: Texture2D = preload("res://art/gimmicks/windmill_base.png")
const WINDMILL_VANES: Texture2D = preload("res://art/gimmicks/windmill_vanes.png")
const GONG_READY: Texture2D = preload("res://art/gimmicks/fortune_gong_ready.png")
const GONG_RING: Texture2D = preload("res://art/gimmicks/fortune_gong_ring.png")
const GONG_COOLDOWN: Texture2D = preload("res://art/gimmicks/fortune_gong_cooldown.png")
const FROST_READY: Texture2D = preload("res://art/gimmicks/frost_totem_ready.png")
const FROST_COOLDOWN: Texture2D = preload("res://art/gimmicks/frost_totem_cooldown.png")
const ANIMATION_INTERVAL: float = 0.15

var map_id: StringName = &"garden_arena"
var map_info: Dictionary = {}
var grid: Grid = null
var _collision_body: StaticBody2D = null
var _animation_elapsed: float = 0.0
var _visual_time: float = 0.0
var _animation_frame: int = 0
var _rng := RandomNumberGenerator.new()
var _side_buildings_layer: Node2D = null
var _ambient_motes: Node2D = null
var _motes: Array[Dictionary] = []
var active_stall_promo_index: int = -1
var active_stall_promo_label: String = ""
var active_stall_promo_color: Color = Color(1.0, 0.84, 0.36)
var _stall_hop_timers: Array[float] = [99.0, 99.0]
var sky_drop_open_arena: bool = false


func trigger_stall_hop(stall_index: int) -> void:
	if stall_index >= 0 and stall_index < _stall_hop_timers.size():
		_stall_hop_timers[stall_index] = 0.0


func _ready() -> void:
	_rng.randomize()
	_init_side_buildings_layer()
	_init_ambient_motes()
	load_map(Session.selected_map_id)


func _init_side_buildings_layer() -> void:
	_side_buildings_layer = Node2D.new()
	_side_buildings_layer.name = "SideBuildingsLayer"
	_side_buildings_layer.z_index = 10  # Row y=7 depth: behind row y=8 front-counter actors (z=11), over row y=6 actors (z=9)
	_side_buildings_layer.draw.connect(_draw_side_buildings)
	add_child(_side_buildings_layer)


func _init_ambient_motes() -> void:
	_motes.clear()
	for i: int in range(18):
		_motes.append({
			"x": _rng.randf_range(24.0, float(Constants.GRID_SIZE.x * Constants.TILE_SIZE) - 24.0),
			"y": _rng.randf_range(24.0, float(Constants.GRID_SIZE.y * Constants.TILE_SIZE) - 24.0),
			"vx": _rng.randf_range(6.0, 18.0),
			"vy": _rng.randf_range(-10.0, 10.0),
			"r": _rng.randf_range(1.8, 3.6),
			"phase": float(i) * 0.85,
		})
	_ambient_motes = Node2D.new()
	_ambient_motes.name = "AmbientMotes"
	_ambient_motes.z_index = 25
	_ambient_motes.draw.connect(_draw_ambient_motes)
	add_child(_ambient_motes)


func _process(delta: float) -> void:
	if grid == null:
		return
	_visual_time += delta
	for s_i: int in range(_stall_hop_timers.size()):
		if _stall_hop_timers[s_i] < 1.0:
			_stall_hop_timers[s_i] += delta
	_animation_elapsed += delta
	if _animation_elapsed >= ANIMATION_INTERVAL:
		_animation_elapsed = fmod(_animation_elapsed, ANIMATION_INTERVAL)
		_animation_frame = (_animation_frame + 1) % PORTAL_FRAMES.size()
	var max_w: float = float(grid.size.x * Constants.TILE_SIZE)
	var max_h: float = float(grid.size.y * Constants.TILE_SIZE)
	for m: Dictionary in _motes:
		var mx: float = float(m["x"]) + (float(m["vx"]) + sin(_visual_time * 1.4 + float(m["phase"])) * 7.0) * delta
		var my: float = float(m["y"]) + (float(m["vy"]) + cos(_visual_time * 1.1 + float(m["phase"])) * 6.0) * delta
		m["x"] = fposmod(mx, max_w)
		m["y"] = fposmod(my, max_h)
	queue_redraw()
	if _side_buildings_layer != null:
		_side_buildings_layer.queue_redraw()
	if _ambient_motes != null:
		_ambient_motes.queue_redraw()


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
		if _side_buildings_layer != null:
			_side_buildings_layer.queue_redraw()
		push_error("Board: 地图加载失败，棋盘保持空白。")
		return false
	map_info = next_info
	sky_drop_open_arena = false
	if randomize_layout:
		_randomize_obstacles()
	_apply_center_landmark()
	_apply_side_buildings()
	sync_grid()
	return true


func apply_sky_drop_open_arena() -> void:
	if grid == null:
		return
	sky_drop_open_arena = true
	grid.landmark_cell = Vector2i(-1, -1)
	grid.landmark_cells.clear()
	grid.side_buildings.clear()
	grid.side_building_cells.clear()
	grid.gimmicks.clear()
	grid.gimmick_states.clear()
	grid.gate_states.clear()
	grid.falling_stones.clear()
	for y: int in range(1, grid.size.y - 1):
		for x: int in range(1, grid.size.x - 1):
			grid.set_cell(Vector2i(x, y), Grid.CellType.FLOOR)
	sync_grid()


func _apply_side_buildings() -> void:
	if grid == null:
		return
	grid.side_buildings.clear()
	grid.side_building_cells.clear()
	for spec: Dictionary in SIDE_BUILDING_LAYOUTS:
		var origin: Vector2i = spec["origin"] as Vector2i
		var bsize: Vector2i = spec["size"] as Vector2i
		var can_place: bool = true
		var b_cells: Array[Vector2i] = []
		for dy: int in range(bsize.y):
			for dx: int in range(bsize.x):
				var c: Vector2i = origin + Vector2i(dx, dy)
				if not _is_interior(c) or grid.is_landmark(c) or not grid.get_gimmick(c).is_empty():
					can_place = false
					break
				b_cells.append(c)
		if not can_place:
			continue
		for c: Vector2i in b_cells:
			grid.side_building_cells[c] = true
			grid.set_cell(c, Grid.CellType.HARD_WALL)
		grid.side_buildings.append(spec.duplicate())


func _apply_center_landmark() -> void:
	if grid == null:
		return
	var center_cell := Vector2i(grid.size.x / 2, grid.size.y / 2)
	grid.landmark_cell = center_cell
	grid.landmark_cells.clear()
	var half: int = Constants.CENTER_LANDMARK_HALF_SIZE
	for dy: int in range(-half, half + 1):
		for dx: int in range(-half, half + 1):
			var c: Vector2i = center_cell + Vector2i(dx, dy)
			if _is_interior(c):
				grid.landmark_cells[c] = true
				grid.clear_gimmick(c)
				grid.set_cell(c, Grid.CellType.HARD_WALL)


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
		var gtype_i: int = int(g_info.get("type", -1))
		if (
			gtype_i == Grid.GimmickType.GATE
			or gtype_i == Grid.GimmickType.PORTAL
			or gtype_i == Grid.GimmickType.CHARGE_SHRINE
			or gtype_i == Grid.GimmickType.BOMB_TURRET
			or gtype_i == Grid.GimmickType.WIND_MILL
			or gtype_i == Grid.GimmickType.FORTUNE_GONG
			or gtype_i == Grid.GimmickType.FROST_TOTEM
		):
			for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var nb: Vector2i = g_cell + dir
				if _is_interior(nb) and grid.get_cell(nb) != Grid.CellType.HARD_WALL:
					protected_floor[nb] = true

	# 保护地图中央 3×3 地标占位格及其外圈 5×5 环绕广场步道，确保大型中央建筑与四周通道始终畅通美观。
	var center_cell := Vector2i(grid.size.x / 2, grid.size.y / 2)
	var half: int = Constants.CENTER_LANDMARK_HALF_SIZE
	var ring_half: int = half + 1
	for dy: int in range(-ring_half, ring_half + 1):
		for dx: int in range(-ring_half, ring_half + 1):
			var c: Vector2i = center_cell + Vector2i(dx, dy)
			if not _is_interior(c):
				continue
			if absi(dx) <= half and absi(dy) <= half:
				protected_keep[c] = Grid.CellType.HARD_WALL
				protected_floor.erase(c)
			else:
				protected_floor[c] = true

	# 保护左右两翼 2×1 市集小屋占位格及前后两格（前方通行大道、后方避免箱柱穿插屋檐）。
	for spec: Dictionary in SIDE_BUILDING_LAYOUTS:
		var origin: Vector2i = spec["origin"] as Vector2i
		var bsize: Vector2i = spec["size"] as Vector2i
		for dy: int in range(bsize.y):
			for dx: int in range(bsize.x):
				var c: Vector2i = origin + Vector2i(dx, dy)
				if _is_interior(c) and grid.get_gimmick(c).is_empty():
					protected_keep[c] = Grid.CellType.HARD_WALL
					protected_floor.erase(c)
				var front: Vector2i = c + Vector2i.DOWN
				if _is_interior(front) and not protected_keep.has(front):
					protected_floor[front] = true
				var back: Vector2i = c + Vector2i.UP
				if _is_interior(back) and not protected_keep.has(back):
					protected_floor[back] = true

	# 保护圣诞雪镇专属冰面滑道（确保 16 格冰道开局即晶莹畅通，可随时打出冰壶滑弹）。
	if map_id == &"christmas_town":
		for ice_c: Vector2i in Constants.CHRISTMAS_ICE_CELLS:
			if _is_interior(ice_c) and not protected_keep.has(ice_c):
				protected_floor[ice_c] = true

	# 保留地图原设计中对称规整的内部硬墙石柱与装饰花盆（彻底杜绝杂乱随机柱团）。
	for y: int in range(1, grid.size.y - 1):
		for x: int in range(1, grid.size.x - 1):
			var c := Vector2i(x, y)
			if grid.get_cell(c) == Grid.CellType.HARD_WALL and not protected_floor.has(c):
				protected_keep[c] = Grid.CellType.HARD_WALL

	# 保留左上角 (2,2) 石柱作为经典拐角滑入锚点。
	if _is_interior(Vector2i(2, 2)) and not protected_floor.has(Vector2i(2, 2)):
		protected_keep[Vector2i(2, 2)] = Grid.CellType.HARD_WALL

	# 统计可炸毁软景物候选池：石柱保持建筑对称美感，双样式柔和可炸毁景物每局鲜活随机。
	var crate_pool: Array[Vector2i] = []
	for y: int in range(1, grid.size.y - 1):
		for x: int in range(1, grid.size.x - 1):
			var cell := Vector2i(x, y)
			if protected_keep.has(cell):
				grid.set_cell(cell, int(protected_keep[cell]))
				continue
			if protected_floor.has(cell):
				grid.set_cell(cell, Grid.CellType.FLOOR)
				continue
			grid.set_cell(cell, Grid.CellType.FLOOR)
			crate_pool.append(cell)

	# 在整齐通透的巷道口袋中随机布置双样式柔和景物（约 54% 密度，每局新鲜且易读）。
	_shuffle_cells(crate_pool)
	var crate_target: int = roundi(float(crate_pool.size()) * maxf(Constants.RANDOM_CRATE_FILL_RATIO, 0.54))
	for index: int in range(mini(crate_target, crate_pool.size())):
		grid.set_cell(crate_pool[index], Grid.CellType.CRATE)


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
	if _side_buildings_layer != null:
		_side_buildings_layer.queue_redraw()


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


static func is_symmetric_decor_cell(cell: Vector2i, grid_size: Vector2i) -> bool:
	var rx: int = grid_size.x - 1 - cell.x
	var ry: int = grid_size.y - 1 - cell.y
	var mx: int = mini(cell.x, rx)
	var my: int = mini(cell.y, ry)
	return (mx == 2 and my == 2) or (mx == 6 and my == 4) or (mx == 6 and my == 2)


func get_theme_textures() -> Dictionary:
	var theme_id: StringName = StringName(map_info.get("tile_theme", &"garden"))
	if TILE_THEMES.has(theme_id):
		return TILE_THEMES[theme_id] as Dictionary
	return TILE_THEMES[&"garden"] as Dictionary


func _draw() -> void:
	if grid == null:
		return
	var tile: float = Constants.TILE_SIZE
	var board_w: float = float(grid.size.x) * tile
	var board_h: float = float(grid.size.y) * tile
	var floor_set: StringName = StringName(map_info.get("floor_set", &"grass"))
	var theme_id: StringName = StringName(map_info.get("tile_theme", &"garden"))
	var floor_a: Texture2D = GRASS_A if floor_set == &"grass" else STONE_A
	var floor_b: Texture2D = GRASS_B if floor_set == &"grass" else STONE_B
	var floor_tint: Color = map_info.get("floor_tint", Color(1.0, 0.97, 0.88)) as Color
	var path_tint: Color = map_info.get("path_tint", Color(1.0, 0.96, 0.88)) as Color
	var backdrop_col: Color = map_info.get("backdrop_color", Color(0.955, 0.932, 0.865)) as Color
	var theme: Dictionary = get_theme_textures()
	var border_tex: Texture2D = theme.get("border", BORDER_WALL) as Texture2D
	var pillar_tex: Texture2D = theme.get("pillar", INNER_WALL) as Texture2D
	var decor_tex: Texture2D = theme.get("decor", pillar_tex) as Texture2D
	var crate_tex: Texture2D = theme.get("crate", CRATE) as Texture2D
	var crate_alt_tex: Texture2D = theme.get("crate_alt", crate_tex) as Texture2D

	# 第零层：明亮清新绘本背景与柔和轻盈棋盘外框
	var effective_backdrop: Color = Color(0.845, 0.920, 0.985) if sky_drop_open_arena else backdrop_col
	draw_rect(Rect2(-960.0, -480.0, board_w + 1920.0, board_h + 960.0), effective_backdrop, true)
	draw_rect(Rect2(-8.0, -5.0, board_w + 16.0, board_h + 14.0), Color(0.24, 0.20, 0.16, 0.10), true)
	draw_rect(Rect2(-4.0, -4.0, board_w + 8.0, board_h + 8.0), Color(1.0, 0.99, 0.96, 0.85), false, 3.0)

	# 第一层：温馨暖阳地板（落板求生模式下内部 15×13 由 SkyDropSystem 绘制云海深渊与 3D 浮空板）
	var cx: int = grid.size.x / 2
	var cy: int = grid.size.y / 2
	var half_ring: int = Constants.CENTER_LANDMARK_HALF_SIZE + 1
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var is_interior: bool = x > 0 and x < grid.size.x - 1 and y > 0 and y < grid.size.y - 1
			if sky_drop_open_arena and is_interior:
				continue
			var rect := Rect2(Vector2(x, y) * tile, Vector2(tile, tile))
			var in_plaza: bool = absi(x - cx) <= half_ring and absi(y - cy) <= half_ring
			var on_cross_path: bool = (x == cx or y == cy) and x > 0 and x < grid.size.x - 1 and y > 0 and y < grid.size.y - 1
			if floor_set == &"grass" and (in_plaza or on_cross_path):
				var p_tex: Texture2D = STONE_A if (x + y) % 2 == 0 else STONE_B
				draw_texture_rect(p_tex, rect, false, path_tint)
			else:
				var floor_texture: Texture2D = floor_a if (x + y) % 2 == 0 else floor_b
				var cell_tint: Color = floor_tint.lerp(path_tint, 0.48) if (in_plaza or on_cross_path) else floor_tint
				draw_texture_rect(floor_texture, rect, false, cell_tint)

			# 在空地上点缀细微温馨的手绘小雏菊/落瓣/星点（确定性伪随机，不影响碰撞与可读性）
			var cell := Vector2i(x, y)
			if not in_plaza and grid.get_cell(cell) == Grid.CellType.FLOOR and grid.get_gimmick(cell).is_empty():
				_draw_cozy_floor_accent(cell, rect, theme_id)

	# 1.5 层：中央 3×3 地标外圈 5×5 暖光广场柔边装饰框
	if grid.is_landmark_intact():
		var span: float = float(half_ring * 2 + 1) * tile
		var plaza_rect := Rect2(
			Vector2(grid.landmark_cell - Vector2i(half_ring, half_ring)) * tile,
			Vector2(span, span)
		)
		var l_col: Color = map_info.get("landmark_color", Color(0.95, 0.84, 0.44)) as Color
		draw_rect(plaza_rect.grow(-2.0), Color(1.0, 0.97, 0.88, 0.14), true)
		draw_rect(plaza_rect.grow(-2.0), Color(l_col.r, l_col.g, l_col.b, 0.34), false, 2.0)

	# 第二层：柔和暖褐 2.5D 椭圆落地接触阴影（贴合温馨绘本光影）
	var shadow_col := Color(0.28, 0.18, 0.12, 0.16)
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var cell := Vector2i(x, y)
			if grid.is_landmark(cell) or (grid.is_side_building_cell(cell) and not grid.is_falling_stone(cell)):
				continue
			var ct: int = grid.get_cell(cell)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.CRATE or ct == Grid.CellType.STONE_BLOCK or grid.is_gate_closed(cell):
				var center: Vector2 = (Vector2(x, y) + Vector2(0.5, 0.80)) * tile + Vector2(1.5, 0.0)
				draw_set_transform(center, 0.0, Vector2(1.0, 0.42))
				draw_circle(Vector2.ZERO, tile * 0.45, shadow_col)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 第三层：地面机关 + 动态能量光晕
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var cell := Vector2i(x, y)
			var rect := Rect2(Vector2(x, y) * tile, Vector2(tile, tile))
			_draw_gimmick(cell, rect)

	# 第四层：实体障碍物（墙体、石柱+树灯装饰、双样式软箱、可推石块；中央建筑与两翼小屋由独立景深层绘制）
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			var cell := Vector2i(x, y)
			if grid.is_landmark(cell):
				continue
			if grid.is_side_building_cell(cell) and not grid.is_falling_stone(cell):
				continue
			var rect := Rect2(Vector2(x, y) * tile, Vector2(tile, tile))
			var obstacle_texture: Texture2D = null
			var draw_rect: Rect2 = rect
			match grid.get_cell(cell):
				Grid.CellType.HARD_WALL:
					if grid.is_falling_stone(cell):
						obstacle_texture = FALLING_STONE
					else:
						var is_border: bool = x == 0 or y == 0 or x == grid.size.x - 1 or y == grid.size.y - 1
						if is_border:
							obstacle_texture = border_tex
						else:
							var use_decor: bool = is_symmetric_decor_cell(cell, grid.size)
							if use_decor and decor_tex != null:
								obstacle_texture = decor_tex
								var h_tall: float = tile * 1.24
								draw_rect = Rect2(
									Vector2(rect.position.x - tile * 0.06, rect.end.y - h_tall + 2.0),
									Vector2(tile * 1.12, h_tall)
								)
							else:
								obstacle_texture = pillar_tex
				Grid.CellType.CRATE:
					var use_alt: bool = ((x * 3 + y * 5) % 2) == 1
					obstacle_texture = crate_alt_tex if (use_alt and crate_alt_tex != null) else crate_tex
				Grid.CellType.STONE_BLOCK:
					obstacle_texture = STONE_BLOCK
			if obstacle_texture != null:
				draw_texture_rect(obstacle_texture, draw_rect, false)


func _draw_side_buildings() -> void:
	if _side_buildings_layer == null or grid == null:
		return
	var tile: float = Constants.TILE_SIZE
	var theme: Dictionary = get_theme_textures()
	var stall_a: Texture2D = theme.get("stall_a", null) as Texture2D
	var stall_b: Texture2D = theme.get("stall_b", null) as Texture2D
	var side_list: Array[Dictionary] = grid.get_side_buildings()
	for s_idx: int in range(side_list.size()):
		var spec: Dictionary = side_list[s_idx]
		var origin: Vector2i = spec["origin"] as Vector2i
		var bsize: Vector2i = spec["size"] as Vector2i
		var intact: bool = true
		for dy: int in range(bsize.y):
			for dx: int in range(bsize.x):
				var c: Vector2i = origin + Vector2i(dx, dy)
				if not grid.is_side_building_cell(c) or grid.is_falling_stone(c):
					intact = false
					break
		if not intact:
			continue
		var variant: int = int(spec.get("variant", 0))
		var tex: Texture2D = stall_b if (variant == 1 and stall_b != null) else stall_a
		if tex == null:
			continue
		var footprint_w: float = float(bsize.x) * tile
		var base_left: float = float(origin.x) * tile
		var base_bottom: float = float(origin.y + bsize.y) * tile
		var is_promo: bool = s_idx == active_stall_promo_index

		# 激活摊位特惠时：在前方柜台通道 (origin + (0..1, 1)) 铺出柔和暖金迎宾光毯，指引玩家抢购！
		if is_promo:
			var pulse: float = 0.5 + 0.5 * sin(_visual_time * 5.2)
			var mat_rect := Rect2(Vector2(base_left + 4.0, base_bottom + 3.0), Vector2(footprint_w - 8.0, tile - 8.0))
			var pc: Color = active_stall_promo_color
			_side_buildings_layer.draw_rect(mat_rect, Color(pc.r, pc.g, pc.b, 0.16 + 0.12 * pulse), true)
			_side_buildings_layer.draw_rect(mat_rect, Color(1.0, 0.96, 0.72, 0.65 + 0.25 * pulse), false, 2.2)
			var arrow_cx: float = base_left + footprint_w * 0.5
			var arrow_y: float = base_bottom + tile * 0.52 + sin(_visual_time * 6.0) * 3.0
			_side_buildings_layer.draw_line(Vector2(arrow_cx - 7.0, arrow_y + 4.0), Vector2(arrow_cx, arrow_y - 4.0), Color(1.0, 0.98, 0.84, 0.92), 2.4, true)
			_side_buildings_layer.draw_line(Vector2(arrow_cx + 7.0, arrow_y + 4.0), Vector2(arrow_cx, arrow_y - 4.0), Color(1.0, 0.98, 0.84, 0.92), 2.4, true)

		# 柔和暖褐落地阴影
		var sh_center := Vector2(base_left + footprint_w * 0.5, base_bottom - 3.0)
		_side_buildings_layer.draw_set_transform(sh_center, 0.0, Vector2(1.0, 0.34))
		_side_buildings_layer.draw_circle(Vector2.ZERO, footprint_w * 0.48, Color(0.28, 0.18, 0.12, 0.18))
		_side_buildings_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# 领奖欢快弹跳形变 + 特惠柔和呼吸
		var scale_vec := Vector2.ONE
		var y_hop: float = 0.0
		var hop_t: float = _stall_hop_timers[s_idx] if s_idx < _stall_hop_timers.size() else 99.0
		if hop_t < 0.48:
			var k: float = hop_t / 0.48
			var arc: float = sin(k * PI)
			y_hop = -9.0 * arc
			scale_vec = Vector2(1.0 - 0.06 * arc, 1.0 + 0.08 * arc)
		elif is_promo:
			var b: float = sin(_visual_time * 5.0) * 0.022
			scale_vec = Vector2(1.0 + b, 1.0 - b)

		var draw_w: float = footprint_w * 1.10
		var draw_h: float = draw_w * (168.0 / 192.0)
		var pivot := Vector2(base_left + footprint_w * 0.5, base_bottom + 2.0 + y_hop)
		if is_promo:
			var ga: float = 0.20 + 0.14 * sin(_visual_time * 6.0)
			_side_buildings_layer.draw_circle(pivot + Vector2(0.0, -draw_h * 0.45), draw_w * 0.48, Color(active_stall_promo_color.r, active_stall_promo_color.g, active_stall_promo_color.b, ga))
		_side_buildings_layer.draw_set_transform(pivot, 0.0, scale_vec)
		var rect := Rect2(Vector2(-draw_w * 0.5, -draw_h), Vector2(draw_w, draw_h))
		_side_buildings_layer.draw_texture_rect(tex, rect, false)
		_side_buildings_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_gimmick(cell: Vector2i, rect: Rect2) -> void:
	var center: Vector2 = rect.get_center()
	match grid.get_gimmick_type(cell):
		Grid.GimmickType.PORTAL:
			var p: float = 0.88 + 0.12 * sin(_visual_time * 4.0)
			draw_circle(center, rect.size.x * 0.46 * p, Color(0.84, 0.62, 1.0, 0.20))
			draw_texture_rect(PORTAL_FRAMES[_animation_frame], rect.grow(-2.0), false, Color(1.0, 0.98, 1.0, 0.92))
			draw_arc(center, rect.size.x * 0.39 * p, _visual_time * 2.2, _visual_time * 2.2 + PI * 1.35, 20, Color(0.76, 0.96, 1.0, 0.72), 2.0, true)
			var orb_pos: Vector2 = center + Vector2.RIGHT.rotated(_visual_time * 3.0) * (rect.size.x * 0.36)
			draw_circle(orb_pos, 2.5, Color(1.0, 0.97, 0.90, 0.94))
		Grid.GimmickType.CONVEYOR:
			var gimmick: Dictionary = grid.get_gimmick(cell)
			var direction: Vector2i = gimmick.get("direction", Vector2i.RIGHT)
			var track_w: float = rect.size.x
			var track_h: float = rect.size.y * 0.74
			var half_w: float = track_w * 0.5
			var half_h: float = track_h * 0.5
			draw_set_transform(center, Vector2(direction).angle(), Vector2.ONE)
			# 柔和嵌入式暖灰青木轨底板（与温馨绘本草地无缝融合，告别厚黑方块）
			draw_rect(Rect2(-half_w, -half_h, track_w, track_h), Color(0.76, 0.86, 0.80, 0.78), true)
			draw_line(Vector2(-half_w, -half_h), Vector2(half_w, -half_h), Color(0.46, 0.62, 0.54, 0.75), 2.0, true)
			draw_line(Vector2(-half_w, half_h), Vector2(half_w, half_h), Color(0.46, 0.62, 0.54, 0.75), 2.0, true)
			draw_rect(Rect2(-half_w, -half_h + 2.5, track_w, track_h - 5.0), Color(0.95, 0.97, 0.92, 0.45), true)
			# 双段顺滑流动箭头丝带
			for step_i: int in range(2):
				var flow: float = fposmod(_visual_time * 1.85 + float(step_i) * 0.5, 1.0)
				var fx: float = lerpf(-half_w + 5.0, half_w - 5.0, flow)
				var fa: float = sin(flow * PI) * 0.88
				var chevron_col := Color(0.24, 0.64, 0.48, fa)
				draw_line(Vector2(fx - 5.5, -6.5), Vector2(fx + 2.5, 0.0), chevron_col, 2.4, true)
				draw_line(Vector2(fx - 5.5, 6.5), Vector2(fx + 2.5, 0.0), chevron_col, 2.4, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Grid.GimmickType.BOOST_PAD:
			var bp: float = 0.5 + 0.5 * sin(_visual_time * 5.2)
			var pad_r: float = rect.size.x * 0.42
			# 清新暖阳琥珀加速圆垫（柔边发光 + 动感双金星环）
			draw_circle(center, pad_r * 1.04, Color(0.99, 0.86, 0.36, 0.24 + 0.14 * bp))
			draw_circle(center, pad_r * 0.86, Color(1.0, 0.95, 0.72, 0.76))
			draw_arc(center, pad_r * 0.86, 0.0, TAU, 24, Color(0.90, 0.66, 0.20, 0.85), 2.2, true)
			draw_texture_rect(BOOST_FRAMES[_animation_frame], rect.grow(-6.0), false, Color(1.0, 0.98, 0.90, 0.90))
			draw_arc(center, rect.size.x * (0.28 + 0.14 * bp), 0.0, TAU, 20, Color(1.0, 0.97, 0.64, 0.62 * (1.0 - bp * 0.45)), 1.8, true)
		Grid.GimmickType.GATE:
			var gate_texture: Texture2D = GATE_OPEN
			var gstate: int = grid.get_gate_state(cell)
			match gstate:
				Grid.GateState.WARNING:
					gate_texture = GATE_WARNING
				Grid.GateState.CLOSED:
					gate_texture = GATE_CLOSED
			draw_texture_rect(gate_texture, rect.grow(-1.0), false)
			if gstate == Grid.GateState.WARNING:
				var warn_a: float = 0.45 + 0.45 * sin(_visual_time * 16.0)
				draw_rect(rect.grow(-2.0), Color(0.98, 0.50, 0.26, warn_a), false, 2.5)
		Grid.GimmickType.SPRING_PAD:
			var st: Dictionary = grid.get_gimmick_state(cell)
			var bt: float = float(st.get("bounce_timer", 0.0))
			var sp_tex: Texture2D = SPRING_FRAMES[0]
			var sp_rect: Rect2 = rect.grow(1.0)
			if bt > 0.22:
				sp_tex = SPRING_FRAMES[2]
				var shock: float = 1.0 - (bt - 0.22) / 0.22
				draw_arc(center, rect.size.x * (0.34 + 0.28 * shock), 0.0, TAU, 22, Color(1.0, 0.84, 0.34, 0.86 * (1.0 - shock)), 2.6, true)
			elif bt > 0.0:
				sp_tex = SPRING_FRAMES[1]
			else:
				var sp_pulse: float = 0.5 + 0.5 * sin(_visual_time * 4.4)
				draw_circle(center, rect.size.x * 0.42, Color(1.0, 0.62, 0.46, 0.14 + 0.08 * sp_pulse))
			draw_texture_rect(sp_tex, sp_rect, false)
		Grid.GimmickType.CHARGE_SHRINE:
			var cst: Dictionary = grid.get_gimmick_state(cell)
			var cd: float = float(cst.get("cooldown", 0.0))
			var max_cd: float = maxf(float(cst.get("max_cooldown", Constants.CHARGE_SHRINE_RECHARGE_SECONDS)), 0.1)
			var ready: bool = cd <= 0.0
			var draw_r: Rect2 = Rect2(rect.position + Vector2(-2.0, -7.0), rect.size + Vector2(4.0, 8.0))
			if ready:
				var pulse: float = 0.5 + 0.5 * sin(_visual_time * 4.6)
				draw_circle(center, rect.size.x * (0.44 + 0.06 * pulse), Color(0.38, 0.94, 0.96, 0.20 + 0.10 * pulse))
				draw_arc(center, rect.size.x * 0.45, _visual_time * 1.8, _visual_time * 1.8 + PI * 1.45, 22, Color(1.0, 0.88, 0.36, 0.78), 2.0, true)
				draw_texture_rect(SHRINE_READY, draw_r, false)
			else:
				var prog: float = clampf(1.0 - cd / max_cd, 0.0, 1.0)
				draw_texture_rect(SHRINE_COOLDOWN, draw_r, false, Color(0.92, 0.94, 1.0, 0.92))
				draw_arc(center, rect.size.x * 0.44, -PI * 0.5, -PI * 0.5 + TAU * prog, 24, Color(0.46, 0.86, 0.96, 0.84), 2.4, true)
		Grid.GimmickType.BOMB_TURRET:
			var tst: Dictionary = grid.get_gimmick_state(cell)
			var tcd: float = float(tst.get("cooldown", 0.0))
			var tmax: float = maxf(float(tst.get("max_cooldown", Constants.TURRET_COOLDOWN_SECONDS)), 0.1)
			var flash: float = float(tst.get("fire_flash", 0.0))
			var aim_dir: Vector2i = tst.get("aim_dir", grid.get_gimmick(cell).get("direction", Vector2i.RIGHT))
			var ready_t: bool = tcd <= 0.0
			if ready_t:
				var tp: float = 0.5 + 0.5 * sin(_visual_time * 5.0)
				draw_circle(center, rect.size.x * 0.44, Color(1.0, 0.64, 0.26, 0.16 + 0.10 * tp))
				draw_arc(center, rect.size.x * 0.46, 0.0, TAU, 22, Color(0.98, 0.46, 0.26, 0.52 + 0.26 * tp), 1.8, true)
			var t_tex: Texture2D = TURRET_FIRE if flash > 0.0 else TURRET_IDLE
			var t_tint: Color = Color.WHITE if (ready_t or flash > 0.0) else Color(0.82, 0.82, 0.86, 0.92)
			var local_r := Rect2(-rect.size * 0.52, rect.size * 1.04)
			draw_set_transform(center, Vector2(aim_dir).angle(), Vector2.ONE)
			draw_texture_rect(t_tex, local_r, false, t_tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if not ready_t and flash <= 0.0:
				var tprog: float = clampf(1.0 - tcd / tmax, 0.0, 1.0)
				draw_arc(center, rect.size.x * 0.45, -PI * 0.5, -PI * 0.5 + TAU * tprog, 24, Color(0.96, 0.54, 0.68, 0.88), 2.4, true)
		Grid.GimmickType.WIND_MILL:
			var wst: Dictionary = grid.get_gimmick_state(cell)
			var wcd: float = float(wst.get("cooldown", 0.0))
			var wmax: float = maxf(float(wst.get("max_cooldown", Constants.WIND_MILL_COOLDOWN_SECONDS)), 0.1)
			var burst: float = float(wst.get("burst_timer", 0.0))
			var ready_w: bool = wcd <= 0.0
			if ready_w:
				var wp: float = 0.5 + 0.5 * sin(_visual_time * 4.4)
				draw_circle(center, rect.size.x * 0.45, Color(0.42, 0.88, 0.78, 0.16 + 0.10 * wp))
				draw_arc(center, rect.size.x * 0.47, _visual_time * 1.6, _visual_time * 1.6 + PI * 1.35, 22, Color(0.46, 0.86, 0.84, 0.72), 1.8, true)
			elif burst > 0.0:
				var bp_w: float = 1.0 - clampf(burst / Constants.WIND_MILL_SPIN_BURST_SECONDS, 0.0, 1.0)
				draw_arc(center, rect.size.x * (0.48 + 1.35 * bp_w), 0.0, TAU, 26, Color(0.56, 0.94, 0.88, 0.78 * (1.0 - bp_w)), 2.8, true)
			var w_tint: Color = Color.WHITE if (ready_w or burst > 0.0) else Color(0.84, 0.90, 0.90, 0.92)
			draw_texture_rect(WINDMILL_BASE, rect.grow(1.0), false, w_tint)
			var spin_rate: float = 13.5 if burst > 0.0 else (2.2 if ready_w else 0.45)
			var vanes_r := Rect2(-rect.size * 0.54, rect.size * 1.08)
			draw_set_transform(center, _visual_time * spin_rate, Vector2.ONE)
			draw_texture_rect(WINDMILL_VANES, vanes_r, false, w_tint)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if not ready_w and burst <= 0.0:
				var wprog: float = clampf(1.0 - wcd / wmax, 0.0, 1.0)
				draw_arc(center, rect.size.x * 0.45, -PI * 0.5, -PI * 0.5 + TAU * wprog, 24, Color(0.42, 0.86, 0.78, 0.86), 2.4, true)
		Grid.GimmickType.FORTUNE_GONG:
			var gst: Dictionary = grid.get_gimmick_state(cell)
			var gcd: float = float(gst.get("cooldown", 0.0))
			var gmax: float = maxf(float(gst.get("max_cooldown", Constants.FORTUNE_GONG_COOLDOWN_SECONDS)), 0.1)
			var ring_t: float = float(gst.get("ring_timer", 0.0))
			var ready_g: bool = gcd <= 0.0
			var g_rect: Rect2 = Rect2(rect.position + Vector2(-2.0, -5.0), rect.size + Vector2(4.0, 6.0))
			if ring_t > 0.0:
				var rp: float = 1.0 - clampf(ring_t / Constants.FORTUNE_GONG_RING_SECONDS, 0.0, 1.0)
				draw_arc(center, rect.size.x * (0.45 + 2.4 * rp), 0.0, TAU, 32, Color(1.0, 0.82, 0.28, 0.88 * (1.0 - rp)), 3.2, true)
				draw_arc(center, rect.size.x * (0.30 + 1.7 * rp), 0.0, TAU, 28, Color(0.98, 0.44, 0.34, 0.75 * (1.0 - rp)), 2.4, true)
				draw_texture_rect(GONG_RING, g_rect, false)
			elif ready_g:
				var gp: float = 0.5 + 0.5 * sin(_visual_time * 4.8)
				draw_circle(center, rect.size.x * 0.45, Color(1.0, 0.76, 0.26, 0.18 + 0.10 * gp))
				draw_arc(center, rect.size.x * 0.46, 0.0, TAU, 24, Color(0.98, 0.48, 0.32, 0.55 + 0.25 * gp), 1.8, true)
				draw_texture_rect(GONG_READY, g_rect, false)
			else:
				var gprog: float = clampf(1.0 - gcd / gmax, 0.0, 1.0)
				draw_texture_rect(GONG_COOLDOWN, g_rect, false, Color(0.92, 0.90, 0.90, 0.92))
				draw_arc(center, rect.size.x * 0.45, -PI * 0.5, -PI * 0.5 + TAU * gprog, 24, Color(1.0, 0.76, 0.28, 0.86), 2.4, true)
		Grid.GimmickType.FROST_TOTEM:
			var fst: Dictionary = grid.get_gimmick_state(cell)
			var fcd: float = float(fst.get("cooldown", 0.0))
			var fmax: float = maxf(float(fst.get("max_cooldown", Constants.FROST_TOTEM_COOLDOWN_SECONDS)), 0.1)
			var pulse_t: float = float(fst.get("pulse_timer", 0.0))
			var ready_f: bool = fcd <= 0.0
			var f_rect: Rect2 = Rect2(rect.position + Vector2(-2.0, -7.0), rect.size + Vector2(4.0, 8.0))
			if pulse_t > 0.0:
				var fp_t: float = 1.0 - clampf(pulse_t / Constants.FROST_TOTEM_PULSE_SECONDS, 0.0, 1.0)
				var fa: float = (1.0 - fp_t) * 0.85
				var reach_px: float = rect.size.x * float(Constants.FROST_TOTEM_RANGE_CELLS) * clampf(fp_t * 1.6, 0.2, 1.0)
				for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var end_p: Vector2 = center + Vector2(dir) * reach_px
					draw_line(center, end_p, Color(0.54, 0.88, 1.0, fa * 0.55), 14.0 * (1.0 - fp_t * 0.4), true)
					draw_line(center, end_p, Color(0.92, 0.98, 1.0, fa), 5.0, true)
				draw_arc(center, rect.size.x * (0.45 + 1.4 * fp_t), 0.0, TAU, 26, Color(0.62, 0.92, 1.0, fa), 2.6, true)
				draw_texture_rect(FROST_READY, f_rect, false)
			elif ready_f:
				var fp_idle: float = 0.5 + 0.5 * sin(_visual_time * 4.5)
				draw_circle(center, rect.size.x * (0.44 + 0.05 * fp_idle), Color(0.56, 0.88, 1.0, 0.20 + 0.10 * fp_idle))
				draw_arc(center, rect.size.x * 0.46, -_visual_time * 1.8, -_visual_time * 1.8 + PI * 1.4, 22, Color(0.72, 0.94, 1.0, 0.80), 2.0, true)
				draw_texture_rect(FROST_READY, f_rect, false)
			else:
				var fprog: float = clampf(1.0 - fcd / fmax, 0.0, 1.0)
				draw_texture_rect(FROST_COOLDOWN, f_rect, false, Color(0.92, 0.95, 1.0, 0.92))
				draw_arc(center, rect.size.x * 0.45, -PI * 0.5, -PI * 0.5 + TAU * fprog, 24, Color(0.52, 0.86, 1.0, 0.88), 2.4, true)


func _draw_cozy_floor_accent(cell: Vector2i, rect: Rect2, theme_id: StringName) -> void:
	var h: int = (cell.x * 73856093 ^ cell.y * 19349663) & 0x7FFFFFFF
	if h % 5 != 0:
		return
	var ox: float = float((h >> 3) % 22) - 11.0
	var oy: float = float((h >> 8) % 22) - 11.0
	var pos: Vector2 = rect.get_center() + Vector2(ox, oy)
	match theme_id:
		&"garden":
			# 迷你暖白/鹅黄小雏菊与嫩叶草丛
			draw_circle(pos + Vector2(-3.0, 2.0), 2.8, Color(0.46, 0.72, 0.30, 0.42))
			draw_circle(pos + Vector2(3.0, 2.5), 2.5, Color(0.52, 0.76, 0.32, 0.42))
			var petal_col: Color = Color(1.0, 0.98, 0.92, 0.82) if (h & 2) == 0 else Color(1.0, 0.82, 0.88, 0.82)
			for i: int in range(4):
				var ang: float = float(i) * PI * 0.5
				draw_circle(pos + Vector2(cos(ang), sin(ang)) * 2.2, 1.8, petal_col)
			draw_circle(pos, 1.5, Color(1.0, 0.84, 0.30, 0.92))
		&"rose":
			# 细腻飘落的粉蔷薇小花瓣
			draw_set_transform(pos, float(h % 314) * 0.01, Vector2(1.3, 0.75))
			draw_circle(Vector2.ZERO, 2.6, Color(0.98, 0.68, 0.78, 0.52))
			draw_circle(Vector2(4.5, 2.8), 1.9, Color(1.0, 0.84, 0.88, 0.48))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		&"nursery":
			# 青嫩三叶草与暖黄小花蕾
			draw_circle(pos + Vector2(-2.2, 0.0), 2.3, Color(0.42, 0.76, 0.54, 0.40))
			draw_circle(pos + Vector2(2.2, 0.0), 2.3, Color(0.42, 0.76, 0.54, 0.40))
			draw_circle(pos + Vector2(0.0, -2.0), 2.2, Color(0.52, 0.82, 0.58, 0.42))
			draw_circle(pos + Vector2(0.0, 1.2), 1.4, Color(1.0, 0.88, 0.42, 0.75))
		&"starleaf":
			# 星光小草与柔和淡金星斑
			draw_circle(pos, 3.0, Color(1.0, 0.94, 0.66, 0.24))
			draw_line(pos - Vector2(2.8, 0.0), pos + Vector2(2.8, 0.0), Color(1.0, 0.96, 0.78, 0.56), 1.2, true)
			draw_line(pos - Vector2(0.0, 2.8), pos + Vector2(0.0, 2.8), Color(1.0, 0.96, 0.78, 0.56), 1.2, true)
		&"newyear":
			# 喜庆红金爆竹碎纸与淡粉红梅小花瓣
			draw_set_transform(pos, float(h % 314) * 0.01, Vector2.ONE)
			draw_rect(Rect2(-2.6, -1.6, 5.2, 3.2), Color(0.94, 0.28, 0.24, 0.48), true)
			draw_rect(Rect2(3.2, 2.0, 3.8, 2.4), Color(1.0, 0.80, 0.26, 0.54), true)
			draw_circle(Vector2(-3.4, 3.4), 1.8, Color(1.0, 0.74, 0.80, 0.52))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		&"christmas":
			# 晶莹六角小雪花与冬青红果点缀
			draw_line(pos - Vector2(3.0, 0.0), pos + Vector2(3.0, 0.0), Color(0.64, 0.84, 0.98, 0.65), 1.2, true)
			draw_line(pos - Vector2(0.0, 3.0), pos + Vector2(0.0, 3.0), Color(0.64, 0.84, 0.98, 0.65), 1.2, true)
			draw_line(pos - Vector2(2.1, 2.1), pos + Vector2(2.1, 2.1), Color(0.76, 0.90, 1.0, 0.52), 1.0, true)
			draw_circle(pos + Vector2(4.0, 3.0), 1.5, Color(0.88, 0.28, 0.30, 0.48))


func _draw_ambient_motes() -> void:
	if _ambient_motes == null or grid == null:
		return
	var board_w: float = float(grid.size.x * Constants.TILE_SIZE)
	var board_h: float = float(grid.size.y * Constants.TILE_SIZE)
	var theme_id: StringName = StringName(map_info.get("tile_theme", &"garden"))
	if theme_id == &"christmas":
		# 圣诞雪镇专属：清柔斜飘雪花与微寒极光光晕
		var frost_a: float = 0.055 + 0.015 * sin(_visual_time * 1.1)
		_ambient_motes.draw_rect(Rect2(0.0, 0.0, board_w, board_h), Color(0.80, 0.92, 1.0, frost_a * 0.45), true)
		for m: Dictionary in _motes:
			var sx: float = fposmod(float(m["x"]) + sin(_visual_time * 1.6 + float(m["phase"])) * 14.0, board_w)
			var sy: float = fposmod(float(m["y"]) + _visual_time * 22.0, board_h)
			var r: float = float(m["r"])
			var sp := Vector2(sx, sy)
			_ambient_motes.draw_circle(sp, r * 1.9, Color(0.76, 0.92, 1.0, 0.28))
			_ambient_motes.draw_circle(sp, r * 0.95, Color(1.0, 1.0, 1.0, 0.86))
		return
	# 柔和暖阳斜射光束（让整张地图洋溢午后花园的温馨治愈感）
	var beam_a: float = 0.042 + 0.014 * sin(_visual_time * 0.9)
	var sun_col := Color(1.0, 0.95, 0.78, beam_a)
	var beam1 := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(board_w * 0.34, 0.0),
		Vector2(board_w * 0.62, board_h), Vector2(board_w * 0.14, board_h)
	])
	var beam2 := PackedVector2Array([
		Vector2(board_w * 0.48, 0.0), Vector2(board_w * 0.74, 0.0),
		Vector2(board_w, board_h * 0.82), Vector2(board_w * 0.72, board_h)
	])
	_ambient_motes.draw_colored_polygon(beam1, sun_col)
	_ambient_motes.draw_colored_polygon(beam2, Color(1.0, 0.94, 0.76, beam_a * 0.75))

	var accent: Color = map_info.get("landmark_color", Color(1.0, 0.88, 0.52)) as Color
	var mote_col := accent.lightened(0.32)
	for m: Dictionary in _motes:
		var pos := Vector2(float(m["x"]), float(m["y"]))
		var r: float = float(m["r"])
		var pulse: float = 0.48 + 0.52 * sin(_visual_time * 2.2 + float(m["phase"]))
		_ambient_motes.draw_circle(pos, r * 2.2, Color(mote_col.r, mote_col.g, mote_col.b, 0.18 * pulse))
		_ambient_motes.draw_circle(pos, r * 0.82, Color(1.0, 0.98, 0.90, 0.58 * pulse))