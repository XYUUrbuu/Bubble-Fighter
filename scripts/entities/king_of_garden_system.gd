class_name KingOfGardenSystem
extends Node2D

signal zone_rotated(zone_index: int, zone_name: String)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

const ZONE_DEFS: Array[Dictionary] = [
	{"name": "中央王座环", "kind": "plaza_ring", "color": Color(1.0, 0.80, 0.24)},
	{"name": "北庭花坛", "kind": "rect", "min": Vector2i(7, 2), "max": Vector2i(9, 4), "color": Color(0.98, 0.68, 0.34)},
	{"name": "南庭花坛", "kind": "rect", "min": Vector2i(7, 10), "max": Vector2i(9, 12), "color": Color(0.95, 0.56, 0.68)},
	{"name": "西翼广场", "kind": "rect", "min": Vector2i(2, 9), "max": Vector2i(4, 11), "color": Color(0.46, 0.82, 0.96)},
	{"name": "东翼广场", "kind": "rect", "min": Vector2i(12, 3), "max": Vector2i(14, 5), "color": Color(0.68, 0.62, 0.98)},
]

var _board: Board = null
var _tokens: TokenSystem = null
var _actors: Array[Player] = []
var _active: bool = false

var scores: Dictionary = {}
var respawn_timers: Dictionary = {}
var double_points_active: bool = false
var active_zone_index: int = 0
var active_zone_name: String = "中央王座环"
var active_zone_cells: Array[Vector2i] = []
var active_zone_color: Color = Color(1.0, 0.80, 0.24)
var zone_rotate_remaining: float = Constants.KING_ZONE_ROTATE_SECONDS
var current_holder: Player = null
var zone_contested: bool = false

var _visual_elapsed: float = 0.0
var _crown_layer: Node2D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 2
	set_physics_process(false)
	set_process(false)


func setup(board: Board, tokens: TokenSystem, actors: Array[Player]) -> void:
	_board = board
	_tokens = tokens
	_actors = actors
	scores.clear()
	respawn_timers.clear()
	double_points_active = false
	current_holder = null
	zone_contested = false
	_visual_elapsed = 0.0
	_rng.randomize()

	for actor: Player in _actors:
		if is_instance_valid(actor):
			scores[actor] = 0.0

	if _crown_layer == null:
		_crown_layer = Node2D.new()
		_crown_layer.name = "KingCrownOverlay"
		_crown_layer.z_index = 27
		_crown_layer.draw.connect(_draw_crown_overlay)
		add_child(_crown_layer)

	_activate_zone(0, false)
	_active = true
	set_physics_process(true)
	set_process(true)
	_redraw_all()


func stop() -> void:
	_active = false
	current_holder = null
	respawn_timers.clear()
	set_physics_process(false)
	set_process(false)
	_redraw_all()


func is_active() -> bool:
	return _active


func get_score(actor: Player) -> int:
	if actor == null:
		return 0
	return roundi(float(scores.get(actor, 0.0)))


func add_score(actor: Player, amount: float) -> void:
	if actor == null or is_zero_approx(amount):
		return
	scores[actor] = maxf(float(scores.get(actor, 0.0)) + amount, 0.0)


func get_respawn_remaining(actor: Player) -> float:
	if actor == null or not respawn_timers.has(actor):
		return 0.0
	var info: Dictionary = respawn_timers[actor] as Dictionary
	return float(info.get("remaining", 0.0))


func get_active_zone_cells() -> Array[Vector2i]:
	return active_zone_cells


func get_leader() -> Player:
	var ranked: Array[Player] = get_ranked_actors()
	if ranked.is_empty():
		return null
	if get_score(ranked[0]) <= 0:
		return null
	return ranked[0]


func activate_double_points() -> void:
	if double_points_active:
		return
	double_points_active = true
	_redraw_all()


func rotate_zone(forced_index: int = -1) -> void:
	var next_idx: int = forced_index
	if next_idx < 0 or next_idx >= ZONE_DEFS.size():
		var candidates: Array[int] = []
		for i: int in range(ZONE_DEFS.size()):
			if i != active_zone_index:
				candidates.append(i)
		next_idx = candidates[_rng.randi_range(0, candidates.size() - 1)]
	_activate_zone(next_idx, true)


func _activate_zone(index: int, announce: bool) -> void:
	active_zone_index = clampi(index, 0, ZONE_DEFS.size() - 1)
	var def: Dictionary = ZONE_DEFS[active_zone_index]
	active_zone_name = String(def.get("name", "王座区"))
	active_zone_color = def.get("color", Color(1.0, 0.80, 0.24)) as Color
	zone_rotate_remaining = Constants.KING_ZONE_ROTATE_SECONDS
	active_zone_cells.clear()

	if _board != null and _board.grid != null:
		var cleared_any: bool = false
		if String(def.get("kind", "")) == "plaza_ring":
			var center: Vector2i = _board.grid.landmark_cell
			var ring_half: int = Constants.CENTER_LANDMARK_HALF_SIZE + 1
			for dy: int in range(-ring_half, ring_half + 1):
				for dx: int in range(-ring_half, ring_half + 1):
					var c: Vector2i = center + Vector2i(dx, dy)
					if _board.grid.is_inside(c) and not _board.grid.is_landmark(c):
						if _board.grid.get_cell(c) == Grid.CellType.CRATE:
							_board.grid.set_cell(c, Grid.CellType.FLOOR)
							cleared_any = true
						if _board.grid.is_walkable(c):
							active_zone_cells.append(c)
		else:
			var pmin: Vector2i = def["min"] as Vector2i
			var pmax: Vector2i = def["max"] as Vector2i
			for y: int in range(pmin.y, pmax.y + 1):
				for x: int in range(pmin.x, pmax.x + 1):
					var c := Vector2i(x, y)
					if not _board.grid.is_inside(c):
						continue
					if _board.grid.get_cell(c) == Grid.CellType.CRATE:
						_board.grid.set_cell(c, Grid.CellType.FLOOR)
						cleared_any = true
					if _board.grid.is_walkable(c):
						active_zone_cells.append(c)
		if cleared_any:
			_board.sync_grid()

	if announce and _board != null and not active_zone_cells.is_empty():
		var anchor: Vector2 = _get_zone_visual_center()
		Events.floating_text_requested.emit(
			_board.to_global(anchor) + Vector2(0.0, -34.0),
			"👑 新王座降临: %s!" % active_zone_name,
			active_zone_color
		)
		Audio.play_sfx(&"ui_confirm")
	zone_rotated.emit(active_zone_index, active_zone_name)
	_redraw_all()


func on_actor_eliminated(victim: Player, attacker: Node2D) -> void:
	if not _active or victim == null or not is_instance_valid(victim):
		return
	var leader: Player = get_leader()
	var victim_was_leader: bool = leader == victim and get_score(victim) > 0
	if attacker is Player and attacker != victim and is_instance_valid(attacker):
		var atk_p: Player = attacker as Player
		var bounty: float = float(Constants.KING_BOUNTY_ELIMINATION_POINTS if victim_was_leader else 8)
		if double_points_active:
			bounty *= 2.0
		add_score(atk_p, bounty)
		atk_p.add_ultimate_charge(Constants.ULTIMATE_HIT_CHARGE)
		var tag: String = "👑 斩首赏金 +%d!" % roundi(bounty) if victim_was_leader else "⚔ 淘汰赏金 +%d!" % roundi(bounty)
		Events.floating_text_requested.emit(atk_p.global_position + Vector2(0.0, -24.0), tag, Color(1.0, 0.84, 0.28))

	var respawn_cell: Vector2i = victim.spawn_cell
	if _board != null and _board.grid != null and not _board.grid.is_walkable(respawn_cell):
		respawn_cell = _find_safe_respawn_cell(respawn_cell)
	respawn_timers[victim] = {
		"remaining": Constants.KING_RESPAWN_SECONDS,
		"cell": respawn_cell,
	}


func get_ranked_actors() -> Array[Player]:
	var ranked: Array[Player] = []
	for actor: Player in _actors:
		if is_instance_valid(actor):
			ranked.append(actor)
	ranked.sort_custom(func(a: Player, b: Player) -> bool:
		var sa: float = float(scores.get(a, 0.0))
		var sb: float = float(scores.get(b, 0.0))
		if not is_equal_approx(sa, sb):
			return sa > sb
		return _actors.find(a) < _actors.find(b)
	)
	return ranked


func evaluate_player_result(player: Player) -> int:
	var ranked: Array[Player] = get_ranked_actors()
	if ranked.is_empty() or player == null:
		return MatchHud.Result.DRAW
	var top_score: int = get_score(ranked[0])
	var player_score: int = get_score(player)
	if player_score < top_score:
		return MatchHud.Result.DEFEAT
	var tied_top: int = 0
	for actor: Player in ranked:
		if get_score(actor) == top_score:
			tied_top += 1
	return MatchHud.Result.DRAW if tied_top > 1 else MatchHud.Result.VICTORY


func build_leaderboard_summary() -> String:
	var parts: Array[String] = []
	var ranked: Array[Player] = get_ranked_actors()
	for i: int in range(ranked.size()):
		var actor: Player = ranked[i]
		var info: Dictionary = CharacterCatalog.get_info(actor.character_id)
		var name_str: String = String(info.get("display_name", String(actor.character_id)))
		parts.append("#%d %s %d分" % [i + 1, name_str, get_score(actor)])
	return "王座战结算：" + "  ·  ".join(parts)


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	# 1. 推进王座区轮换计时
	zone_rotate_remaining = maxf(zone_rotate_remaining - delta, 0.0)
	if zone_rotate_remaining <= 0.0:
		rotate_zone()

	# 2. 判定站在王座区内的存活选手，独占享 ×2 积分并加速充能终极技！
	var occupants: Array[Player] = []
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and active_zone_cells.has(actor.grid_position):
			occupants.append(actor)

	var mult: float = 2.0 if double_points_active else 1.0
	if occupants.size() == 1:
		current_holder = occupants[0]
		zone_contested = false
		add_score(current_holder, Constants.KING_POINTS_PER_SECOND * 2.0 * mult * delta)
		current_holder.add_ultimate_charge(5.5 * delta)
	elif occupants.size() > 1:
		current_holder = null
		zone_contested = true
		for occ: Player in occupants:
			add_score(occ, Constants.KING_POINTS_PER_SECOND * 0.65 * mult * delta)
	else:
		current_holder = null
		zone_contested = false

	# 3. 推进 3 秒复活倒计时
	var finished_keys: Array = []
	for actor_val: Variant in respawn_timers.keys():
		if not is_instance_valid(actor_val):
			finished_keys.append(actor_val)
			continue
		var actor: Player = actor_val as Player
		if actor == null:
			finished_keys.append(actor_val)
			continue
		var info: Dictionary = respawn_timers[actor_val] as Dictionary
		var rem: float = maxf(float(info["remaining"]) - delta, 0.0)
		info["remaining"] = rem
		if rem <= 0.0:
			finished_keys.append(actor_val)
	for key_val: Variant in finished_keys:
		if is_instance_valid(key_val):
			var actor: Player = key_val as Player
			if actor != null:
				var info: Dictionary = respawn_timers[key_val] as Dictionary
				var cell: Vector2i = info.get("cell", actor.spawn_cell) as Vector2i
				if not _board.grid.is_walkable(cell):
					cell = _find_safe_respawn_cell(cell)
				actor.respawn_in_gold_rush(cell)
		respawn_timers.erase(key_val)


func _process(delta: float) -> void:
	_visual_elapsed += delta
	_redraw_all()


func _find_safe_respawn_cell(origin: Vector2i) -> Vector2i:
	if _board == null or _board.grid == null:
		return origin
	if _board.grid.is_walkable(origin):
		return origin
	for r: int in range(1, 5):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				var c: Vector2i = origin + Vector2i(dx, dy)
				if _board.grid.is_walkable(c):
					return c
	return Vector2i(1, 1)


func _get_zone_visual_center() -> Vector2:
	if active_zone_cells.is_empty():
		return Vector2.ZERO
	var acc := Vector2.ZERO
	for c: Vector2i in active_zone_cells:
		acc += _board.grid_to_local(c)
	return acc / float(active_zone_cells.size())


func _redraw_all() -> void:
	queue_redraw()
	if _crown_layer != null:
		_crown_layer.queue_redraw()


func _draw() -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var tile: float = float(Constants.TILE_SIZE)
	var pulse: float = 0.5 + 0.5 * sin(_visual_elapsed * 4.6)
	var fill_col: Color = active_zone_color
	if zone_contested:
		fill_col = Color(1.0, 0.44, 0.34)
	elif current_holder != null and is_instance_valid(current_holder):
		var holder_info: Dictionary = CharacterCatalog.get_info(current_holder.character_id)
		var ac: Variant = holder_info.get("accent_color")
		if ac is Color:
			fill_col = (ac as Color).lerp(Color(1.0, 0.86, 0.32), 0.45)

	# 绘制王座占领区柔光格网与脉动边界
	for c: Vector2i in active_zone_cells:
		var gpos: Vector2 = to_local(_board.grid_to_global(c))
		var r := Rect2(gpos - Vector2(tile * 0.5, tile * 0.5), Vector2(tile, tile))
		draw_rect(r.grow(-1.5), Color(fill_col.r, fill_col.g, fill_col.b, 0.20 + 0.10 * pulse), true)
		draw_rect(r.grow(-1.5), Color(1.0, 0.96, 0.72, 0.42 + 0.22 * pulse), false, 1.8)

	# 3 秒复活进度环
	for actor_val: Variant in respawn_timers.keys():
		var info: Dictionary = respawn_timers[actor_val] as Dictionary
		var cell: Vector2i = info.get("cell", Vector2i(1, 1)) as Vector2i
		var rem: float = float(info.get("remaining", 0.0))
		var prog: float = clampf(1.0 - rem / Constants.KING_RESPAWN_SECONDS, 0.0, 1.0)
		var pos: Vector2 = to_local(_board.grid_to_global(cell))
		draw_circle(pos, 18.0, Color(1.0, 0.96, 0.80, 0.24))
		draw_arc(pos, 18.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 24, Color(1.0, 0.82, 0.26, 0.92), 3.2, true)


func _draw_crown_overlay() -> void:
	if _crown_layer == null or not _active or _board == null or _board.grid == null:
		return

	# 1. 王座区上方悬浮状态招牌（显示独占/争夺与轮换倒计时）
	if not active_zone_cells.is_empty():
		var min_y: float = INF
		var sum_x: float = 0.0
		for c: Vector2i in active_zone_cells:
			var wp: Vector2 = _crown_layer.to_local(_board.grid_to_global(c))
			sum_x += wp.x
			min_y = minf(min_y, wp.y)
		var cx: float = sum_x / float(active_zone_cells.size())
		var label_pos := Vector2(cx, min_y - 30.0 + sin(_visual_elapsed * 4.2) * 2.5)
		var badge_text: String = "👑 %s · %ds" % [active_zone_name, maxi(1, ceili(zone_rotate_remaining))]
		var border_col: Color = active_zone_color.darkened(0.12)
		if zone_contested:
			badge_text = "⚔ 争夺中 · %ds" % maxi(1, ceili(zone_rotate_remaining))
			border_col = Color(0.92, 0.32, 0.26)
		elif current_holder != null and is_instance_valid(current_holder):
			var hi: Dictionary = CharacterCatalog.get_info(current_holder.character_id)
			badge_text = "👑 %s 独占×2 · %ds" % [String(hi.get("display_name", "")), maxi(1, ceili(zone_rotate_remaining))]
			border_col = Color(0.86, 0.62, 0.14)

		var bw: float = 138.0
		var bh: float = 24.0
		var rect := Rect2(label_pos - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh))
		_crown_layer.draw_rect(rect.grow(1.5), Color(0.24, 0.16, 0.10, 0.20), true)
		_crown_layer.draw_rect(rect, Color(1.0, 0.99, 0.94, 0.94), true)
		_crown_layer.draw_rect(rect, border_col, false, 2.0)
		_crown_layer.draw_string(
			FONT_BOLD,
			Vector2(rect.position.x, rect.position.y + 16.5),
			badge_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			bw,
			11,
			Color(0.24, 0.16, 0.10, 1.0)
		)

	# 2. 在当前第一名头顶绘制闪亮悬浮金皇冠！
	var leader: Player = get_leader()
	if leader != null and is_instance_valid(leader) and leader.alive:
		var lpos: Vector2 = _crown_layer.to_local(leader.global_position) + Vector2(0.0, -34.0 + sin(_visual_elapsed * 5.2) * 2.5)
		var crown_pts := PackedVector2Array([
			lpos + Vector2(-9.0, 5.0),
			lpos + Vector2(-10.0, -4.0),
			lpos + Vector2(-4.0, 0.0),
			lpos + Vector2(0.0, -7.0),
			lpos + Vector2(4.0, 0.0),
			lpos + Vector2(10.0, -4.0),
			lpos + Vector2(9.0, 5.0),
		])
		_crown_layer.draw_colored_polygon(crown_pts, Color(1.0, 0.84, 0.24, 0.98))
		_crown_layer.draw_polyline(crown_pts + PackedVector2Array([crown_pts[0]]), Color(0.46, 0.28, 0.12, 0.95), 1.6, true)
		_crown_layer.draw_circle(lpos + Vector2(0.0, 1.0), 2.0, Color(0.95, 0.28, 0.36, 0.95))
