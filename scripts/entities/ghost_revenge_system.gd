class_name GhostRevengeSystem
extends Node2D

signal ghost_revived(actor: Player)
signal banner_requested(text: String, color: Color)

const GHOST_TEXTURE: Texture2D = preload("res://art/gimmicks/ghost_spirit.png")
const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

var _board: Board = null
var _tokens: TokenSystem = null
var _actors: Array[Player] = []
var _player: Player = null
var _ghosts: Dictionary = {}
var _flying_bombs: Array[Dictionary] = []
var _active: bool = false
var _visual_elapsed: float = 0.0
var _player_throw_buffer: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	z_index = 22
	set_physics_process(false)
	set_process(false)


func setup(board: Board, tokens: TokenSystem, actors: Array[Player], player: Player) -> void:
	_board = board
	_tokens = tokens
	_actors = actors
	_player = player
	_ghosts.clear()
	_flying_bombs.clear()
	_active = true
	_visual_elapsed = 0.0
	_player_throw_buffer = 0.0
	_rng.randomize()
	set_physics_process(true)
	set_process(true)
	queue_redraw()


func stop() -> void:
	_active = false
	_player_throw_buffer = 0.0
	for actor_key: Variant in _ghosts.keys():
		var actor: Player = actor_key as Player
		if actor != null and is_instance_valid(actor):
			actor.is_ghost = false
	_ghosts.clear()
	_flying_bombs.clear()
	set_physics_process(false)
	set_process(false)
	queue_redraw()


func has_ghost(actor: Player) -> bool:
	return actor != null and _ghosts.has(actor)


func has_player_ghost() -> bool:
	return _player != null and _ghosts.has(_player)


func get_player_ghost_throw_cooldown() -> float:
	if not has_player_ghost():
		return 0.0
	var data: Dictionary = _ghosts[_player] as Dictionary
	return float(data.get("throw_cooldown", 0.0))


func get_ghost_count() -> int:
	return _ghosts.size()


func spawn_ghost(actor: Player) -> bool:
	if not _active or _board == null or _board.grid == null or actor == null or not is_instance_valid(actor):
		return false
	if _ghosts.has(actor):
		return false

	var info: Dictionary = CharacterCatalog.get_info(actor.character_id)
	var accent: Color = info.get("accent_color", Color(0.76, 0.68, 0.96)) as Color
	var display_name: String = str(info.get("display_name", String(actor.character_id)))
	var is_player_ghost: bool = actor == _player
	var perim: float = _total_perimeter()
	var start_t: float = _project_cell_to_perimeter(actor.grid_position)

	actor.is_ghost = true
	_ghosts[actor] = {
		"actor": actor,
		"is_player": is_player_ghost,
		"name": display_name,
		"accent": accent,
		"perimeter_pos": fposmod(start_t, perim),
		"patrol_dir": 1.0 if _rng.randf() >= 0.5 else -1.0,
		"throw_cooldown": 0.35 if is_player_ghost else 2.2,
	}
	if is_player_ghost:
		_player_throw_buffer = 0.0
		banner_requested.emit(
			"幽灵复仇！WASD 沿边界巡游，SPACE 抛雷淘汰对手即可复活！",
			Color(0.46, 0.36, 0.78, 0.94)
		)
	else:
		banner_requested.emit(
			"%s 化作复仇幽灵，在边界伺机反击！" % display_name,
			Color(0.42, 0.48, 0.76, 0.92)
		)
	queue_redraw()
	return true


func revive_ghost(actor: Player, preferred_cell: Vector2i = Vector2i(-1, -1)) -> bool:
	if actor == null or not is_instance_valid(actor) or not _ghosts.has(actor):
		return false
	var data: Dictionary = _ghosts[actor] as Dictionary
	var display_name: String = str(data.get("name", String(actor.character_id)))
	_ghosts.erase(actor)

	var spawn_cell: Vector2i = _find_safe_revive_cell(preferred_cell)
	if spawn_cell.x < 0:
		actor.is_ghost = false
		return false
	actor.revive_from_ghost(spawn_cell)
	if actor is Bot:
		var bot: Bot = actor as Bot
		bot._path.clear()
		bot._decision_remaining = 0.0
	banner_requested.emit("%s 幽灵复仇成功，重返战局！" % display_name, Color(0.88, 0.62, 0.24, 0.95))
	ghost_revived.emit(actor)
	queue_redraw()
	return true


func get_preview_target_cell(actor: Player) -> Vector2i:
	if not _ghosts.has(actor) or _board == null or _board.grid == null or _tokens == null:
		return Vector2i(-1, -1)
	var data: Dictionary = _ghosts[actor] as Dictionary
	var edge_info: Dictionary = _sample_perimeter(float(data.get("perimeter_pos", 0.0)))
	var border_cell: Vector2i = edge_info["cell"] as Vector2i
	var inward_dir: Vector2i = edge_info["inward"] as Vector2i
	return _pick_throw_target_cell(border_cell, inward_dir, bool(data.get("is_player", false)))


func try_throw_bomb_for_ghost(actor: Player) -> Token:
	if not _ghosts.has(actor) or _board == null or _board.grid == null or _tokens == null:
		return null
	var data: Dictionary = _ghosts[actor] as Dictionary
	if float(data.get("throw_cooldown", 0.0)) > 0.0:
		return null
	var perim_pos: float = float(data.get("perimeter_pos", 0.0))
	var edge_info: Dictionary = _sample_perimeter(perim_pos)
	var border_cell: Vector2i = edge_info["cell"] as Vector2i
	var inward_dir: Vector2i = edge_info["inward"] as Vector2i
	var world_pos: Vector2 = edge_info["world_pos"] as Vector2
	var is_player_ghost: bool = bool(data.get("is_player", false))

	var target_cell: Vector2i = _pick_throw_target_cell(border_cell, inward_dir, is_player_ghost)
	if target_cell.x < 0:
		return null
	var token: Token = _tokens.try_place_ghost_token(target_cell, actor)
	if token == null:
		return null

	data["throw_cooldown"] = (
		Constants.GHOST_PLAYER_THROW_COOLDOWN_SECONDS
		if is_player_ghost
		else Constants.GHOST_THROW_COOLDOWN_SECONDS
	)
	_flying_bombs.append({
		"from": to_local(world_pos),
		"to": to_local(_board.grid_to_global(target_cell)),
		"elapsed": 0.0,
		"duration": 0.24,
	})
	queue_redraw()
	return token


func _unhandled_input(event: InputEvent) -> void:
	if not _active or not has_player_ghost():
		return
	if event.is_action_pressed(&"place_token"):
		_player_throw_buffer = 0.20


func _process(delta: float) -> void:
	_visual_elapsed += delta
	if not _flying_bombs.is_empty():
		var still_flying: Array[Dictionary] = []
		for item: Dictionary in _flying_bombs:
			item["elapsed"] = float(item["elapsed"]) + delta
			if float(item["elapsed"]) < float(item["duration"]):
				still_flying.append(item)
		_flying_bombs = still_flying
	if not _ghosts.is_empty() or not _flying_bombs.is_empty():
		queue_redraw()


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var perim: float = _total_perimeter()
	if perim <= 0.0:
		return

	_player_throw_buffer = maxf(_player_throw_buffer - delta, 0.0)
	for actor_key: Variant in _ghosts.keys():
		var actor: Player = actor_key as Player
		if actor == null or not is_instance_valid(actor) or actor.alive:
			_ghosts.erase(actor_key)
			continue
		var data: Dictionary = _ghosts[actor] as Dictionary
		data["throw_cooldown"] = maxf(float(data["throw_cooldown"]) - delta, 0.0)

		if bool(data["is_player"]):
			_step_player_ghost(actor, data, perim, delta)
		else:
			_step_bot_ghost(actor, data, perim, delta)


func _step_player_ghost(actor: Player, data: Dictionary, perim: float, delta: float) -> void:
	var horiz: float = float(int(Input.is_action_pressed(&"move_right")) - int(Input.is_action_pressed(&"move_left")))
	var vert: float = float(int(Input.is_action_pressed(&"move_down")) - int(Input.is_action_pressed(&"move_up")))
	var pos: float = float(data["perimeter_pos"])
	var edge_info: Dictionary = _sample_perimeter(pos)
	var tangent: Vector2 = edge_info["tangent"] as Vector2
	var input_vec: Vector2 = Vector2(horiz, vert)
	var move_sign: float = 0.0
	if not input_vec.is_zero_approx():
		var dot_val: float = input_vec.dot(tangent)
		if absf(dot_val) > 0.05:
			move_sign = signf(dot_val)
		else:
			var inward: Vector2 = Vector2(edge_info["inward"] as Vector2i)
			move_sign = 1.0 if input_vec.dot(inward) > 0.0 else -1.0
	pos = fposmod(pos + move_sign * Constants.GHOST_MOVE_SPEED * delta, perim)
	data["perimeter_pos"] = pos

	if Input.is_action_just_pressed(&"place_token") or Input.is_action_pressed(&"place_token"):
		_player_throw_buffer = 0.20
	if _player_throw_buffer > 0.0 and float(data["throw_cooldown"]) <= 0.0:
		if try_throw_bomb_for_ghost(actor) != null:
			_player_throw_buffer = 0.0


func _step_bot_ghost(actor: Player, data: Dictionary, perim: float, delta: float) -> void:
	var pos: float = float(data["perimeter_pos"])
	var dir: float = float(data["patrol_dir"])
	pos = fposmod(pos + dir * Constants.GHOST_MOVE_SPEED * 0.85 * delta, perim)
	data["perimeter_pos"] = pos

	if float(data["throw_cooldown"]) <= 0.0:
		var edge_info: Dictionary = _sample_perimeter(pos)
		var border_cell: Vector2i = edge_info["cell"] as Vector2i
		var inward_dir: Vector2i = edge_info["inward"] as Vector2i
		if _has_living_actor_near_lane(border_cell, inward_dir):
			try_throw_bomb_for_ghost(actor)


func _has_living_actor_near_lane(border_cell: Vector2i, inward_dir: Vector2i) -> bool:
	var max_dist: int = maxi(_board.grid.size.x, _board.grid.size.y) - 2
	for dist: int in range(1, max_dist + 1):
		var lane_cell: Vector2i = border_cell + inward_dir * dist
		if not _board.grid.is_inside(lane_cell):
			break
		for actor: Player in _actors:
			if is_instance_valid(actor) and actor.alive:
				var d: Vector2i = actor.grid_position - lane_cell
				if absi(d.x) + absi(d.y) <= 2:
					return true
	return false


func _pick_throw_target_cell(border_cell: Vector2i, inward_dir: Vector2i, prefer_enemy: bool) -> Vector2i:
	# 将边角坐标夹紧到内圈行/列，防止站在四个顶角时沿外围硬墙扫描导致无处可投。
	var start_cell: Vector2i = border_cell
	if inward_dir.x == 0:
		start_cell.x = clampi(start_cell.x, 1, _board.grid.size.x - 2)
	else:
		start_cell.y = clampi(start_cell.y, 1, _board.grid.size.y - 2)

	var perp := Vector2i(-inward_dir.y, inward_dir.x)
	var max_dist: int = maxi(_board.grid.size.x, _board.grid.size.y) - 2
	var candidates: Array[Vector2i] = []

	# 优先扫描正前方整条内线；若整条线被石柱/落石占满，自动回退扫描相邻 ±1、±2 列，保证玩家按空格必有响应。
	for lateral_offset: int in [0, -1, 1, -2, 2]:
		var origin: Vector2i = start_cell + perp * lateral_offset
		if inward_dir.x == 0:
			if origin.x < 1 or origin.x > _board.grid.size.x - 2:
				continue
		else:
			if origin.y < 1 or origin.y > _board.grid.size.y - 2:
				continue
		for dist: int in range(1, max_dist + 1):
			var c: Vector2i = origin + inward_dir * dist
			if not _board.grid.is_inside(c):
				break
			if c.x <= 0 or c.x >= _board.grid.size.x - 1 or c.y <= 0 or c.y >= _board.grid.size.y - 1:
				break
			if _board.grid.is_walkable(c) and not _tokens.has_token(c):
				candidates.append(c)
		if not candidates.is_empty():
			break

	if candidates.is_empty():
		return Vector2i(-1, -1)
	if prefer_enemy:
		# 优先投到最靠近敌方且靠前的位置，便于玩家精准封路复仇。
		var best: Vector2i = candidates[0]
		var best_score: float = INF
		for c: Vector2i in candidates:
			var dist_inward: float = float(absi(c.x - start_cell.x) + absi(c.y - start_cell.y))
			var enemy_dist: float = 20.0
			for actor: Player in _actors:
				if is_instance_valid(actor) and actor.alive:
					var md: float = float(absi(actor.grid_position.x - c.x) + absi(actor.grid_position.y - c.y))
					enemy_dist = minf(enemy_dist, md)
			var score: float = enemy_dist * 2.2 + dist_inward * 0.45
			if score < best_score:
				best_score = score
				best = c
		return best
	var cap: int = mini(candidates.size(), 5)
	return candidates[_rng.randi_range(0, cap - 1)]


func _find_safe_revive_cell(preferred_cell: Vector2i) -> Vector2i:
	if _board == null or _board.grid == null:
		return Vector2i(-1, -1)
	var anchor: Vector2i = preferred_cell
	if anchor.x < 0:
		anchor = Vector2i(_board.grid.size.x / 2, _board.grid.size.y / 2)
	var best: Vector2i = Vector2i(-1, -1)
	var best_score: float = INF
	var danger: Dictionary = _tokens.get_danger_cells() if _tokens != null else {}
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var c := Vector2i(x, y)
			if not _board.grid.is_walkable(c):
				continue
			if _tokens != null and _tokens.has_token(c):
				continue
			var occupied: bool = false
			for actor: Player in _actors:
				if is_instance_valid(actor) and actor.alive and actor.grid_position == c:
					occupied = true
					break
			if occupied:
				continue
			var score: float = Vector2(c - anchor).length() + (12.0 if danger.has(c) else 0.0)
			if score < best_score:
				best_score = score
				best = c
	return best


func _total_perimeter() -> float:
	if _board == null or _board.grid == null:
		return 0.0
	var tile: float = float(Constants.TILE_SIZE)
	var w: float = float(_board.grid.size.x - 1) * tile
	var h: float = float(_board.grid.size.y - 1) * tile
	return 2.0 * (w + h)


func _project_cell_to_perimeter(cell: Vector2i) -> float:
	if _board == null or _board.grid == null:
		return 0.0
	var tile: float = float(Constants.TILE_SIZE)
	var max_x: int = _board.grid.size.x - 1
	var max_y: int = _board.grid.size.y - 1
	var w: float = float(max_x) * tile
	var h: float = float(max_y) * tile
	var cx: int = clampi(cell.x, 1, max_x - 1)
	var cy: int = clampi(cell.y, 1, max_y - 1)
	var d_top: int = cy
	var d_bottom: int = max_y - cy
	var d_left: int = cx
	var d_right: int = max_x - cx
	var m: int = mini(mini(d_top, d_bottom), mini(d_left, d_right))
	if m == d_top:
		return float(cx) * tile
	if m == d_right:
		return w + float(cy) * tile
	if m == d_bottom:
		return w + h + float(max_x - cx) * tile
	return 2.0 * w + h + float(max_y - cy) * tile


func _sample_perimeter(perim_pos: float) -> Dictionary:
	var tile: float = float(Constants.TILE_SIZE)
	var max_x: int = _board.grid.size.x - 1
	var max_y: int = _board.grid.size.y - 1
	var w: float = float(max_x) * tile
	var h: float = float(max_y) * tile
	var p: float = fposmod(perim_pos, 2.0 * (w + h))
	var local_grid_pos: Vector2 = Vector2.ZERO
	var inward: Vector2i = Vector2i.DOWN
	var tangent: Vector2 = Vector2.RIGHT
	if p < w:
		local_grid_pos = Vector2(p / tile, 0.0)
		inward = Vector2i.DOWN
		tangent = Vector2.RIGHT
	elif p < w + h:
		local_grid_pos = Vector2(float(max_x), (p - w) / tile)
		inward = Vector2i.LEFT
		tangent = Vector2.DOWN
	elif p < 2.0 * w + h:
		local_grid_pos = Vector2(float(max_x) - (p - w - h) / tile, float(max_y))
		inward = Vector2i.UP
		tangent = Vector2.LEFT
	else:
		local_grid_pos = Vector2(0.0, float(max_y) - (p - 2.0 * w - h) / tile)
		inward = Vector2i.RIGHT
		tangent = Vector2.UP

	var cell := Vector2i(clampi(roundi(local_grid_pos.x), 0, max_x), clampi(roundi(local_grid_pos.y), 0, max_y))
	var world_pos: Vector2 = _board.to_global((local_grid_pos + Vector2(0.5, 0.5)) * tile)
	return {
		"cell": cell,
		"inward": inward,
		"tangent": tangent,
		"world_pos": world_pos,
	}


func _draw() -> void:
	if _board == null or _board.grid == null:
		return
	var tile: float = float(Constants.TILE_SIZE)
	for item: Dictionary in _flying_bombs:
		var t: float = clampf(float(item["elapsed"]) / maxf(float(item["duration"]), 0.01), 0.0, 1.0)
		var p: Vector2 = (item["from"] as Vector2).lerp(item["to"] as Vector2, t)
		p.y -= sin(t * PI) * 28.0
		draw_circle(p, 11.0, Color(0.68, 0.80, 1.0, 0.45))
		draw_circle(p, 6.5, Color(0.95, 0.97, 1.0, 0.95))

	for actor_key: Variant in _ghosts.keys():
		var actor: Player = actor_key as Player
		var data: Dictionary = _ghosts[actor_key] as Dictionary
		var edge_info: Dictionary = _sample_perimeter(float(data["perimeter_pos"]))
		var pos: Vector2 = to_local(edge_info["world_pos"] as Vector2)
		var bob: float = sin(_visual_elapsed * 6.0) * 3.5
		var draw_pos: Vector2 = pos + Vector2(0.0, bob)
		var accent: Color = data.get("accent", Color(0.76, 0.68, 0.96)) as Color
		var is_player_ghost: bool = bool(data.get("is_player", false))
		var cd: float = float(data.get("throw_cooldown", 0.0))

		# 为玩家幽灵绘制落点预览准星与虚线，按 Space 即可精准抛雷！
		if is_player_ghost:
			var target_cell: Vector2i = get_preview_target_cell(actor)
			if target_cell.x >= 0:
				var target_local: Vector2 = to_local(_board.grid_to_global(target_cell))
				var pulse: float = 0.85 + 0.15 * sin(_visual_elapsed * 8.0)
				var reticle_col: Color = Color(0.74, 0.92, 1.0, 0.85) if cd <= 0.0 else Color(0.74, 0.82, 0.96, 0.35)
				draw_dashed_line(draw_pos, target_local, Color(reticle_col.r, reticle_col.g, reticle_col.b, reticle_col.a * 0.55), 2.0, 6.0)
				draw_circle(target_local, 14.0 * pulse, Color(reticle_col.r, reticle_col.g, reticle_col.b, 0.18))
				draw_arc(target_local, 14.0 * pulse, 0.0, TAU, 24, reticle_col, 2.2, true)

		# 幽灵光晕
		draw_circle(draw_pos, 22.0, Color(accent.r, accent.g, accent.b, 0.28))
		if is_player_ghost:
			var ring_col: Color = Color(1.0, 0.92, 0.46, 0.95) if cd <= 0.0 else Color(0.70, 0.78, 0.96, 0.65)
			draw_arc(draw_pos, 24.0, 0.0, TAU, 28, ring_col, 2.4, true)
		var sprite_size: Vector2 = Vector2(tile * 1.05, tile * 1.05)
		draw_texture_rect(
			GHOST_TEXTURE,
			Rect2(draw_pos - sprite_size * 0.5, sprite_size),
			false,
			Color(1.0, 1.0, 1.0, 0.92)
		)
		var label_text: String = str(data.get("name", ""))
		if is_player_ghost:
			label_text = "%s · 抛雷就绪" % label_text if cd <= 0.0 else "%s %.1fs" % [label_text, cd]
		draw_string(
			FONT_BOLD,
			draw_pos + Vector2(-44.0, -24.0),
			label_text,
			HORIZONTAL_ALIGNMENT_CENTER,
			88.0,
			12,
			Color(1.0, 0.98, 0.90, 0.96)
		)
