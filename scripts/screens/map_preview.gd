class_name MapPreview
extends Control

# 石块在 Grid.CellType 中不是机关，用独立标记参与卡片特性图标。
const STONE_FEATURE: int = -1

const GRASS_A: Texture2D = preload("res://art/tiles/tile_grass_01.png")
const GRASS_B: Texture2D = preload("res://art/tiles/tile_grass_02.png")
const STONE_A: Texture2D = preload("res://art/tiles/tile_stone_01.png")
const STONE_B: Texture2D = preload("res://art/tiles/tile_stone_02.png")
const BORDER_WALL: Texture2D = preload("res://art/tiles/wall_border.png")
const INNER_WALL: Texture2D = preload("res://art/tiles/wall_pillar.png")
const CRATE: Texture2D = preload("res://art/tiles/crate_intact.png")
const STONE_BLOCK: Texture2D = preload("res://art/gimmicks/stone_block_idle.png")
const PORTAL: Texture2D = preload("res://art/gimmicks/portal_01.png")
const CONVEYOR: Texture2D = preload("res://art/gimmicks/conveyor_01.png")
const BOOST_PAD: Texture2D = preload("res://art/gimmicks/boost_01.png")
const GATE: Texture2D = preload("res://art/gimmicks/gate_open.png")

const EMPTY_BACKGROUND: Color = Color(0.94, 0.92, 0.86)

var map_id: StringName = &"garden_arena"
var highlighted: bool = false

var _grid: Grid = null
var _info: Dictionary = {}
var _border_tex: Texture2D = BORDER_WALL
var _pillar_tex: Texture2D = INNER_WALL
var _decor_tex: Texture2D = null
var _crate_tex: Texture2D = CRATE
var _crate_alt_tex: Texture2D = null
var _stall_a_tex: Texture2D = null
var _stall_b_tex: Texture2D = null
var _landmark_tex: Texture2D = null
var _elapsed: float = 0.0


func _ready() -> void:
	_reload()


func _process(delta: float) -> void:
	_elapsed += delta
	if highlighted:
		queue_redraw()


func set_highlighted(value: bool) -> void:
	if highlighted == value:
		return
	highlighted = value
	queue_redraw()


func set_map_id(id: StringName) -> void:
	if id == map_id and _grid != null:
		return
	map_id = id
	_reload()


func get_feature_types() -> Array[int]:
	var features: Array[int] = []
	if _grid == null:
		return features

	for cell: Vector2i in _grid.gimmicks:
		var gimmick_type: int = _grid.get_gimmick_type(cell)
		if gimmick_type >= 0 and not features.has(gimmick_type):
			features.append(gimmick_type)

	for cell_type: int in _grid.cells:
		if cell_type == Grid.CellType.STONE_BLOCK:
			features.append(STONE_FEATURE)
			break
	return features


func _reload() -> void:
	_grid = null
	_border_tex = BORDER_WALL
	_pillar_tex = INNER_WALL
	_decor_tex = null
	_crate_tex = CRATE
	_crate_alt_tex = null
	_stall_a_tex = null
	_stall_b_tex = null
	_landmark_tex = null
	_info = MapCatalog.get_map_info(map_id)
	if _info.is_empty():
		push_error("地图缩略图缺少地图信息：%s" % String(map_id))
		queue_redraw()
		return

	var theme: String = String(_info.get("tile_theme", "garden"))
	if theme != "garden" and not theme.is_empty():
		_border_tex = _load_optional_tex("res://art/tiles/wall_border_%s.png" % theme, BORDER_WALL)
		_pillar_tex = _load_optional_tex("res://art/tiles/wall_pillar_%s.png" % theme, INNER_WALL)
		_crate_tex = _load_optional_tex("res://art/tiles/crate_%s.png" % theme, CRATE)
	if not theme.is_empty():
		_decor_tex = _load_optional_tex("res://art/tiles/decor_%s.png" % theme, null)
		_crate_alt_tex = _load_optional_tex("res://art/tiles/crate_alt_%s.png" % theme, null)
		_stall_a_tex = _load_optional_tex("res://art/landmarks/stall_%s.png" % theme, null)
		_stall_b_tex = _load_optional_tex("res://art/landmarks/stall_b_%s.png" % theme, null)
	var landmark_path: String = String(_info.get("landmark_texture", ""))
	if not landmark_path.is_empty():
		_landmark_tex = _load_optional_tex(landmark_path, null)

	var path: String = String(_info.get("path", ""))
	if path.is_empty():
		push_error("地图缩略图缺少地图路径：%s" % String(map_id))
		queue_redraw()
		return
	_grid = MapLoader.load_map(path)
	queue_redraw()


func _load_optional_tex(path: String, fallback: Texture2D) -> Texture2D:
	if not path.is_empty() and ResourceLoader.exists(path):
		var loaded: Texture2D = ResourceLoader.load(path) as Texture2D
		if loaded != null:
			return loaded
	return fallback


func _draw() -> void:
	if _grid == null:
		draw_rect(Rect2(Vector2.ZERO, size), EMPTY_BACKGROUND)
		return

	var cell_size: float = minf(
		size.x / float(_grid.size.x), size.y / float(_grid.size.y)
	)
	var origin: Vector2 = (size - Vector2(_grid.size) * cell_size) * 0.5
	var board_rect := Rect2(origin, Vector2(_grid.size) * cell_size)
	var floor_set: StringName = StringName(_info.get("floor_set", &"grass"))
	var floor_a: Texture2D = GRASS_A if floor_set == &"grass" else STONE_A
	var floor_b: Texture2D = GRASS_B if floor_set == &"grass" else STONE_B
	var floor_tint: Color = Color(1.0, 0.965, 0.855)
	var tint_value: Variant = _info.get("floor_tint")
	if tint_value is Color:
		floor_tint = tint_value
	var path_tint: Color = Color(1.0, 0.955, 0.865)
	var path_value: Variant = _info.get("path_tint")
	if path_value is Color:
		path_tint = path_value

	var center_cell := Vector2i(_grid.size.x / 2, _grid.size.y / 2)
	var lm_half: int = Constants.CENTER_LANDMARK_HALF_SIZE
	var plaza_half: int = lm_half + 1
	for y: int in range(_grid.size.y):
		for x: int in range(_grid.size.x):
			var cell := Vector2i(x, y)
			var cell_rect := Rect2(
				origin + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)
			)
			var in_plaza: bool = absi(x - center_cell.x) <= plaza_half and absi(y - center_cell.y) <= plaza_half
			var on_cross: bool = (x == center_cell.x or y == center_cell.y) and x > 0 and x < _grid.size.x - 1 and y > 0 and y < _grid.size.y - 1
			var floor_texture: Texture2D = floor_a if (x + y) % 2 == 0 else floor_b
			if floor_set == &"grass" and (in_plaza or on_cross):
				var p_tex: Texture2D = STONE_A if (x + y) % 2 == 0 else STONE_B
				draw_texture_rect(p_tex, cell_rect, false, path_tint)
			else:
				var c_tint: Color = floor_tint.lerp(path_tint, 0.48) if (in_plaza or on_cross) else floor_tint
				draw_texture_rect(floor_texture, cell_rect, false, c_tint)
			if map_id == &"christmas_town" and Constants.CHRISTMAS_ICE_CELLS.has(cell):
				draw_rect(cell_rect.grow(-0.5), Color(0.62, 0.88, 1.0, 0.72), true)
				draw_rect(cell_rect.grow(-0.5), Color(0.92, 0.98, 1.0, 0.82), false, 1.0)

			var in_landmark: bool = absi(x - center_cell.x) <= lm_half and absi(y - center_cell.y) <= lm_half
			var in_stall: bool = (y == 7 and (x == 3 or x == 4 or x == 12 or x == 13))
			if not in_landmark and not in_stall:
				var obstacle_texture: Texture2D = null
				match _grid.get_cell(cell):
					Grid.CellType.HARD_WALL:
						var is_border: bool = (
							x == 0
							or y == 0
							or x == _grid.size.x - 1
							or y == _grid.size.y - 1
						)
						if is_border:
							obstacle_texture = _border_tex
						else:
							var use_decor: bool = Board.is_symmetric_decor_cell(cell, _grid.size)
							obstacle_texture = _decor_tex if (use_decor and _decor_tex != null) else _pillar_tex
					Grid.CellType.CRATE:
						var use_alt: bool = ((x * 3 + y * 5) % 2) == 1
						obstacle_texture = _crate_alt_tex if (use_alt and _crate_alt_tex != null) else _crate_tex
					Grid.CellType.STONE_BLOCK:
						obstacle_texture = STONE_BLOCK
				if obstacle_texture != null:
					draw_texture_rect(obstacle_texture, cell_rect, false)

				_draw_gimmick(cell, cell_rect)

	# 两翼 2×1 特色市集小屋微缩建筑
	for spec: Dictionary in Board.SIDE_BUILDING_LAYOUTS:
		var s_origin: Vector2i = spec["origin"] as Vector2i
		var s_size: Vector2i = spec["size"] as Vector2i
		var variant: int = int(spec.get("variant", 0))
		var s_tex: Texture2D = _stall_b_tex if (variant == 1 and _stall_b_tex != null) else _stall_a_tex
		if s_tex == null:
			continue
		var fw: float = float(s_size.x) * cell_size
		var dw: float = fw * 1.08
		var dh: float = dw * (168.0 / 192.0)
		var sx: float = origin.x + float(s_origin.x) * cell_size + (fw - dw) * 0.5
		var sy: float = origin.y + float(s_origin.y + s_size.y) * cell_size - dh + 1.0
		draw_texture_rect(s_tex, Rect2(Vector2(sx, sy), Vector2(dw, dh)), false)

	# 中央 3×3 温馨绘本围栏地标微缩图标（与局内 3×3 建筑比例一致）
	if _landmark_tex != null:
		var l_center: Vector2 = origin + (Vector2(center_cell) + Vector2(0.5, 0.5)) * cell_size
		var icon_sz: float = cell_size * 3.30
		var top_y: float = l_center.y + cell_size * 1.50 - icon_sz * 0.955
		var icon_rect := Rect2(Vector2(l_center.x - icon_sz * 0.5, top_y), Vector2(icon_sz, icon_sz))
		draw_texture_rect(_landmark_tex, icon_rect, false)

	# 选中时绘制全息战术扫描线与微光边框
	if highlighted:
		var accent: Color = Color(0.48, 0.94, 0.58)
		var accent_value: Variant = _info.get("accent_color")
		if accent_value is Color:
			accent = (accent_value as Color).lightened(0.25)
		var scan_y: float = board_rect.position.y + fposmod(_elapsed * 52.0, board_rect.size.y)
		var scan_col := Color(accent.r, accent.g, accent.b, 0.55)
		draw_line(
			Vector2(board_rect.position.x, scan_y),
			Vector2(board_rect.end.x, scan_y),
			scan_col,
			1.8,
			true,
		)
		draw_rect(
			Rect2(board_rect.position.x, maxf(board_rect.position.y, scan_y - 12.0), board_rect.size.x, minf(12.0, scan_y - board_rect.position.y)),
			Color(accent.r, accent.g, accent.b, 0.14),
		)
		draw_rect(board_rect, Color(accent.r, accent.g, accent.b, 0.55), false, 1.5)


func _draw_gimmick(cell: Vector2i, cell_rect: Rect2) -> void:
	var gtype: int = _grid.get_gimmick_type(cell)
	match gtype:
		Grid.GimmickType.PORTAL:
			draw_texture_rect(PORTAL, cell_rect, false)
			if highlighted:
				var pulse: float = 0.5 + 0.5 * sin(_elapsed * 5.0)
				draw_arc(cell_rect.get_center(), cell_rect.size.x * (0.55 + pulse * 0.25), 0.0, TAU, 14, Color(0.95, 0.52, 0.92, 0.7), 1.4, true)
		Grid.GimmickType.CONVEYOR:
			var direction: Vector2i = _grid.get_gimmick(cell).get(
				"direction", Vector2i.RIGHT
			)
			var centered_rect := Rect2(-cell_rect.size * 0.5, cell_rect.size)
			draw_set_transform(
				cell_rect.get_center(), Vector2(direction).angle(), Vector2.ONE
			)
			draw_texture_rect(CONVEYOR, centered_rect, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Grid.GimmickType.BOOST_PAD:
			draw_texture_rect(BOOST_PAD, cell_rect, false)
			if highlighted:
				var pulse: float = 0.5 + 0.5 * sin(_elapsed * 6.0)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.45, Color(0.98, 0.90, 0.36, 0.28 * pulse))
		Grid.GimmickType.GATE:
			draw_texture_rect(GATE, cell_rect, false)
