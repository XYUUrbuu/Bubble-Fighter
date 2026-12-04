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
const SPRING_PAD: Texture2D = preload("res://art/gimmicks/spring_pad_01.png")
const CHARGE_SHRINE: Texture2D = preload("res://art/gimmicks/charge_shrine_ready.png")
const BOMB_TURRET: Texture2D = preload("res://art/gimmicks/turret_idle.png")
const WINDMILL_BASE: Texture2D = preload("res://art/gimmicks/windmill_base.png")
const WINDMILL_VANES: Texture2D = preload("res://art/gimmicks/windmill_vanes.png")
const FORTUNE_GONG: Texture2D = preload("res://art/gimmicks/fortune_gong_ready.png")
const FROST_TOTEM: Texture2D = preload("res://art/gimmicks/frost_totem_ready.png")
const SKY_ABYSS: Texture2D = preload("res://art/ui/sky_drop_abyss.png")
const SKY_SLAB_A: Texture2D = preload("res://art/tiles/sky_slab_01.png")
const SKY_SLAB_B: Texture2D = preload("res://art/tiles/sky_slab_02.png")
const BOSS_BEHEMOTH: Texture2D = preload("res://art/bosses/boss_compute_behemoth.png")
const BOSS_SNOWMAN: Texture2D = preload("res://art/bosses/boss_snowman_king.png")

const EMPTY_BACKGROUND: Color = Color(0.94, 0.92, 0.86)

var map_id: StringName = &"garden_arena"
var highlighted: bool = false
var panoramic_mode: bool = false
var preview_game_mode: StringName = &"survival"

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
var _transition_progress: float = 1.0


func _ready() -> void:
	_reload()


func _process(delta: float) -> void:
	_elapsed += delta
	if _transition_progress < 1.0:
		_transition_progress = minf(_transition_progress + delta * 4.8, 1.0)
		queue_redraw()
	elif highlighted or panoramic_mode:
		queue_redraw()


func set_highlighted(value: bool) -> void:
	if highlighted == value:
		return
	highlighted = value
	queue_redraw()


func set_panoramic_mode(enabled: bool, game_mode: StringName = &"survival") -> void:
	panoramic_mode = enabled
	preview_game_mode = game_mode
	queue_redraw()


func set_map_id(id: StringName) -> void:
	if id == map_id and _grid != null:
		return
	map_id = id
	_transition_progress = 0.0 if panoramic_mode else 1.0
	_reload()


func get_feature_types() -> Array[int]:
	var features: Array[int] = []
	if _grid == null:
		return features

	for cell: Vector2i in _grid.gimmicks:
		var gimmick_type: int = _grid.get_gimmick_type(cell)
		if gimmick_type >= 0 and not features.has(gimmick_type):
			features.append(gimmick_type)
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

	var pad: float = 8.0 if panoramic_mode else 0.0
	var avail: Vector2 = Vector2(maxf(size.x - pad * 2.0, 16.0), maxf(size.y - pad * 2.0, 16.0))
	var cell_size: float = minf(
		avail.x / float(_grid.size.x), avail.y / float(_grid.size.y)
	)
	var board_px: Vector2 = Vector2(_grid.size) * cell_size
	var origin: Vector2 = (size - board_px) * 0.5
	var board_rect := Rect2(origin, board_px)

	var is_sky_drop: bool = panoramic_mode and preview_game_mode == &"sky_drop"
	var is_boss_raid: bool = panoramic_mode and preview_game_mode == &"boss_raid"

	if panoramic_mode:
		var bg_col: Color = Color(0.845, 0.920, 0.985) if is_sky_drop else Color(0.90, 0.94, 0.90)
		var bg_val: Variant = _info.get("backdrop_color")
		if not is_sky_drop and bg_val is Color:
			bg_col = bg_val as Color
		draw_rect(Rect2(Vector2.ZERO, size), bg_col, true)
		# 柔和地图外框阴影，呈现立体微缩沙盘质感
		draw_rect(
			Rect2(board_rect.position + Vector2(3.0, 5.0), board_rect.size),
			Color(0.14, 0.16, 0.14, 0.22),
			true
		)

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

	if is_sky_drop:
		var inner_rect := Rect2(
			origin + Vector2(cell_size, cell_size),
			Vector2(float(_grid.size.x - 2) * cell_size, float(_grid.size.y - 2) * cell_size)
		)
		draw_texture_rect(SKY_ABYSS, inner_rect, false)

	for y: int in range(_grid.size.y):
		for x: int in range(_grid.size.x):
			var cell := Vector2i(x, y)
			var cell_rect := Rect2(
				origin + Vector2(x, y) * cell_size, Vector2(cell_size, cell_size)
			)
			var is_border: bool = (
				x == 0
				or y == 0
				or x == _grid.size.x - 1
				or y == _grid.size.y - 1
			)
			if is_sky_drop:
				if is_border:
					draw_texture_rect(_border_tex, cell_rect, false)
				else:
					var slab_tex: Texture2D = SKY_SLAB_A if (x + y) % 2 == 0 else SKY_SLAB_B
					draw_texture_rect(slab_tex, cell_rect, false)
				continue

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
				draw_rect(cell_rect.grow(-0.5), Color(0.92, 0.98, 1.0, 0.84), false, 1.2)
				if panoramic_mode:
					var shimmer: float = 0.45 + 0.55 * sin(_elapsed * 3.2 + float(x + y) * 0.7)
					draw_line(
						cell_rect.position + Vector2(cell_size * 0.22, cell_size * 0.24),
						cell_rect.position + Vector2(cell_size * 0.50, cell_size * 0.24),
						Color(1.0, 1.0, 1.0, 0.45 * shimmer),
						1.4,
						true
					)

			var in_landmark: bool = absi(x - center_cell.x) <= lm_half and absi(y - center_cell.y) <= lm_half
			var in_stall: bool = (not is_boss_raid) and (y == 7 and (x == 3 or x == 4 or x == 12 or x == 13))
			var clear_for_boss: bool = is_boss_raid and in_plaza and not in_landmark
			if not in_landmark and not in_stall and not clear_for_boss:
				var obstacle_texture: Texture2D = null
				match _grid.get_cell(cell):
					Grid.CellType.HARD_WALL:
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

	if not is_sky_drop:
		# 两翼 2×1 特色市集小屋微缩建筑（Boss 突袭模式隐藏）
		if not is_boss_raid:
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

		# 中央 3×3 温馨绘本围栏地标（或 Boss 合作突袭模式下的巨型 Boss！）
		var l_center: Vector2 = origin + (Vector2(center_cell) + Vector2(0.5, 0.5)) * cell_size
		if is_boss_raid:
			var bpulse: float = 0.5 + 0.5 * sin(_elapsed * 4.2)
			var boss_col: Color = Color(0.26, 0.72, 0.98) if map_id == &"christmas_town" else Color(0.96, 0.36, 0.24)
			draw_circle(l_center, cell_size * (1.72 + 0.14 * bpulse), Color(boss_col.r, boss_col.g, boss_col.b, 0.18 + 0.08 * bpulse))
			draw_arc(l_center, cell_size * (1.78 + 0.10 * bpulse), 0.0, TAU, 36, Color(boss_col.r, boss_col.g, boss_col.b, 0.72), 2.2, true)
			var boss_tex: Texture2D = BOSS_SNOWMAN if map_id == &"christmas_town" else BOSS_BEHEMOTH
			var b_sz: float = cell_size * 3.15
			var bob_y: float = sin(_elapsed * 3.2) * 2.5
			draw_texture_rect(boss_tex, Rect2(l_center - Vector2(b_sz * 0.5, b_sz * 0.56) + Vector2(0.0, bob_y), Vector2(b_sz, b_sz)), false)
		elif _landmark_tex != null:
			var icon_sz: float = cell_size * 3.30
			var top_y: float = l_center.y + cell_size * 1.50 - icon_sz * 0.955
			var icon_rect := Rect2(Vector2(l_center.x - icon_sz * 0.5, top_y), Vector2(icon_sz, icon_sz))
			draw_texture_rect(_landmark_tex, icon_rect, false)

	# 全景展示模式专属氛围点缀（四角出生点柔光环、圣诞飘雪、新春金灯火星点、柔和切换过渡）
	if panoramic_mode:
		var sp_pulse: float = 0.5 + 0.5 * sin(_elapsed * 3.8)
		if is_sky_drop:
			var quad_centers: Array[Vector2] = [
				origin + Vector2(3.5, 3.5) * cell_size,
				origin + Vector2(float(_grid.size.x) - 3.5, 3.5) * cell_size,
				origin + Vector2(3.5, float(_grid.size.y) - 3.5) * cell_size,
				origin + Vector2(float(_grid.size.x) - 3.5, float(_grid.size.y) - 3.5) * cell_size,
			]
			var quad_cols: Array[Color] = [
				Color(0.95, 0.76, 0.22),
				Color(0.76, 0.58, 0.96),
				Color(0.96, 0.64, 0.42),
				Color(0.36, 0.72, 0.96),
			]
			for qi: int in range(quad_centers.size()):
				var qc: Color = quad_cols[qi]
				draw_circle(quad_centers[qi], cell_size * 1.15, Color(qc.r, qc.g, qc.b, 0.16 + 0.06 * sp_pulse))
				draw_arc(quad_centers[qi], cell_size * 1.15, 0.0, TAU, 24, Color(qc.r, qc.g, qc.b, 0.72), 2.0, true)
		else:
			for sp_cell: Vector2i in _grid.spawn_points:
				var sp_pos: Vector2 = origin + (Vector2(sp_cell) + Vector2(0.5, 0.5)) * cell_size
				draw_circle(sp_pos, cell_size * (0.32 + 0.06 * sp_pulse), Color(0.42, 0.92, 0.66, 0.24))
				draw_arc(sp_pos, cell_size * (0.34 + 0.06 * sp_pulse), 0.0, TAU, 18, Color(0.28, 0.78, 0.52, 0.76), 1.8, true)

		if map_id == &"christmas_town" and not is_sky_drop:
			for fl_i: int in range(18):
				var fx: float = board_rect.position.x + fposmod(float(fl_i) * 73.1 + sin(_elapsed * 1.1 + float(fl_i)) * 14.0, board_rect.size.x)
				var fy: float = board_rect.position.y + fposmod(float(fl_i) * 49.7 + _elapsed * (18.0 + float(fl_i % 4) * 5.0), board_rect.size.y)
				draw_circle(Vector2(fx, fy), 2.0 + float(fl_i % 2) * 1.1, Color(1.0, 1.0, 1.0, 0.68))
		elif map_id == &"newyear_fair" and not is_sky_drop:
			for sp_i: int in range(12):
				var sx: float = board_rect.position.x + fposmod(float(sp_i) * 97.3 + cos(_elapsed * 1.2 + float(sp_i)) * 10.0, board_rect.size.x)
				var sy: float = board_rect.position.y + fposmod(float(sp_i) * 61.9 - _elapsed * 14.0, board_rect.size.y)
				var g_alpha: float = 0.40 + 0.38 * sin(_elapsed * 4.5 + float(sp_i))
				draw_circle(Vector2(sx, sy), 2.4, Color(1.0, 0.84, 0.28, g_alpha))

		var accent_p: Color = Color(0.42, 0.78, 0.50)
		var av_p: Variant = _info.get("accent_color")
		if av_p is Color:
			accent_p = (av_p as Color).darkened(0.08)
		draw_rect(board_rect, Color(accent_p.r, accent_p.g, accent_p.b, 0.68), false, 2.5)
		if _transition_progress < 1.0:
			var flash_a: float = (1.0 - _transition_progress) * 0.32
			draw_rect(board_rect, Color(1.0, 0.99, 0.94, flash_a), true)
	elif highlighted:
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
			if highlighted or panoramic_mode:
				var pulse: float = 0.5 + 0.5 * sin(_elapsed * 5.0)
				draw_arc(cell_rect.get_center(), cell_rect.size.x * (0.55 + pulse * 0.25), 0.0, TAU, 14, Color(0.95, 0.52, 0.92, 0.7), 1.6, true)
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
			if highlighted or panoramic_mode:
				var pulse: float = 0.5 + 0.5 * sin(_elapsed * 6.0)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.45, Color(0.98, 0.90, 0.36, 0.28 * pulse))
		Grid.GimmickType.GATE:
			draw_texture_rect(GATE, cell_rect, false)
		Grid.GimmickType.SPRING_PAD:
			if highlighted or panoramic_mode:
				var sp_p: float = 0.5 + 0.5 * sin(_elapsed * 5.2)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.48, Color(1.0, 0.56, 0.44, 0.24 + 0.14 * sp_p))
			draw_texture_rect(SPRING_PAD, cell_rect.grow(cell_rect.size.x * 0.04), false)
		Grid.GimmickType.CHARGE_SHRINE:
			if highlighted or panoramic_mode:
				var sh_p: float = 0.5 + 0.5 * sin(_elapsed * 4.6)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.52, Color(0.36, 0.94, 0.96, 0.24 + 0.14 * sh_p))
				draw_arc(cell_rect.get_center(), cell_rect.size.x * (0.50 + 0.12 * sh_p), 0.0, TAU, 16, Color(1.0, 0.88, 0.36, 0.72), 1.5, true)
			var sh_rect := Rect2(
				cell_rect.position + Vector2(-cell_rect.size.x * 0.06, -cell_rect.size.y * 0.16),
				cell_rect.size * Vector2(1.12, 1.18)
			)
			draw_texture_rect(CHARGE_SHRINE, sh_rect, false)
		Grid.GimmickType.BOMB_TURRET:
			var aim_dir: Vector2i = _grid.get_gimmick(cell).get("direction", Vector2i.RIGHT)
			if highlighted or panoramic_mode:
				var tp: float = 0.5 + 0.5 * sin(_elapsed * 5.6)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.48, Color(0.96, 0.54, 0.68, 0.22 + 0.14 * tp))
			var centered_t := Rect2(-cell_rect.size * 0.54, cell_rect.size * 1.08)
			draw_set_transform(cell_rect.get_center(), Vector2(aim_dir).angle(), Vector2.ONE)
			draw_texture_rect(BOMB_TURRET, centered_t, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Grid.GimmickType.WIND_MILL:
			if highlighted or panoramic_mode:
				var wp: float = 0.5 + 0.5 * sin(_elapsed * 4.8)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.50, Color(0.42, 0.88, 0.80, 0.22 + 0.12 * wp))
			draw_texture_rect(WINDMILL_BASE, cell_rect.grow(cell_rect.size.x * 0.03), false)
			var vr := Rect2(-cell_rect.size * 0.54, cell_rect.size * 1.08)
			draw_set_transform(cell_rect.get_center(), _elapsed * 2.2, Vector2.ONE)
			draw_texture_rect(WINDMILL_VANES, vr, false)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		Grid.GimmickType.FORTUNE_GONG:
			if highlighted or panoramic_mode:
				var gp: float = 0.5 + 0.5 * sin(_elapsed * 4.8)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.52, Color(1.0, 0.76, 0.28, 0.24 + 0.14 * gp))
			var g_rect := Rect2(
				cell_rect.position + Vector2(-cell_rect.size.x * 0.05, -cell_rect.size.y * 0.12),
				cell_rect.size * Vector2(1.10, 1.14)
			)
			draw_texture_rect(FORTUNE_GONG, g_rect, false)
		Grid.GimmickType.FROST_TOTEM:
			if highlighted or panoramic_mode:
				var fp: float = 0.5 + 0.5 * sin(_elapsed * 4.5)
				draw_circle(cell_rect.get_center(), cell_rect.size.x * 0.52, Color(0.54, 0.88, 1.0, 0.24 + 0.14 * fp))
				draw_arc(cell_rect.get_center(), cell_rect.size.x * (0.50 + 0.10 * fp), 0.0, TAU, 16, Color(0.76, 0.94, 1.0, 0.74), 1.5, true)
			var f_rect := Rect2(
				cell_rect.position + Vector2(-cell_rect.size.x * 0.06, -cell_rect.size.y * 0.16),
				cell_rect.size * Vector2(1.12, 1.18)
			)
			draw_texture_rect(FROST_TOTEM, f_rect, false)
