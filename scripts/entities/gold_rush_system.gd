class_name GoldRushSystem
extends Node2D

const COIN_TEXTURE: Texture2D = preload("res://art/pickups/token_coin.png")
const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

var _board: Board = null
var _tokens: TokenSystem = null
var _actors: Array[Player] = []
var _active: bool = false

var scores: Dictionary = {}
var respawn_timers: Dictionary = {}
var double_points_active: bool = false
var _coins: Dictionary = {}
var _ambient_cooldown: float = Constants.GOLD_RUSH_AMBIENT_INTERVAL_SECONDS
var _visual_elapsed: float = 0.0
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
	_coins.clear()
	double_points_active = false
	_ambient_cooldown = Constants.GOLD_RUSH_AMBIENT_INTERVAL_SECONDS
	_visual_elapsed = 0.0
	_rng.randomize()
	for actor: Player in _actors:
		if is_instance_valid(actor):
			scores[actor] = 0
	if not Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.connect(_on_crate_destroyed)
	_active = true
	set_physics_process(true)
	set_process(true)
	queue_redraw()


func stop() -> void:
	_active = false
	if Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.disconnect(_on_crate_destroyed)
	respawn_timers.clear()
	set_physics_process(false)
	set_process(false)
	queue_redraw()


func _exit_tree() -> void:
	if Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.disconnect(_on_crate_destroyed)


func is_active() -> bool:
	return _active


func get_score(actor: Player) -> int:
	if actor == null:
		return 0
	return int(scores.get(actor, 0))


func add_score(actor: Player, amount: int) -> void:
	if actor == null or amount == 0:
		return
	scores[actor] = maxi(get_score(actor) + amount, 0)


func get_respawn_remaining(actor: Player) -> float:
	if actor == null or not respawn_timers.has(actor):
		return 0.0
	var info: Dictionary = respawn_timers[actor] as Dictionary
	return float(info.get("remaining", 0.0))


func get_coin_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for c_val: Variant in _coins.keys():
		cells.append(Vector2i(c_val))
	return cells


func get_coin_count() -> int:
	return _coins.size()


func get_coin_value(cell: Vector2i) -> int:
	if not _coins.has(cell):
		return 0
	return int((_coins[cell] as Dictionary).get("value", 0))


func activate_double_points() -> void:
	if double_points_active:
		return
	double_points_active = true
	queue_redraw()


func spawn_coin(cell: Vector2i, base_value: int, from_world: Vector2 = Vector2.INF) -> bool:
	if _board == null or _board.grid == null or not _board.grid.is_walkable(cell):
		return false
	var value: int = base_value * (2 if double_points_active else 1)
	if _coins.has(cell):
		var existing: Dictionary = _coins[cell] as Dictionary
		existing["value"] = int(existing["value"]) + value
		existing["lifetime"] = Constants.GOLD_RUSH_COIN_LIFETIME_SECONDS
		queue_redraw()
		return true
	var target_world: Vector2 = _board.grid_to_global(cell)
	var origin: Vector2 = target_world if from_world == Vector2.INF else from_world
	_coins[cell] = {
		"value": value,
		"lifetime": Constants.GOLD_RUSH_COIN_LIFETIME_SECONDS,
		"origin": to_local(origin),
		"target": to_local(target_world),
		"pop_elapsed": 0.0,
		"pop_duration": 0.28 if from_world != Vector2.INF else 0.16,
	}
	queue_redraw()
	return true


func on_actor_eliminated(victim: Player, _attacker: Node2D) -> void:
	if not _active or victim == null or not is_instance_valid(victim):
		return
	var current_score: int = get_score(victim)
	var drop_total: int = floori(float(current_score) * Constants.GOLD_RUSH_DEATH_DROP_RATIO)
	if drop_total > 0:
		scores[victim] = maxi(current_score - drop_total, 0)
		Events.floating_text_requested.emit(
			victim.global_position,
			"-%d 金币!" % drop_total,
			Color(1.0, 0.56, 0.36)
		)

	# 爆出 40% 身上积分 + 击杀奖励金币，四散在周围可走格供全员哄抢！
	var scatter_values: Array[int] = []
	var coin_slots: int = Constants.GOLD_RUSH_KILL_BONUS_COINS
	if drop_total > 0:
		var drop_pieces: int = clampi(ceili(float(drop_total) / 15.0), 2, 5)
		var base_piece: int = maxi(1, drop_total / drop_pieces)
		var rem: int = drop_total
		for i: int in range(drop_pieces):
			var v: int = rem if i == drop_pieces - 1 else mini(base_piece, rem)
			if v > 0:
				scatter_values.append(v)
				rem -= v
	for _k: int in range(coin_slots):
		scatter_values.append(Constants.GOLD_RUSH_KILL_COIN_VALUE)

	var scatter_cells: Array[Vector2i] = _find_scatter_cells(victim.grid_position, scatter_values.size())
	for idx: int in range(mini(scatter_values.size(), scatter_cells.size())):
		# 掉落的 40% 积分按原额掉落，击杀奖励在双倍时间翻倍。
		var is_dropped_score: bool = drop_total > 0 and idx < scatter_values.size() - coin_slots
		if is_dropped_score:
			_spawn_raw_coin(scatter_cells[idx], scatter_values[idx], victim.global_position)
		else:
			spawn_coin(scatter_cells[idx], scatter_values[idx], victim.global_position)

	respawn_timers[victim] = {
		"remaining": Constants.GOLD_RUSH_RESPAWN_SECONDS,
		"cell": victim.spawn_cell,
	}
	queue_redraw()


func get_ranked_actors() -> Array[Player]:
	var ranked: Array[Player] = []
	for actor: Player in _actors:
		if is_instance_valid(actor):
			ranked.append(actor)
	ranked.sort_custom(func(a: Player, b: Player) -> bool:
		var sa: int = get_score(a)
		var sb: int = get_score(b)
		if sa != sb:
			return sa > sb
		return _actors.find(a) < _actors.find(b)
	)
	return ranked


func build_leaderboard_summary() -> String:
	var ranked: Array[Player] = get_ranked_actors()
	var parts: Array[String] = []
	for i: int in range(ranked.size()):
		var actor: Player = ranked[i]
		var info: Dictionary = CharacterCatalog.get_info(actor.character_id)
		var name_str: String = str(info.get("display_name", String(actor.character_id)))
		parts.append("#%d %s %d分" % [i + 1, name_str, get_score(actor)])
	return "  ·  ".join(parts)


func evaluate_player_result(player: Player) -> int:
	var player_score: int = get_score(player)
	var best_other: int = -1
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor != player:
			best_other = maxi(best_other, get_score(actor))
	if player_score > best_other:
		return MatchHud.Result.VICTORY
	if player_score == best_other:
		return MatchHud.Result.DRAW
	return MatchHud.Result.DEFEAT


func _spawn_raw_coin(cell: Vector2i, exact_value: int, from_world: Vector2) -> void:
	if _board == null or _board.grid == null or not _board.grid.is_walkable(cell):
		return
	if _coins.has(cell):
		var existing: Dictionary = _coins[cell] as Dictionary
		existing["value"] = int(existing["value"]) + exact_value
		existing["lifetime"] = Constants.GOLD_RUSH_COIN_LIFETIME_SECONDS
		return
	var target_world: Vector2 = _board.grid_to_global(cell)
	_coins[cell] = {
		"value": exact_value,
		"lifetime": Constants.GOLD_RUSH_COIN_LIFETIME_SECONDS,
		"origin": to_local(from_world),
		"target": to_local(target_world),
		"pop_elapsed": 0.0,
		"pop_duration": 0.30,
	}


func _on_crate_destroyed(cell: Vector2i) -> void:
	if not _active or _board == null:
		return
	spawn_coin(cell, Constants.GOLD_RUSH_CRATE_COIN_VALUE, _board.grid_to_global(cell))


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	_collect_coins()
	_update_coin_lifetimes(delta)
	_update_respawns(delta)
	_update_ambient_coins(delta)


func _process(delta: float) -> void:
	_visual_elapsed += delta
	for c_val: Variant in _coins.keys():
		var data: Dictionary = _coins[c_val] as Dictionary
		var dur: float = float(data["pop_duration"])
		data["pop_elapsed"] = minf(float(data["pop_elapsed"]) + delta, dur)
	if not _coins.is_empty() or not respawn_timers.is_empty():
		queue_redraw()


func _collect_coins() -> void:
	for actor: Player in _actors:
		if not is_instance_valid(actor) or not actor.alive:
			continue
		var cell: Vector2i = actor.grid_position
		if not _coins.has(cell):
			continue
		var data: Dictionary = _coins[cell] as Dictionary
		var value: int = int(data.get("value", 0))
		_coins.erase(cell)
		add_score(actor, value)
		Audio.play_sfx(&"pickup")
		Events.floating_text_requested.emit(
			actor.global_position,
			"+%d 金币" % value,
			Color(1.0, 0.88, 0.24)
		)
		queue_redraw()


func _update_coin_lifetimes(delta: float) -> void:
	var expired: Array[Vector2i] = []
	for c_val: Variant in _coins.keys():
		var cell: Vector2i = Vector2i(c_val)
		if not _board.grid.is_walkable(cell):
			expired.append(cell)
			continue
		var data: Dictionary = _coins[cell] as Dictionary
		var rem: float = maxf(float(data["lifetime"]) - delta, 0.0)
		data["lifetime"] = rem
		if rem <= 0.0:
			expired.append(cell)
	for cell: Vector2i in expired:
		_coins.erase(cell)


func _update_respawns(delta: float) -> void:
	var ready_actors: Array[Player] = []
	for actor_key: Variant in respawn_timers.keys():
		var actor: Player = actor_key as Player
		if actor == null or not is_instance_valid(actor) or actor.alive:
			respawn_timers.erase(actor_key)
			continue
		var info: Dictionary = respawn_timers[actor] as Dictionary
		var rem: float = maxf(float(info["remaining"]) - delta, 0.0)
		info["remaining"] = rem
		if rem <= 0.0:
			ready_actors.append(actor)

	for actor: Player in ready_actors:
		var info: Dictionary = respawn_timers[actor] as Dictionary
		var desired_cell: Vector2i = info["cell"] as Vector2i
		respawn_timers.erase(actor)
		var spawn_cell: Vector2i = _find_safe_respawn_cell(desired_cell)
		if spawn_cell.x >= 0:
			actor.respawn_in_gold_rush(spawn_cell)
			if actor is Bot:
				var bot: Bot = actor as Bot
				bot._path.clear()
				bot._decision_remaining = 0.0


func _update_ambient_coins(delta: float) -> void:
	_ambient_cooldown -= delta
	if _ambient_cooldown > 0.0:
		return
	_ambient_cooldown = Constants.GOLD_RUSH_AMBIENT_INTERVAL_SECONDS
	if _coins.size() >= 10:
		return
	var open_cells: Array[Vector2i] = []
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var c := Vector2i(x, y)
			if not _board.grid.is_walkable(c) or _coins.has(c):
				continue
			if _tokens != null and _tokens.has_token(c):
				continue
			var occupied: bool = false
			for actor: Player in _actors:
				if is_instance_valid(actor) and actor.alive and actor.grid_position == c:
					occupied = true
					break
			if not occupied:
				open_cells.append(c)
	if not open_cells.is_empty():
		var chosen: Vector2i = open_cells[_rng.randi_range(0, open_cells.size() - 1)]
		spawn_coin(chosen, Constants.GOLD_RUSH_CRATE_COIN_VALUE)


func _find_scatter_cells(origin: Vector2i, count: int) -> Array[Vector2i]:
	var candidates: Array[Vector2i] = []
	for radius: int in range(1, 4):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var c := Vector2i(origin.x + dx, origin.y + dy)
				if not _board.grid.is_inside(c) or not _board.grid.is_walkable(c):
					continue
				if _tokens != null and _tokens.has_token(c):
					continue
				candidates.append(c)
	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp
	if candidates.size() < count and _board.grid.is_walkable(origin):
		candidates.append(origin)
	return candidates.slice(0, mini(count, candidates.size()))


func _find_safe_respawn_cell(desired: Vector2i) -> Vector2i:
	if _board.grid.is_inside(desired) and _board.grid.is_walkable(desired):
		return desired
	var best: Vector2i = Vector2i(-1, -1)
	var best_dist: float = INF
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var c := Vector2i(x, y)
			if not _board.grid.is_walkable(c):
				continue
			var d: float = Vector2(c - desired).length()
			if d < best_dist:
				best_dist = d
				best = c
	return best


func _draw() -> void:
	if _board == null or _board.grid == null:
		return
	var tile: float = float(Constants.TILE_SIZE)

	# 绘制闪亮的金色 Token 积分币
	for c_val: Variant in _coins.keys():
		var data: Dictionary = _coins[c_val] as Dictionary
		var rem: float = float(data["lifetime"])
		if rem <= 3.0 and int(rem * 10.0) % 2 == 0:
			continue
		var dur: float = maxf(float(data["pop_duration"]), 0.01)
		var t: float = clampf(float(data["pop_elapsed"]) / dur, 0.0, 1.0)
		var pos: Vector2 = (data["origin"] as Vector2).lerp(data["target"] as Vector2, t)
		var arc_y: float = -sin(t * PI) * 26.0
		var bob_y: float = sin(_visual_elapsed * 5.2 + pos.x * 0.05) * 2.6
		var draw_pos: Vector2 = pos + Vector2(0.0, arc_y + bob_y)
		var pulse: float = 0.88 + 0.12 * sin(_visual_elapsed * 6.5)

		draw_circle(draw_pos, 16.0 * pulse, Color(1.0, 0.84, 0.26, 0.30))
		var coin_sz: Vector2 = Vector2(tile * 0.68, tile * 0.68)
		draw_texture_rect(COIN_TEXTURE, Rect2(draw_pos - coin_sz * 0.5, coin_sz), false)
		var val: int = int(data["value"])
		draw_string(
			FONT_BOLD,
			draw_pos + Vector2(-20.0, 22.0),
			"+%d" % val,
			HORIZONTAL_ALIGNMENT_CENTER,
			40.0,
			11,
			Color(1.0, 0.96, 0.72, 0.95)
		)

	# 绘制 3 秒原地复活倒计时光环
	for actor_key: Variant in respawn_timers.keys():
		var actor: Player = actor_key as Player
		if actor == null or not is_instance_valid(actor):
			continue
		var info: Dictionary = respawn_timers[actor] as Dictionary
		var cell: Vector2i = info["cell"] as Vector2i
		var rem: float = float(info["remaining"])
		var center: Vector2 = to_local(_board.grid_to_global(cell))
		var progress: float = 1.0 - clampf(rem / Constants.GOLD_RUSH_RESPAWN_SECONDS, 0.0, 1.0)
		draw_circle(center, 18.0, Color(1.0, 0.88, 0.36, 0.22))
		draw_arc(center, 18.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 28, Color(1.0, 0.92, 0.44, 0.94), 3.0, true)
		var char_info: Dictionary = CharacterCatalog.get_info(actor.character_id)
		var label_str: String = "%s 复活 %ds" % [str(char_info.get("display_name", "")), maxi(1, ceili(rem))]
		draw_string(
			FONT_BOLD,
			center + Vector2(-46.0, -24.0),
			label_str,
			HORIZONTAL_ALIGNMENT_CENTER,
			92.0,
			12,
			Color(1.0, 0.96, 0.78, 0.98)
		)
