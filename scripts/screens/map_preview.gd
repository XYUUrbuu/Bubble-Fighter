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

const EMPTY_BACKGROUND: Color = Color(0.90, 0.92, 0.87)

var map_id: StringName = &"garden_arena"

var _grid: Grid = null
var _info: Dictionary = {}


func _ready() -> void:
	_reload()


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
	_info = MapCatalog.get_map_info(map_id)
	if _info.is_empty():
		push_error("地图缩略图缺少地图信息：%s" % String(map_id))
		queue_redraw()
		return

	var path: String = String(_info.get("path", ""))
	if path.is_empty():
		push_error("地图缩略图缺少地图路径：%s" % String(map_id))
		queue_redraw()
		return
	_grid = MapLoader.load_map(path)
	queue_redraw()


func _draw() -> void:
	if _grid == null:
		draw_rect(Rect2(Vector2.ZERO, size), EMPTY_BACKGROUND)
		return

	var cell_size: float = minf(
		size.x / float(_grid.size.x), size.y / float(_grid.size.y)
	)
	var origin: Vector2 = (size - Vector2(_grid.size) * cell_size) * 0.5
	var floor_set: StringName = StringName(_info.get("floor_set", &"grass"))
	var floor_a: Texture2D = GRASS_A if floor_set == &"grass" else STONE_A
	var floor_b: Texture2D = GRASS_B if floor_set == &"grass" else STONE_B
	var floor_tint: Color = Color.WHITE
	var tint_value: Variant = _info.get("floor_tint")
	if tint_value is Color:
		floor_tint = tint_value

	for y in range(_grid.size.y):
		for x in range(_grid.size.x):
			var cell := Vector2i(x, y)
			var cell_rect := Rect2(
				origin + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)
			)
			var floor_texture: Texture2D = floor_a if (x + y) % 2 == 0 else floor_b
			draw_texture_rect(floor_texture, cell_rect, false, floor_tint)

			var obstacle_texture: Texture2D = null
			match _grid.get_cell(cell):
				Grid.CellType.HARD_WALL:
					var is_border: bool = (
						x == 0
						or y == 0
						or x == _grid.size.x - 1
						or y == _grid.size.y - 1
					)
					obstacle_texture = BORDER_WALL if is_border else INNER_WALL
				Grid.CellType.CRATE:
					obstacle_texture = CRATE
				Grid.CellType.STONE_BLOCK:
					obstacle_texture = STONE_BLOCK
			if obstacle_texture != null:
				draw_texture_rect(obstacle_texture, cell_rect, false)

			_draw_gimmick(cell, cell_rect)


func _draw_gimmick(cell: Vector2i, cell_rect: Rect2) -> void:
	match _grid.get_gimmick_type(cell):
		Grid.GimmickType.PORTAL:
			draw_texture_rect(PORTAL, cell_rect, false)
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
		Grid.GimmickType.GATE:
			draw_texture_rect(GATE, cell_rect, false)