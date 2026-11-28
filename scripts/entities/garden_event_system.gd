class_name GardenEventSystem
extends Node2D

signal event_started(event_type: int, banner_text: String, banner_color: Color)
signal event_ended(event_type: int)

enum EventType { NONE, PETAL_WIND, COMPUTE_OVERLOAD, GOLDEN_AIRDROP }

const WIND_DIRECTIONS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.LEFT,
	Vector2i.DOWN,
	Vector2i.UP,
]

var _board: Board = null
var _tokens: TokenSystem = null
var _pickups: PickupSystem = null
var _actors: Array[Player] = []

var current_event: int = EventType.NONE
var event_remaining: float = 0.0
var next_event_in: float = Constants.GARDEN_EVENT_INTERVAL_SECONDS
var wind_direction: Vector2i = Vector2i.RIGHT
var _last_event: int = EventType.NONE
var _active: bool = false
var _visual_elapsed: float = 0.0
var _airdrop_cells: Array[Vector2i] = []
var _airdrop_vfx_elapsed: float = 0.0
var _petals: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 19
	set_physics_process(false)
	set_process(false)


func setup(board: Board, tokens: TokenSystem, pickups: PickupSystem, actors: Array[Player]) -> void:
	_board = board
	_tokens = tokens
	_pickups = pickups
	_actors = actors
	current_event = EventType.NONE
	event_remaining = 0.0
	next_event_in = Constants.GARDEN_EVENT_INTERVAL_SECONDS
	wind_direction = Vector2i.RIGHT
	_last_event = EventType.NONE
	_airdrop_cells.clear()
	_airdrop_vfx_elapsed = 0.0
	_visual_elapsed = 0.0
	_rng.randomize()
	_init_petals()
	_active = true
	set_physics_process(true)
	set_process(true)
	queue_redraw()


func stop() -> void:
	_active = false
	if current_event != EventType.NONE:
		_clear_current_event()
	set_physics_process(false)
	set_process(false)
	queue_redraw()


func is_event_active() -> bool:
	return current_event != EventType.NONE and event_remaining > 0.0


func get_hud_status_text() -> String:
	if current_event == EventType.NONE:
		return ""
	var secs: int = maxi(1, ceili(event_remaining))
	match current_event:
		EventType.PETAL_WIND:
			return "顺风花浪 %s · %ds" % [_direction_arrow(wind_direction), secs]
		EventType.COMPUTE_OVERLOAD:
			return "算力过载 · %ds" % secs
		EventType.GOLDEN_AIRDROP:
			return "黄金空投 · 中央抢夺 %ds" % secs
		_:
			return ""


func get_hud_status_color() -> Color:
	match current_event:
		EventType.PETAL_WIND:
			return Color(0.95, 0.56, 0.72, 0.94)
		EventType.COMPUTE_OVERLOAD:
			return Color(0.94, 0.68, 0.22, 0.95)
		EventType.GOLDEN_AIRDROP:
			return Color(0.86, 0.64, 0.20, 0.95)
		_:
			return Color(0.42, 0.61, 0.32, 0.90)


func trigger_random_event() -> int:
	var pool: Array[int] = [EventType.PETAL_WIND, EventType.COMPUTE_OVERLOAD, EventType.GOLDEN_AIRDROP]
	if _last_event != EventType.NONE and pool.size() > 1:
		pool.erase(_last_event)
	var chosen: int = pool[_rng.randi_range(0, pool.size() - 1)]
	trigger_event(chosen)
	return chosen


func trigger_event(event_type: int, forced_wind_dir: Vector2i = Vector2i.ZERO) -> void:
	if _board == null or _board.grid == null:
		return
	if current_event != EventType.NONE:
		_clear_current_event()

	current_event = event_type
	_last_event = event_type
	event_remaining = Constants.GARDEN_EVENT_DURATION_SECONDS
	next_event_in = Constants.GARDEN_EVENT_INTERVAL_SECONDS
	_airdrop_cells.clear()
	_airdrop_vfx_elapsed = 0.0

	match event_type:
		EventType.PETAL_WIND:
			wind_direction = forced_wind_dir if WIND_DIRECTIONS.has(forced_wind_dir) else WIND_DIRECTIONS[_rng.randi_range(0, WIND_DIRECTIONS.size() - 1)]
			if _tokens != null:
				_tokens.set_petal_wind(wind_direction)
			Audio.play_sfx(&"portal")
			event_started.emit(
				event_type,
				"花园奇遇 · 顺风花浪（%s）！炸弹顺风滑行 2 格！" % _direction_arrow(wind_direction),
				Color(0.94, 0.54, 0.70, 0.94)
			)
		EventType.COMPUTE_OVERLOAD:
			if _tokens != null:
				_tokens.set_overload_active(true)
			for actor: Player in _actors:
				if is_instance_valid(actor):
					actor.event_speed_scale = Constants.GARDEN_EVENT_OVERLOAD_SPEED_SCALE
			Audio.play_sfx(&"boost")
			event_started.emit(
				event_type,
				"花园奇遇 · 算力过载！1.2 秒快爆 + 全员移速 +15%！",
				Color(0.92, 0.62, 0.18, 0.95)
			)
		EventType.GOLDEN_AIRDROP:
			_execute_golden_airdrop()
			Audio.play_sfx(&"fuse_merge")
			event_started.emit(
				event_type,
				"花园奇遇 · 黄金空投！中央降下 3 件稀有道具！",
				Color(0.86, 0.62, 0.18, 0.95)
			)
	queue_redraw()


func _execute_golden_airdrop() -> void:
	if _board == null or _board.grid == null or _pickups == null:
		return
	var cx: int = _board.grid.size.x / 2
	var cy: int = _board.grid.size.y / 2
	var center_cells: Array[Vector2i] = []
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var c := Vector2i(cx + dx, cy + dy)
			if _board.grid.is_inside(c):
				center_cells.append(c)

	# 优先在中央 5x5 环绕广场挑空地；若空地不足 3 个，自动震碎木箱腾出空投位。
	var open_cells: Array[Vector2i] = []
	var crate_cells: Array[Vector2i] = []
	for c: Vector2i in center_cells:
		if _pickups.has_pickup(c):
			continue
		if _tokens != null and _tokens.has_token(c):
			continue
		var tile_type: int = _board.grid.get_cell(c)
		if _board.grid.is_walkable(c) and _board.grid.get_gimmick(c).is_empty():
			open_cells.append(c)
		elif tile_type == Grid.CellType.CRATE:
			crate_cells.append(c)

	_shuffle_vec2i(open_cells)
	_shuffle_vec2i(crate_cells)
	var board_dirty: bool = false
	while open_cells.size() < Constants.GARDEN_EVENT_AIRDROP_COUNT and not crate_cells.is_empty():
		var broken: Vector2i = crate_cells.pop_back()
		_board.grid.set_cell(broken, Grid.CellType.FLOOR)
		open_cells.append(broken)
		board_dirty = true
	if board_dirty:
		_board.sync_grid()

	var rare_drops: Array[int] = [Pickup.Type.LASER, Pickup.Type.SHIELD, Pickup.Type.HEAL]
	var dropped: int = 0
	for i: int in range(mini(rare_drops.size(), open_cells.size())):
		var target_cell: Vector2i = open_cells[i]
		if _pickups.spawn_airdrop_pickup(target_cell, rare_drops[i]):
			_airdrop_cells.append(target_cell)
			Events.floating_text_requested.emit(
				_board.grid_to_global(target_cell),
				"黄金空投!",
				Color(1.0, 0.86, 0.26)
			)
			dropped += 1


func _clear_current_event() -> void:
	var ended_type: int = current_event
	current_event = EventType.NONE
	event_remaining = 0.0
	if _tokens != null:
		_tokens.set_petal_wind(Vector2i.ZERO)
		_tokens.set_overload_active(false)
	for actor: Player in _actors:
		if is_instance_valid(actor):
			actor.event_speed_scale = 1.0
	_airdrop_cells.clear()
	event_ended.emit(ended_type)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	if current_event != EventType.NONE:
		event_remaining = maxf(event_remaining - delta, 0.0)
		if event_remaining <= 0.0:
			_clear_current_event()
		return

	next_event_in = maxf(next_event_in - delta, 0.0)
	if next_event_in <= 0.0:
		trigger_random_event()


func _process(delta: float) -> void:
	_visual_elapsed += delta
	if current_event == EventType.NONE:
		return
	if current_event == EventType.GOLDEN_AIRDROP:
		_airdrop_vfx_elapsed += delta
	elif current_event == EventType.PETAL_WIND and _board != null and _board.grid != null:
		var board_w: float = float(_board.grid.size.x * Constants.TILE_SIZE)
		var board_h: float = float(_board.grid.size.y * Constants.TILE_SIZE)
		for p: Dictionary in _petals:
			var pos: Vector2 = p["pos"] as Vector2
			var spd: float = float(p["speed"])
			pos += Vector2(wind_direction) * spd * delta
			pos += Vector2(-wind_direction.y, wind_direction.x) * sin(_visual_elapsed * 4.0 + float(p["phase"])) * 18.0 * delta
			pos.x = fposmod(pos.x, board_w)
			pos.y = fposmod(pos.y, board_h)
			p["pos"] = pos
	queue_redraw()


func _init_petals() -> void:
	_petals.clear()
	if _board == null or _board.grid == null:
		return
	var board_w: float = float(_board.grid.size.x * Constants.TILE_SIZE)
	var board_h: float = float(_board.grid.size.y * Constants.TILE_SIZE)
	for i: int in range(28):
		_petals.append({
			"pos": Vector2(_rng.randf_range(0.0, board_w), _rng.randf_range(0.0, board_h)),
			"speed": _rng.randf_range(90.0, 155.0),
			"size": _rng.randf_range(3.5, 6.0),
			"phase": float(i) * 0.7,
		})


func _draw() -> void:
	if _board == null or _board.grid == null or current_event == EventType.NONE:
		return
	var board_origin: Vector2 = to_local(_board.global_position)
	var board_size: Vector2 = Vector2(_board.grid.size) * float(Constants.TILE_SIZE)

	match current_event:
		EventType.PETAL_WIND:
			for p: Dictionary in _petals:
				var pos: Vector2 = board_origin + (p["pos"] as Vector2)
				var sz: float = float(p["size"])
				draw_circle(pos, sz, Color(1.0, 0.76, 0.86, 0.78))
				draw_line(pos, pos - Vector2(wind_direction) * (sz * 3.0), Color(1.0, 0.90, 0.94, 0.42), 1.6)
		EventType.COMPUTE_OVERLOAD:
			var pulse: float = 0.55 + 0.45 * sin(_visual_elapsed * 10.0)
			var rect := Rect2(board_origin, board_size)
			draw_rect(rect, Color(1.0, 0.80, 0.24, 0.08 * pulse), true)
			draw_rect(rect, Color(1.0, 0.82, 0.26, 0.70 * pulse), false, 4.0)
		EventType.GOLDEN_AIRDROP:
			if _airdrop_vfx_elapsed < 2.2:
				var fade: float = clampf(1.0 - _airdrop_vfx_elapsed / 2.2, 0.0, 1.0)
				for cell: Vector2i in _airdrop_cells:
					var center: Vector2 = to_local(_board.grid_to_global(cell))
					var beam_rect := Rect2(center.x - 16.0, center.y - 260.0, 32.0, 260.0)
					draw_rect(beam_rect, Color(1.0, 0.90, 0.42, 0.30 * fade), true)
					draw_arc(center, 22.0 + _airdrop_vfx_elapsed * 18.0, 0.0, TAU, 24, Color(1.0, 0.88, 0.34, 0.85 * fade), 2.5, true)


func _direction_arrow(dir: Vector2i) -> String:
	match dir:
		Vector2i.RIGHT: return "向右 →"
		Vector2i.LEFT: return "向左 ←"
		Vector2i.DOWN: return "向下 ↓"
		Vector2i.UP: return "向上 ↑"
		_: return ""


func _shuffle_vec2i(items: Array[Vector2i]) -> void:
	for i: int in range(items.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = items[i]
		items[i] = items[j]
		items[j] = tmp
