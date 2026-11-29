class_name CenterLandmarkSystem
extends Node2D

signal volley_launched(count: int)
signal pickup_landed(cell: Vector2i, pickup_type: int)

const LANDMARK_TEXTURES: Dictionary = {
	&"garden": preload("res://art/landmarks/landmark_garden.png"),
	&"rose": preload("res://art/landmarks/landmark_rose.png"),
	&"nursery": preload("res://art/landmarks/landmark_nursery.png"),
	&"starleaf": preload("res://art/landmarks/landmark_starleaf.png"),
	&"newyear": preload("res://art/landmarks/landmark_newyear.png"),
	&"christmas": preload("res://art/landmarks/landmark_christmas.png"),
}

const ANTICIPATION_WINDOW_SECONDS: float = 2.0
const STAGGER_DELAY_SECONDS: float = 0.14
const MONUMENT_VISUAL_SIZE: float = 152.0
const MONUMENT_BOTTOM_OFFSET: float = 69.0
const MONUMENT_BASE_RATIO_Y: float = 0.955

var _board: Board = null
var _pickups: PickupSystem = null
var _tokens: TokenSystem = null
var _actors: Array[Player] = []

var _theme_id: StringName = &"garden"
var _landmark_name: String = "绿荫花亭"
var _supply_label: String = "花亭补给"
var _landmark_color: Color = Color(0.95, 0.86, 0.36)
var _landmark_texture: Texture2D = null

var _ground_fx: Node2D = null
var _monument_layer: Node2D = null
var _air_fx: Node2D = null

var _active: bool = false
var next_toss_in: float = Constants.CENTER_LANDMARK_FIRST_TOSS_SECONDS
var _current_cycle_duration: float = Constants.CENTER_LANDMARK_FIRST_TOSS_SECONDS
var _visual_time: float = 0.0
var _hop_elapsed: float = 99.0
var _pulse_ring_elapsed: float = 99.0
var _in_flight: Array[Dictionary] = []
var _landing_ripples: Array[Dictionary] = []
var _ambient_particles: Array[Dictionary] = []
var _total_tossed_count: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)
	set_process(false)


func setup(
	board: Board,
	pickups: PickupSystem,
	tokens: TokenSystem,
	actors: Array[Player]
) -> void:
	_board = board
	_pickups = pickups
	_tokens = tokens
	_actors = actors
	_rng.randomize()

	_theme_id = StringName(_board.map_info.get("tile_theme", &"garden")) if _board != null else &"garden"
	_landmark_name = String(_board.map_info.get("landmark_name", "绿荫花亭")) if _board != null else "绿荫花亭"
	_supply_label = String(_board.map_info.get("landmark_supply_label", "中央补给")) if _board != null else "中央补给"
	var col_val: Variant = _board.map_info.get("landmark_color") if _board != null else null
	_landmark_color = col_val as Color if col_val is Color else Color(0.95, 0.86, 0.36)
	_landmark_texture = LANDMARK_TEXTURES.get(_theme_id, LANDMARK_TEXTURES[&"garden"]) as Texture2D

	next_toss_in = Constants.CENTER_LANDMARK_FIRST_TOSS_SECONDS
	_current_cycle_duration = Constants.CENTER_LANDMARK_FIRST_TOSS_SECONDS
	_visual_time = 0.0
	_hop_elapsed = 99.0
	_pulse_ring_elapsed = 99.0
	_in_flight.clear()
	_landing_ripples.clear()
	_total_tossed_count = 0

	_ensure_layers()
	_init_ambient_particles()
	_active = true
	set_physics_process(true)
	set_process(true)
	_redraw_layers()


func stop() -> void:
	_active = false
	set_physics_process(false)
	set_process(false)
	_redraw_layers()


func get_landmark_cell() -> Vector2i:
	if _board == null or _board.grid == null:
		return Vector2i(-1, -1)
	return _board.grid.landmark_cell


func get_landmark_name() -> String:
	return _landmark_name


func get_landmark_texture() -> Texture2D:
	return _landmark_texture


func get_in_flight_count() -> int:
	return _in_flight.size()


func get_total_tossed_count() -> int:
	return _total_tossed_count


func _ensure_layers() -> void:
	if _ground_fx == null:
		_ground_fx = Node2D.new()
		_ground_fx.name = "LandmarkGroundFx"
		_ground_fx.z_index = 1
		_ground_fx.draw.connect(_draw_ground_fx)
		add_child(_ground_fx)

	if _monument_layer == null:
		_monument_layer = Node2D.new()
		_monument_layer.name = "LandmarkMonument"
		_monument_layer.draw.connect(_draw_monument)
		add_child(_monument_layer)
	var lcell: Vector2i = get_landmark_cell()
	var bottom_row: int = (lcell.y if lcell.y >= 0 else 7) + Constants.CENTER_LANDMARK_HALF_SIZE
	_monument_layer.z_index = 3 + clampi(bottom_row, 0, 15)

	if _air_fx == null:
		_air_fx = Node2D.new()
		_air_fx.name = "LandmarkAirFx"
		_air_fx.z_index = 24
		_air_fx.draw.connect(_draw_air_fx)
		add_child(_air_fx)


func _init_ambient_particles() -> void:
	_ambient_particles.clear()
	for i: int in range(12):
		_ambient_particles.append({
			"angle": TAU * float(i) / 12.0,
			"height": _rng.randf_range(0.0, 1.0),
			"speed": _rng.randf_range(0.24, 0.46),
			"radius": _rng.randf_range(44.0, 74.0),
			"size": _rng.randf_range(2.6, 4.6),
		})


func _is_landmark_present() -> bool:
	if _board == null or _board.grid == null:
		return false
	return _board.grid.is_landmark_intact()


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	_advance_in_flight(delta)

	if not _is_landmark_present():
		return

	next_toss_in = maxf(next_toss_in - delta, 0.0)
	if next_toss_in <= 0.0:
		trigger_toss_volley()
		_current_cycle_duration = Constants.CENTER_LANDMARK_INTERVAL_SECONDS
		next_toss_in = Constants.CENTER_LANDMARK_INTERVAL_SECONDS


func _process(delta: float) -> void:
	_visual_time += delta
	if _hop_elapsed < 1.2:
		_hop_elapsed += delta
	if _pulse_ring_elapsed < 1.2:
		_pulse_ring_elapsed += delta

	for p: Dictionary in _ambient_particles:
		p["height"] = fposmod(float(p["height"]) + float(p["speed"]) * delta, 1.0)
		p["angle"] = float(p["angle"]) + delta * 0.75

	var kept_ripples: Array[Dictionary] = []
	for rip: Dictionary in _landing_ripples:
		var elapsed: float = float(rip["elapsed"]) + delta
		if elapsed < 0.55:
			rip["elapsed"] = elapsed
			kept_ripples.append(rip)
	_landing_ripples = kept_ripples

	_redraw_layers()


func trigger_toss_volley(forced_count: int = -1) -> int:
	if not _is_landmark_present() or _pickups == null:
		return 0

	var current_total: int = _pickups.get_pickup_count() + _in_flight.size()
	var budget: int = Constants.CENTER_LANDMARK_MAX_MAP_PICKUPS - current_total
	if budget <= 0:
		return 0

	var desired: int = forced_count if forced_count > 0 else _rng.randi_range(
		Constants.CENTER_LANDMARK_TOSS_MIN_COUNT,
		Constants.CENTER_LANDMARK_TOSS_MAX_COUNT
	)
	var toss_count: int = mini(desired, budget)
	var targets: Array[Vector2i] = _select_toss_targets(toss_count)
	if targets.is_empty():
		return 0

	var origin_global: Vector2 = _board.grid_to_global(_board.grid.landmark_cell)
	var launched: int = 0
	for i: int in range(targets.size()):
		var target_cell: Vector2i = targets[i]
		var pickup_type: int = _roll_toss_pickup_type()
		var target_global: Vector2 = _board.grid_to_global(target_cell)
		var dist: float = origin_global.distance_to(target_global)
		var arc_h: float = clampf(dist * 0.44, 62.0, 126.0)
		var glow_col: Color = Pickup.GLOW_COLORS.get(pickup_type, _landmark_color) as Color
		_in_flight.append({
			"target_cell": target_cell,
			"pickup_type": pickup_type,
			"start_pos": origin_global + Vector2(0.0, -48.0),
			"start_ground": origin_global,
			"end_pos": target_global,
			"arc_height": arc_h,
			"delay": float(i) * STAGGER_DELAY_SECONDS,
			"elapsed": 0.0,
			"duration": Constants.CENTER_LANDMARK_FLIGHT_SECONDS,
			"spin_dir": 1.0 if i % 2 == 0 else -1.0,
			"color": Color(glow_col.r, glow_col.g, glow_col.b, 1.0),
		})
		launched += 1

	if launched > 0:
		_hop_elapsed = 0.0
		_pulse_ring_elapsed = 0.0
		Audio.play_sfx(&"boost")
		Events.floating_text_requested.emit(
			origin_global + Vector2(0.0, -68.0),
			"✦ %s ×%d!" % [_supply_label, launched],
			_landmark_color.lightened(0.22)
		)
		volley_launched.emit(launched)
		_redraw_layers()
	return launched


func _advance_in_flight(delta: float) -> void:
	if _in_flight.is_empty():
		return
	var remaining: Array[Dictionary] = []
	for proj: Dictionary in _in_flight:
		var delay: float = float(proj["delay"])
		if delay > 0.0:
			proj["delay"] = maxf(delay - delta, 0.0)
			remaining.append(proj)
			continue
		var elapsed: float = float(proj["elapsed"]) + delta
		proj["elapsed"] = elapsed
		var duration: float = float(proj["duration"])
		if elapsed >= duration:
			_complete_toss_landing(proj)
		else:
			remaining.append(proj)
	_in_flight = remaining


func _complete_toss_landing(proj: Dictionary) -> void:
	if _board == null or _board.grid == null or _pickups == null:
		return
	var target_cell: Vector2i = proj["target_cell"] as Vector2i
	var pickup_type: int = int(proj["pickup_type"])
	var spawn_cell: Vector2i = target_cell
	if not _is_cell_valid_for_landing(spawn_cell):
		spawn_cell = _find_fallback_neighbor(target_cell)
	if spawn_cell.x < 0:
		return

	if _pickups.spawn_airdrop_pickup(spawn_cell, pickup_type):
		_total_tossed_count += 1
		_landing_ripples.append({
			"pos": _board.grid_to_global(spawn_cell),
			"elapsed": 0.0,
			"color": proj["color"] as Color,
		})
		Audio.play_sfx(&"pickup")
		pickup_landed.emit(spawn_cell, pickup_type)


func _select_toss_targets(count: int) -> Array[Vector2i]:
	var reserved: Dictionary = {}
	for proj: Dictionary in _in_flight:
		reserved[proj["target_cell"] as Vector2i] = true

	var center: Vector2i = _board.grid.landmark_cell
	var preferred: Array[Vector2i] = []
	var fallback: Array[Vector2i] = []

	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var c := Vector2i(x, y)
			if reserved.has(c):
				continue
			if not _is_cell_valid_for_landing(c):
				continue
			var manhattan: int = absi(c.x - center.x) + absi(c.y - center.y)
			if manhattan >= 3 and manhattan <= 7:
				preferred.append(c)
			elif manhattan >= 2:
				fallback.append(c)

	_shuffle_cells(preferred)
	_shuffle_cells(fallback)

	var result: Array[Vector2i] = []
	# 优先挑选分布更分散的格点，避免两件道具堆在同一小块区域
	for c: Vector2i in preferred:
		if result.size() >= count:
			break
		var too_close: bool = false
		for chosen: Vector2i in result:
			if absi(c.x - chosen.x) + absi(c.y - chosen.y) <= 2:
				too_close = true
				break
		if not too_close:
			result.append(c)

	for pool: Array[Vector2i] in [preferred, fallback]:
		for c: Vector2i in pool:
			if result.size() >= count:
				break
			if not result.has(c):
				result.append(c)
	return result


func _is_cell_valid_for_landing(cell: Vector2i) -> bool:
	if _board == null or _board.grid == null:
		return false
	if not _board.grid.is_walkable(cell):
		return false
	if not _board.grid.get_gimmick(cell).is_empty():
		return false
	if _pickups != null and _pickups.has_pickup(cell):
		return false
	if _tokens != null and _tokens.has_token(cell):
		return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return false
	return true


func _find_fallback_neighbor(origin: Vector2i) -> Vector2i:
	for dir: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var n: Vector2i = origin + dir
		if _is_cell_valid_for_landing(n):
			return n
	return Vector2i(-1, -1)


func _roll_toss_pickup_type() -> int:
	if _pickups != null and _pickups.has_method("_roll_random_pickup_type"):
		return _pickups._roll_random_pickup_type()
	return _rng.randi_range(Pickup.Type.RANGE, Pickup.Type.SPEED)


func _shuffle_cells(cells: Array[Vector2i]) -> void:
	for i: int in range(cells.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = cells[i]
		cells[i] = cells[j]
		cells[j] = tmp


func _redraw_layers() -> void:
	if _ground_fx != null:
		_ground_fx.queue_redraw()
	if _monument_layer != null:
		_monument_layer.queue_redraw()
	if _air_fx != null:
		_air_fx.queue_redraw()


func _draw_ground_fx() -> void:
	if _board == null or _board.grid == null:
		return

	if _is_landmark_present():
		var center: Vector2 = _ground_fx.to_local(_board.grid_to_global(_board.grid.landmark_cell))
		var tile: float = float(Constants.TILE_SIZE)

		# 1. 3×3 中央建筑外圈循环充能光环（清晰可见下一次抛道具倒计时）
		var progress: float = clampf(1.0 - next_toss_in / maxf(_current_cycle_duration, 0.1), 0.0, 1.0)
		var ring_r: float = tile * 1.72
		var foot_pos: Vector2 = center + Vector2(0.0, 8.0)
		_ground_fx.draw_set_transform(foot_pos, 0.0, Vector2(1.0, 0.88))
		_ground_fx.draw_arc(Vector2.ZERO, ring_r, 0.0, TAU, 48, Color(0.06, 0.14, 0.12, 0.24), 4.2, true)
		var arc_col: Color = _landmark_color
		if next_toss_in <= ANTICIPATION_WINDOW_SECONDS:
			var warn_p: float = 0.65 + 0.35 * sin(_visual_time * 14.0)
			arc_col = _landmark_color.lightened(0.32 * warn_p)
			_ground_fx.draw_circle(Vector2.ZERO, ring_r * (0.96 + 0.06 * warn_p), Color(arc_col.r, arc_col.g, arc_col.b, 0.16 * warn_p))
		_ground_fx.draw_arc(
			Vector2.ZERO,
			ring_r,
			-PI * 0.5,
			-PI * 0.5 + TAU * progress,
			48,
			Color(arc_col.r, arc_col.g, arc_col.b, 0.86),
			4.0,
			true
		)

		# 2. 抛掷瞬间扩散的大型主题冲击光波
		if _pulse_ring_elapsed < 0.78:
			var pt: float = _pulse_ring_elapsed / 0.78
			var pr: float = lerpf(ring_r * 0.88, tile * 3.15, 1.0 - pow(1.0 - pt, 2.0))
			_ground_fx.draw_arc(
				Vector2.ZERO,
				pr,
				0.0,
				TAU,
				48,
				Color(_landmark_color.r, _landmark_color.g, _landmark_color.b, 0.82 * (1.0 - pt)),
				4.5 * (1.0 - pt * 0.5),
				true
			)
		_ground_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. 飞行中道具的地面落点光圈与实时移动影子
	for proj: Dictionary in _in_flight:
		if float(proj["delay"]) > 0.0:
			continue
		var t: float = clampf(float(proj["elapsed"]) / maxf(float(proj["duration"]), 0.01), 0.0, 1.0)
		var start_g: Vector2 = _ground_fx.to_local(proj["start_ground"] as Vector2)
		var end_g: Vector2 = _ground_fx.to_local(proj["end_pos"] as Vector2)
		var col: Color = proj["color"] as Color

		# 落点目标预警脉冲圈
		var pulse: float = 0.78 + 0.22 * sin(_visual_time * 16.0)
		var target_r: float = lerpf(16.0, 11.0, t) * pulse
		_ground_fx.draw_circle(end_g, target_r, Color(col.r, col.g, col.b, 0.16 + 0.14 * t))
		_ground_fx.draw_arc(end_g, target_r, 0.0, TAU, 22, Color(col.r, col.g, col.b, 0.82), 2.0, true)

		# 沿地面滑动的椭圆阴影（越高越小，落回时变大）
		var height_norm: float = 4.0 * t * (1.0 - t)
		var shadow_pos: Vector2 = start_g.lerp(end_g, t) + Vector2(0.0, 10.0)
		var s_scale: float = lerpf(1.0, 0.45, height_norm)
		_ground_fx.draw_set_transform(shadow_pos, 0.0, Vector2(s_scale, 0.40 * s_scale))
		_ground_fx.draw_circle(Vector2.ZERO, 14.0, Color(0.04, 0.10, 0.08, 0.34 * s_scale))
		_ground_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 道具落地瞬间绽放的柔光涟漪
	for rip: Dictionary in _landing_ripples:
		var rt: float = clampf(float(rip["elapsed"]) / 0.55, 0.0, 1.0)
		var pos: Vector2 = _ground_fx.to_local(rip["pos"] as Vector2)
		var col: Color = rip["color"] as Color
		_ground_fx.draw_arc(pos, lerpf(10.0, 28.0, rt), 0.0, TAU, 24, Color(col.r, col.g, col.b, 0.88 * (1.0 - rt)), 2.6 * (1.0 - rt * 0.5), true)


func _draw_monument() -> void:
	if not _is_landmark_present() or _landmark_texture == null:
		return

	var base_pos: Vector2 = _monument_layer.to_local(_board.grid_to_global(_board.grid.landmark_cell))
	var scale_vec := Vector2.ONE
	var y_hop: float = 0.0

	# 1. 蓄力预警呼吸 + 抛掷沉稳弹性跃动（适配 3×3 宏伟地标量感）
	if _hop_elapsed < 0.62:
		var ht: float = _hop_elapsed / 0.62
		if ht < 0.18:
			var k: float = ht / 0.18
			scale_vec = Vector2(lerpf(1.0, 1.07, k), lerpf(1.0, 0.93, k))
			y_hop = lerpf(0.0, 3.0, k)
		elif ht < 0.52:
			var k: float = (ht - 0.18) / 0.34
			var arc: float = sin(k * PI)
			scale_vec = Vector2(lerpf(1.05, 0.96, arc), lerpf(0.95, 1.08, arc))
			y_hop = -9.0 * arc
		else:
			var k: float = (ht - 0.52) / 0.48
			var damp: float = sin(k * PI * 2.0) * (1.0 - k) * 0.032
			scale_vec = Vector2(1.0 + damp, 1.0 - damp)
			y_hop = 0.0
	elif next_toss_in <= ANTICIPATION_WINDOW_SECONDS:
		var freq: float = lerpf(7.0, 15.0, 1.0 - next_toss_in / ANTICIPATION_WINDOW_SECONDS)
		var wobble: float = sin(_visual_time * freq) * 0.025
		scale_vec = Vector2(1.0 + wobble, 1.0 - wobble)
	else:
		var breath: float = sin(_visual_time * 2.2) * 0.010
		scale_vec = Vector2(1.0 + breath, 1.0 - breath)

	# 2. 3×3 温馨绘本围栏底座柔和暖褐落地投影
	_monument_layer.draw_set_transform(base_pos + Vector2(0.0, 48.0), 0.0, Vector2(1.0, 0.34))
	_monument_layer.draw_circle(Vector2.ZERO, 74.0, Color(0.28, 0.18, 0.12, 0.20))
	_monument_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3. 蓄力/抛掷时的宏伟背光光晕
	if next_toss_in <= ANTICIPATION_WINDOW_SECONDS or _hop_elapsed < 0.62:
		var glow_a: float = 0.22 + 0.16 * sin(_visual_time * 12.0)
		if _hop_elapsed < 0.62:
			glow_a = 0.38 * (1.0 - _hop_elapsed / 0.62)
		_monument_layer.draw_circle(
			base_pos + Vector2(0.0, -10.0),
			78.0,
			Color(_landmark_color.r, _landmark_color.g, _landmark_color.b, glow_a)
		)

	# 4. 绘制与 3×3 碰撞格严丝合缝的宏伟手绘中央建筑
	var pivot := base_pos + Vector2(0.0, MONUMENT_BOTTOM_OFFSET + y_hop)
	_monument_layer.draw_set_transform(pivot, 0.0, scale_vec)
	var top_from_pivot: float = -MONUMENT_VISUAL_SIZE * MONUMENT_BASE_RATIO_Y
	var draw_rect := Rect2(
		Vector2(-MONUMENT_VISUAL_SIZE * 0.5, top_from_pivot),
		Vector2(MONUMENT_VISUAL_SIZE, MONUMENT_VISUAL_SIZE)
	)
	_monument_layer.draw_texture_rect(_landmark_texture, draw_rect, false)
	_monument_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. 地图专属生态微粒（环绕整座 3×3 建筑升腾）
	for p: Dictionary in _ambient_particles:
		var h: float = float(p["height"])
		var ang: float = float(p["angle"])
		var rad: float = float(p["radius"]) * (0.80 + 0.28 * sin(h * PI))
		var p_pos := base_pos + Vector2(cos(ang) * rad, 40.0 - h * 116.0)
		var alpha: float = sin(h * PI) * 0.88
		var sz: float = float(p["size"]) * (0.65 + 0.45 * sin(h * PI))
		if _theme_id == &"starleaf":
			_monument_layer.draw_circle(p_pos, sz * 1.15, Color(0.68, 0.96, 1.0, alpha * 0.65))
			_monument_layer.draw_circle(p_pos, sz * 0.5, Color(1.0, 1.0, 0.96, alpha))
		elif _theme_id == &"rose":
			_monument_layer.draw_circle(p_pos, sz, Color(1.0, 0.72, 0.84, alpha))
			_monument_layer.draw_circle(p_pos + Vector2(-0.8, -0.8), sz * 0.4, Color(1.0, 0.94, 0.96, alpha))
		else:
			_monument_layer.draw_circle(p_pos, sz * 1.3, Color(_landmark_color.r, _landmark_color.g, _landmark_color.b, alpha * 0.44))
			_monument_layer.draw_circle(p_pos, sz * 0.55, Color(1.0, 0.99, 0.90, alpha))


func _draw_air_fx() -> void:
	if _in_flight.is_empty():
		return
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	for proj: Dictionary in _in_flight:
		if float(proj["delay"]) > 0.0:
			continue
		var t: float = clampf(float(proj["elapsed"]) / maxf(float(proj["duration"]), 0.01), 0.0, 1.0)
		var start_p: Vector2 = _air_fx.to_local(proj["start_pos"] as Vector2)
		var end_p: Vector2 = _air_fx.to_local(proj["end_pos"] as Vector2)
		var arc_h: float = float(proj["arc_height"])
		var col: Color = proj["color"] as Color

		# 抛物线闪光拖尾轨迹
		for s: int in range(1, 7):
			var tt: float = maxf(0.0, t - float(s) * 0.045)
			var tp: Vector2 = start_p.lerp(end_p, tt) + Vector2(0.0, -4.0 * arc_h * tt * (1.0 - tt))
			var ta: float = (1.0 - float(s) / 7.0) * 0.78
			var tr: float = lerpf(5.0, 1.8, float(s) / 7.0)
			_air_fx.draw_circle(tp, tr * 1.4, Color(col.r, col.g, col.b, ta * 0.45))
			_air_fx.draw_circle(tp, tr * 0.7, Color(1.0, 0.99, 0.92, ta))

		# 飞行中的道具主体（高弧度抛掷 + 轻盈旋转与高度缩放）
		var height_norm: float = 4.0 * t * (1.0 - t)
		var cur_pos: Vector2 = start_p.lerp(end_p, t) + Vector2(0.0, -arc_h * height_norm)
		var tex: Texture2D = Pickup.TEXTURES.get(int(proj["pickup_type"])) as Texture2D
		if tex != null:
			var sc: float = tile_scale * (0.95 + 0.34 * height_norm)
			var rot: float = sin(t * PI * 2.0) * 0.28 * float(proj["spin_dir"])
			_air_fx.draw_circle(cur_pos, 18.0 * sc, Color(col.r, col.g, col.b, 0.36))
			_air_fx.draw_set_transform(cur_pos, rot, Vector2(sc, sc))
			var t_sz: Vector2 = tex.get_size()
			_air_fx.draw_texture_rect(tex, Rect2(-t_sz * 0.5, t_sz), false)
			_air_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
