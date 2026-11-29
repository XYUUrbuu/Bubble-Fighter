class_name ChristmasTownSystem
extends Node2D

signal wish_star_charged(stars: int, required: int, trigger_actor: Player)
signal snowball_avalanche_started(caster: Player, snowball_count: int)
signal sleigh_flyover_started(gift_count: int)
signal christmas_gift_collected(actor: Player, blessing_name: String, midair_catch: bool)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const GIFT_TEX_PATH: String = "res://art/pickups/pickup_christmas_gift.png"
const SNOWBALL_TEX_PATH: String = "res://art/gimmicks/christmas_snowball.png"

var _board: Board = null
var _tokens: TokenSystem = null
var _pickups: PickupSystem = null
var _actors: Array[Player] = []
var _gold_rush: GoldRushSystem = null
var _king_system: KingOfGardenSystem = null
var _active: bool = false

var _ice_cells: Dictionary = {}
var _gifts: Dictionary = {}  # Vector2i -> {life, max_life, bob_phase}
var _air_gifts: Array[Dictionary] = []  # In-flight gift parcels from Santa's sleigh
var _snowballs: Array[Dictionary] = []  # Active rolling giant snowballs
var _wish_orbs: Array[Dictionary] = []  # Flying golden wish stars from crates to tree
var _snow_bursts: Array[Dictionary] = []  # Snow puff burst particles

var wish_stars: int = 0
var crates_toward_star: int = 0
var next_sleigh_in: float = Constants.CHRISTMAS_SLEIGH_FIRST_SECONDS
var total_sleigh_flyovers: int = 0
var total_gifts_collected: int = 0
var total_avalanches_triggered: int = 0
var total_ice_curls: int = 0

var _sleigh_active: bool = false
var _sleigh_progress: float = 0.0
var _sleigh_y: float = 120.0
var _sleigh_dir: int = 1
var _sleigh_drop_queue: Array[Dictionary] = []
var _avalanche_parity: int = 0
var _blast_charge_cooldown: float = 0.0
var _visual_time: float = 0.0

var _gift_tex: Texture2D = null
var _snowball_tex: Texture2D = null
var _ground_layer: Node2D = null
var _overlay_layer: Node2D = null
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)
	set_process(false)


func setup(
	board: Board,
	tokens: TokenSystem,
	pickups: PickupSystem,
	actors: Array[Player],
	gold_rush: GoldRushSystem = null,
	king_system: KingOfGardenSystem = null
) -> void:
	_board = board
	_tokens = tokens
	_pickups = pickups
	_actors = actors
	_gold_rush = gold_rush
	_king_system = king_system
	_rng.randomize()

	_ice_cells.clear()
	_gifts.clear()
	_air_gifts.clear()
	_snowballs.clear()
	_wish_orbs.clear()
	_snow_bursts.clear()
	_sleigh_drop_queue.clear()
	wish_stars = 0
	crates_toward_star = 0
	next_sleigh_in = Constants.CHRISTMAS_SLEIGH_FIRST_SECONDS
	total_sleigh_flyovers = 0
	total_gifts_collected = 0
	total_avalanches_triggered = 0
	total_ice_curls = 0
	_sleigh_active = false
	_sleigh_progress = 0.0
	_avalanche_parity = 0
	_blast_charge_cooldown = 0.0
	_visual_time = 0.0

	if ResourceLoader.exists(GIFT_TEX_PATH):
		_gift_tex = ResourceLoader.load(GIFT_TEX_PATH) as Texture2D
	if ResourceLoader.exists(SNOWBALL_TEX_PATH):
		_snowball_tex = ResourceLoader.load(SNOWBALL_TEX_PATH) as Texture2D

	_active = _board != null and _board.map_id == &"christmas_town" and not _board.sky_drop_open_arena
	if not _active:
		stop()
		return

	for c: Vector2i in Constants.CHRISTMAS_ICE_CELLS:
		if _board.grid != null and _board.grid.is_inside(c):
			_ice_cells[c] = true

	_ensure_layers()
	if not Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.connect(_on_crate_destroyed)
	if not Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.connect(_on_explosion_resolved)
	if _tokens != null and not _tokens.token_placed.is_connected(_on_token_placed):
		_tokens.token_placed.connect(_on_token_placed)

	set_physics_process(true)
	set_process(true)
	_redraw_all()


func stop() -> void:
	_active = false
	_sleigh_active = false
	_sleigh_drop_queue.clear()
	_snowballs.clear()
	_air_gifts.clear()
	_gifts.clear()
	_wish_orbs.clear()
	_snow_bursts.clear()
	if Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.disconnect(_on_crate_destroyed)
	if Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.disconnect(_on_explosion_resolved)
	if _tokens != null and _tokens.token_placed.is_connected(_on_token_placed):
		_tokens.token_placed.disconnect(_on_token_placed)
	set_physics_process(false)
	set_process(false)
	_redraw_all()


func _exit_tree() -> void:
	stop()


func is_active() -> bool:
	return _active


func is_ice_cell(cell: Vector2i) -> bool:
	return _active and _ice_cells.has(cell)


func get_ice_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Variant in _ice_cells.keys():
		out.append(Vector2i(k))
	return out


func get_gift_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Variant in _gifts.keys():
		out.append(Vector2i(k))
	return out


func has_gift(cell: Vector2i) -> bool:
	return _gifts.has(cell)


func get_active_snowball_count() -> int:
	return _snowballs.size()


func get_warning_cells() -> Dictionary:
	var out: Dictionary = {}
	if not _active or _board == null or _board.grid == null:
		return out
	for sb: Dictionary in _snowballs:
		var pos: Vector2 = sb["pos"] as Vector2
		var dir: Vector2i = sb["dir"] as Vector2i
		var cur_cell: Vector2i = _local_to_grid(pos)
		var spd: float = maxf(float(sb["speed"]), 60.0)
		for step: int in range(0, 5):
			var ahead: Vector2i = cur_cell + dir * step
			if not _board.grid.is_inside(ahead):
				break
			var ct: int = _board.grid.get_cell(ahead)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(ahead):
				break
			var eta: float = maxf(0.05, float(step * Constants.TILE_SIZE) / spd)
			if not out.has(ahead) or eta < float(out[ahead]):
				out[ahead] = eta
	return out


func spawn_christmas_gift(cell: Vector2i) -> bool:
	if not _active or _board == null or _board.grid == null:
		return false
	if not _board.grid.is_walkable(cell) or _gifts.has(cell):
		return false
	if _gifts.size() >= Constants.CHRISTMAS_GIFT_MAX_ON_MAP:
		return false
	_gifts[cell] = {
		"life": Constants.CHRISTMAS_GIFT_LIFETIME_SECONDS,
		"max_life": Constants.CHRISTMAS_GIFT_LIFETIME_SECONDS,
		"bob_phase": _rng.randf() * TAU,
	}
	_spawn_snow_burst(_board.grid_to_local(cell), Color(1.0, 0.88, 0.42), 8)
	_redraw_all()
	return true


func trigger_sleigh_flyover_now(forced_cells: Array[Vector2i] = []) -> bool:
	if not _active or _board == null or _board.grid == null:
		return false
	var target_cells: Array[Vector2i] = []
	if not forced_cells.is_empty():
		for fc: Vector2i in forced_cells:
			if _board.grid.is_walkable(fc) and not _gifts.has(fc):
				target_cells.append(fc)
	else:
		var budget: int = mini(
			Constants.CHRISTMAS_SLEIGH_GIFT_COUNT,
			maxi(Constants.CHRISTMAS_GIFT_MAX_ON_MAP - _gifts.size() - _air_gifts.size(), 0)
		)
		if budget <= 0:
			return false
		var pool: Array[Vector2i] = []
		for y: int in range(1, _board.grid.size.y - 1):
			for x: int in range(1, _board.grid.size.x - 1):
				var c := Vector2i(x, y)
				if not _board.grid.is_walkable(c) or _gifts.has(c):
					continue
				if _tokens != null and _tokens.has_token(c):
					continue
				if _pickups != null and _pickups.has_pickup(c):
					continue
				pool.append(c)
		pool.shuffle()
		for c: Vector2i in pool:
			if target_cells.size() >= budget:
				break
			var far_enough: bool = true
			for ex: Vector2i in target_cells:
				if absi(c.x - ex.x) + absi(c.y - ex.y) < 3:
					far_enough = false
					break
			if far_enough:
				target_cells.append(c)
	if target_cells.is_empty():
		return false

	_sleigh_active = true
	_sleigh_progress = 0.0
	_sleigh_dir = 1 if (total_sleigh_flyovers % 2 == 0) else -1
	_sleigh_y = float(Constants.TILE_SIZE) * (3.6 if _sleigh_dir > 0 else 10.6)
	_sleigh_drop_queue.clear()
	total_sleigh_flyovers += 1
	next_sleigh_in = Constants.CHRISTMAS_SLEIGH_INTERVAL_SECONDS

	for idx: int in range(target_cells.size()):
		var t_drop: float = 0.16 + 0.64 * (float(idx) / maxf(float(target_cells.size() - 1), 1.0))
		_sleigh_drop_queue.append({
			"trigger_p": t_drop,
			"target_cell": target_cells[idx],
			"launched": false,
		})

	Audio.play_sfx(&"pickup")
	sleigh_flyover_started.emit(target_cells.size())
	_redraw_all()
	return true


func add_wish_star(trigger_actor: Player = null, force_trigger: bool = false) -> bool:
	if not _active or _board == null or _board.grid == null:
		return false
	if force_trigger:
		wish_stars = Constants.CHRISTMAS_WISH_STARS_REQUIRED
	else:
		wish_stars = mini(wish_stars + 1, Constants.CHRISTMAS_WISH_STARS_REQUIRED)

	var center_world: Vector2 = _board.grid_to_global(_board.grid.landmark_cell)
	if trigger_actor != null and trigger_actor.alive:
		trigger_actor.add_ultimate_charge(12.0)
	Audio.play_sfx(&"pickup")
	Events.floating_text_requested.emit(
		center_world + Vector2(0.0, -48.0),
		"星愿充能 %d/%d ★" % [wish_stars, Constants.CHRISTMAS_WISH_STARS_REQUIRED],
		Color(1.0, 0.88, 0.32)
	)
	wish_star_charged.emit(wish_stars, Constants.CHRISTMAS_WISH_STARS_REQUIRED, trigger_actor)

	if wish_stars >= Constants.CHRISTMAS_WISH_STARS_REQUIRED:
		trigger_snowball_avalanche(trigger_actor)
	_redraw_all()
	return true


func trigger_snowball_avalanche(caster: Player = null) -> int:
	if not _active or _board == null or _board.grid == null:
		return 0
	wish_stars = 0
	crates_toward_star = 0
	total_avalanches_triggered += 1
	var even_wave: bool = (_avalanche_parity % 2) == 1
	_avalanche_parity += 1

	if caster != null and caster.alive:
		caster.apply_speed_boost(2.5)
		Events.floating_text_requested.emit(
			caster.global_position + Vector2(0.0, -30.0),
			"星愿护体! 滚雪球!",
			Color(0.56, 0.90, 1.0)
		)

	var c: Vector2i = _board.grid.landmark_cell
	var spawns: Array[Array] = [
		[c + Vector2i(0, -2), Vector2i.UP],
		[c + Vector2i(0, 2), Vector2i.DOWN],
		[c + Vector2i(-2, 1 if even_wave else -1), Vector2i.LEFT],
		[c + Vector2i(2, -1 if even_wave else 1), Vector2i.RIGHT],
	]
	var spawned_count: int = 0
	for spec: Array in spawns:
		var start_cell: Vector2i = spec[0] as Vector2i
		var dir: Vector2i = spec[1] as Vector2i
		if not _board.grid.is_inside(start_cell):
			continue
		var ct: int = _board.grid.get_cell(start_cell)
		if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK:
			continue
		var start_pos: Vector2 = _board.grid_to_local(start_cell)
		_snowballs.append({
			"pos": start_pos,
			"dir": dir,
			"speed": Constants.CHRISTMAS_SNOWBALL_SPEED,
			"rot": 0.0,
			"caster": caster,
			"hit_ids": {},
			"distance": 0.0,
		})
		_spawn_snow_burst(start_pos, Color(0.84, 0.96, 1.0), 10)
		spawned_count += 1

	Audio.play_sfx(&"freeze")
	snowball_avalanche_started.emit(caster, spawned_count)
	_redraw_all()
	return spawned_count


func _ensure_layers() -> void:
	if _board == null:
		return
	if _ground_layer == null or not is_instance_valid(_ground_layer):
		_ground_layer = Node2D.new()
		_ground_layer.name = "ChristmasGroundLayer"
		_ground_layer.z_index = 2
		_ground_layer.draw.connect(_draw_ground)
		_board.add_child(_ground_layer)
	if _overlay_layer == null or not is_instance_valid(_overlay_layer):
		_overlay_layer = Node2D.new()
		_overlay_layer.name = "ChristmasOverlayLayer"
		_overlay_layer.z_index = 25
		_overlay_layer.draw.connect(_draw_overlay)
		_board.add_child(_overlay_layer)


func _on_token_placed(token: Token, placed_by: Node2D) -> void:
	if not _active or token == null or not is_instance_valid(token) or _tokens == null:
		return
	if not is_ice_cell(token.cell):
		return
	if not (placed_by is Player):
		return
	var actor: Player = placed_by as Player
	var dir: Vector2i = actor.facing_direction
	if dir == Vector2i.ZERO:
		return
	# 冰面自动滑弹：踩在冰面滑道上放置炸弹，只要前方格可滑入即自动触发冰壶滑弹！
	if _tokens.try_kick_token_node(actor, token, dir):
		total_ice_curls += 1
		_spawn_snow_burst(_board.grid_to_local(token.cell), Color(0.70, 0.94, 1.0), 8)
		Events.floating_text_requested.emit(
			actor.global_position + Vector2(0.0, -24.0),
			"冰壶滑弹!",
			Color(0.46, 0.88, 1.0)
		)


func _on_crate_destroyed(cell: Vector2i) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	# 炸碎礼物箱向中央星愿圣诞树飞去一颗星愿微光，每 4 箱自动点亮 1 颗圣诞星愿！
	var start_pos: Vector2 = _board.grid_to_local(cell)
	var end_pos: Vector2 = _board.grid_to_local(_board.grid.landmark_cell) + Vector2(0.0, -34.0)
	_wish_orbs.append({
		"from": start_pos,
		"to": end_pos,
		"elapsed": 0.0,
		"duration": 0.62,
	})
	crates_toward_star += 1
	if crates_toward_star >= Constants.CHRISTMAS_WISH_CRATES_PER_STAR:
		crates_toward_star = 0
		add_wish_star(_find_nearest_living_actor(cell))


func _on_explosion_resolved(blast_cells: Array[Vector2i]) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	if _blast_charge_cooldown > 0.0:
		return
	var center: Vector2i = _board.grid.landmark_cell
	var touched: bool = false
	var touch_cell: Vector2i = center
	for c: Vector2i in blast_cells:
		if absi(c.x - center.x) <= 2 and absi(c.y - center.y) <= 2:
			touched = true
			touch_cell = c
			break
	if touched:
		_blast_charge_cooldown = 0.85
		add_wish_star(_find_nearest_living_actor(touch_cell))


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	if _blast_charge_cooldown > 0.0:
		_blast_charge_cooldown = maxf(0.0, _blast_charge_cooldown - delta)

	# 1) Santa's Sleigh periodic flyover timer
	if not _sleigh_active:
		next_sleigh_in -= delta
		if next_sleigh_in <= 0.0:
			if not trigger_sleigh_flyover_now():
				next_sleigh_in = 6.0
	else:
		_update_sleigh(delta)

	# 2) In-flight sleigh gifts -> ground gifts (+ mid-air catch!)
	_update_air_gifts(delta)
	_update_ground_gifts(delta)

	# 3) Giant Rolling Snowballs movement, crate smash, chain detonation & freeze hit
	_update_snowballs(delta)


func _update_sleigh(delta: float) -> void:
	_sleigh_progress += delta / 2.2
	var board_w: float = float(_board.grid.size.x * Constants.TILE_SIZE)
	var sleigh_x: float = (
		lerpf(-70.0, board_w + 70.0, _sleigh_progress)
		if _sleigh_dir > 0
		else lerpf(board_w + 70.0, -70.0, _sleigh_progress)
	)
	var sleigh_pos := Vector2(sleigh_x, _sleigh_y + sin(_sleigh_progress * PI * 3.0) * 14.0)

	for item: Dictionary in _sleigh_drop_queue:
		if not bool(item["launched"]) and _sleigh_progress >= float(item["trigger_p"]):
			item["launched"] = true
			var target_cell: Vector2i = item["target_cell"] as Vector2i
			_air_gifts.append({
				"from": sleigh_pos,
				"to": _board.grid_to_local(target_cell),
				"target_cell": target_cell,
				"elapsed": 0.0,
				"duration": 0.76,
			})

	if _sleigh_progress >= 1.0:
		_sleigh_active = false
		_sleigh_drop_queue.clear()


func _update_air_gifts(delta: float) -> void:
	for i: int in range(_air_gifts.size() - 1, -1, -1):
		var ag: Dictionary = _air_gifts[i]
		ag["elapsed"] = float(ag["elapsed"]) + delta
		if float(ag["elapsed"]) >= float(ag["duration"]):
			var cell: Vector2i = ag["target_cell"] as Vector2i
			_air_gifts.remove_at(i)
			# 空中接礼检测：若玩家提前站在落点光环上直接空中接住礼盒，奖励双倍终极技充能！
			var catcher: Player = _find_actor_on_cell(cell)
			if catcher != null:
				_grant_christmas_gift_blessing(catcher, true)
				_spawn_snow_burst(_board.grid_to_local(cell), Color(1.0, 0.90, 0.42), 14)
			elif _board.grid.is_walkable(cell) and not _gifts.has(cell):
				spawn_christmas_gift(cell)


func _update_ground_gifts(delta: float) -> void:
	var expired: Array[Vector2i] = []
	for k: Variant in _gifts.keys():
		var cell := Vector2i(k)
		var g: Dictionary = _gifts[cell]
		g["life"] = float(g["life"]) - delta
		if float(g["life"]) <= 0.0 or not _board.grid.is_walkable(cell):
			expired.append(cell)
			continue
		var collector: Player = _find_actor_on_cell(cell)
		if collector != null:
			expired.append(cell)
			_grant_christmas_gift_blessing(collector, false)
	for c: Vector2i in expired:
		_gifts.erase(c)


func _grant_christmas_gift_blessing(actor: Player, midair: bool) -> void:
	if actor == null or not actor.alive:
		return
	total_gifts_collected += 1
	var ult_gain: float = Constants.CHRISTMAS_GIFT_ULT_CHARGE * (1.8 if midair else 1.0)
	actor.add_ultimate_charge(ult_gain)
	actor.trigger_action_pop(1.0)
	Audio.play_sfx(&"pickup")

	var roll: int = _rng.randi_range(0, 3)
	var label: String = ""
	var col: Color = Color(1.0, 0.86, 0.34)
	match roll:
		0:
			if actor.health < actor.max_health:
				actor.health = mini(actor.health + 1, actor.max_health)
				label = "热可可回血 +1!"
				col = Color(1.0, 0.52, 0.62)
			else:
				actor.has_shield = true
				actor._sync_shield_visual()
				label = "热可可暖盾!"
				col = Color(0.68, 0.82, 1.0)
		1:
			actor.freeze_remaining = 0.0
			actor.dash_cooldown_remaining = 0.0
			actor.apply_speed_boost(5.0)
			label = "拐杖糖极速!"
			col = Color(0.46, 0.94, 0.66)
		2:
			actor.equip_weapon(Pickup.Type.FREEZE)
			label = "极光冰霜炮 +2!"
			col = Color(0.42, 0.88, 1.0)
		_:
			actor.has_shield = true
			actor._sync_shield_visual()
			if actor.blast_range < Constants.MAX_BLAST_RANGE:
				actor.blast_range = mini(actor.blast_range + Constants.BLAST_RANGE_STEP, Constants.MAX_BLAST_RANGE)
			label = "圣诞铃铛祝福!"
			col = Color(1.0, 0.84, 0.32)

	if _gold_rush != null and _gold_rush.is_active():
		_gold_rush.add_score(actor, 25)
		label += " +25分"
	elif _king_system != null and _king_system.is_active():
		_king_system.add_score(actor, 25.0)
		label += " +25分"

	var prefix: String = "空中接礼! " if midair else "礼物 · "
	Events.floating_text_requested.emit(
		actor.global_position + Vector2(0.0, -28.0),
		prefix + label,
		col
	)
	_spawn_snow_burst(_board.to_local(actor.global_position), col, 10)
	christmas_gift_collected.emit(actor, label, midair)


func _local_to_grid(local_pos: Vector2) -> Vector2i:
	var ts: float = float(Constants.TILE_SIZE)
	return Vector2i(int(floorf(local_pos.x / ts)), int(floorf(local_pos.y / ts)))


func _update_snowballs(delta: float) -> void:
	for i: int in range(_snowballs.size() - 1, -1, -1):
		var sb: Dictionary = _snowballs[i]
		var pos: Vector2 = sb["pos"] as Vector2
		var dir: Vector2i = sb["dir"] as Vector2i
		var cur_cell: Vector2i = _local_to_grid(pos)
		var spd: float = float(sb["speed"]) * (1.25 if is_ice_cell(cur_cell) else 1.0)
		var step_vec: Vector2 = Vector2(dir) * spd * delta
		var next_pos: Vector2 = pos + step_vec
		var next_cell: Vector2i = _local_to_grid(next_pos)

		if not _board.grid.is_inside(next_cell):
			_spawn_snow_burst(pos, Color(0.84, 0.96, 1.0), 14)
			_snowballs.remove_at(i)
			continue

		var ct: int = _board.grid.get_cell(next_cell)
		if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(next_cell):
			_spawn_snow_burst(pos, Color(0.84, 0.96, 1.0), 16)
			Audio.play_sfx(&"crate_break")
			_snowballs.remove_at(i)
			continue

		# 滚雪球碾碎沿途礼物木箱！
		if ct == Grid.CellType.CRATE:
			_board.grid.set_cell(next_cell, Grid.CellType.FLOOR)
			_board.sync_grid()
			var c_vfx := CrateBreakVfx.new()
			c_vfx.position = _board.grid_to_local(next_cell)
			c_vfx.setup(Color(0.88, 0.95, 1.0))
			_board.add_child(c_vfx)
			Audio.play_sfx(&"crate_break")
			Events.crate_destroyed.emit(next_cell)
			_spawn_snow_burst(_board.grid_to_local(next_cell), Color(0.92, 0.98, 1.0), 10)

		# 滚雪球引爆沿途炸弹！
		if _tokens != null and _tokens.has_token(next_cell):
			var tok: Token = _tokens.get_token_at(next_cell)
			if tok != null and not tok.exploded:
				_tokens.trigger_token_chain(tok)

		sb["pos"] = next_pos
		sb["rot"] = float(sb["rot"]) + delta * 10.5 * (1.0 if (dir.x + dir.y) >= 0 else -1.0)
		sb["distance"] = float(sb["distance"]) + step_vec.length()

		# 撞击敌方角色：扣 1 血（尊重护盾/无敌）并施加 1.6s 冰霜冻结！
		var caster: Player = sb["caster"] as Player
		var hit_ids: Dictionary = sb["hit_ids"] as Dictionary
		var sb_global: Vector2 = _board.to_global(next_pos)
		for actor: Player in _actors:
			if actor == null or not is_instance_valid(actor) or not actor.alive:
				continue
			if caster != null and actor == caster:
				continue
			var aid: int = actor.get_instance_id()
			if hit_ids.has(aid):
				continue
			if actor.global_position.distance_to(sb_global) <= 26.0:
				hit_ids[aid] = true
				actor.set_pending_attacker(caster, false)
				var damaged: bool = actor.take_damage()
				if actor.alive:
					actor.apply_freeze(Constants.CHRISTMAS_SNOWBALL_FREEZE_SECONDS)
					Events.floating_text_requested.emit(
						actor.global_position + Vector2(0.0, -28.0),
						"雪球冻住!" if damaged else "护盾挡雪球!",
						Color(0.56, 0.90, 1.0)
					)
				_spawn_snow_burst(next_pos, Color(0.76, 0.94, 1.0), 12)


func _find_actor_on_cell(cell: Vector2i) -> Player:
	for actor: Player in _actors:
		if actor != null and is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return actor
	return null


func _find_nearest_living_actor(target_cell: Vector2i) -> Player:
	var best: Player = null
	var best_d: int = 9999
	for actor: Player in _actors:
		if actor == null or not is_instance_valid(actor) or not actor.alive:
			continue
		var d: int = absi(actor.grid_position.x - target_cell.x) + absi(actor.grid_position.y - target_cell.y)
		if d < best_d:
			best_d = d
			best = actor
	return best


func _spawn_snow_burst(local_pos: Vector2, col: Color, count: int) -> void:
	for _i: int in range(count):
		var ang: float = _rng.randf() * TAU
		var spd: float = _rng.randf_range(34.0, 118.0)
		_snow_bursts.append({
			"pos": local_pos,
			"vel": Vector2(cos(ang), sin(ang)) * spd,
			"life": _rng.randf_range(0.32, 0.62),
			"max_life": 0.62,
			"r": _rng.randf_range(2.2, 4.6),
			"col": col,
		})


func _process(delta: float) -> void:
	if not _active:
		return
	_visual_time += delta
	for i: int in range(_wish_orbs.size() - 1, -1, -1):
		var orb: Dictionary = _wish_orbs[i]
		orb["elapsed"] = float(orb["elapsed"]) + delta
		if float(orb["elapsed"]) >= float(orb["duration"]):
			_wish_orbs.remove_at(i)
	for i: int in range(_snow_bursts.size() - 1, -1, -1):
		var p: Dictionary = _snow_bursts[i]
		p["life"] = float(p["life"]) - delta
		if float(p["life"]) <= 0.0:
			_snow_bursts.remove_at(i)
			continue
		p["pos"] = (p["pos"] as Vector2) + (p["vel"] as Vector2) * delta
		p["vel"] = (p["vel"] as Vector2) * maxf(0.0, 1.0 - delta * 4.0)
	_redraw_all()


func _redraw_all() -> void:
	if _ground_layer != null and is_instance_valid(_ground_layer):
		_ground_layer.queue_redraw()
	if _overlay_layer != null and is_instance_valid(_overlay_layer):
		_overlay_layer.queue_redraw()


func _draw_ground() -> void:
	if not _active or _ground_layer == null or _board == null or _board.grid == null:
		return
	var ts: float = float(Constants.TILE_SIZE)

	# 1) 16 格晶莹圣诞冰面滑道（透亮冰蓝 + 斜向高光滑痕 + 雪晶边框）
	for k: Variant in _ice_cells.keys():
		var cell := Vector2i(k)
		var rect := Rect2(Vector2(cell) * ts, Vector2(ts, ts)).grow(-1.5)
		var shimmer: float = 0.5 + 0.5 * sin(_visual_time * 3.0 + float(cell.x) * 0.55 + float(cell.y) * 0.4)
		_ground_layer.draw_rect(rect, Color(0.68, 0.90, 1.0, 0.66 + 0.10 * shimmer), true)
		_ground_layer.draw_rect(rect.grow(-3.0), Color(0.88, 0.97, 1.0, 0.44), true)
		_ground_layer.draw_rect(rect, Color(0.42, 0.76, 0.96, 0.78), false, 1.8)
		# Crisp diagonal ice reflection streak
		var p1: Vector2 = rect.position + Vector2(6.0, rect.size.y * 0.68)
		var p2: Vector2 = rect.position + Vector2(rect.size.x * 0.66, 6.0)
		_ground_layer.draw_line(p1, p2, Color(1.0, 1.0, 1.0, 0.60 + 0.25 * shimmer), 2.4, true)
		_ground_layer.draw_line(p1 + Vector2(10.0, 8.0), p2 + Vector2(10.0, 8.0), Color(1.0, 1.0, 1.0, 0.36), 1.4, true)

	# 2) 中央星愿圣诞树脚下微光环
	var c_pos: Vector2 = _board.grid_to_local(_board.grid.landmark_cell)
	var tree_pulse: float = 0.5 + 0.5 * sin(_visual_time * 3.2)
	_ground_layer.draw_arc(
		c_pos, ts * 1.62, 0.0, TAU, 48,
		Color(1.0, 0.86, 0.36, 0.24 + 0.18 * float(wish_stars) + 0.08 * tree_pulse),
		2.6, true
	)

	# 3) 雪橇空投礼盒地面落点光环（提示玩家抢先站位触发“空中接礼！”）
	for ag: Dictionary in _air_gifts:
		var t_pos: Vector2 = ag["to"] as Vector2
		var prog: float = clampf(float(ag["elapsed"]) / maxf(float(ag["duration"]), 0.01), 0.0, 1.0)
		var rad: float = lerpf(ts * 0.44, ts * 0.24, prog)
		_ground_layer.draw_circle(t_pos, rad, Color(1.0, 0.88, 0.36, 0.22 + 0.22 * prog))
		_ground_layer.draw_arc(t_pos, rad, 0.0, TAU, 24, Color(1.0, 0.78, 0.22, 0.90), 2.2, true)

	# 4) 活跃滚雪球前方滑道霜痕预警
	for sb: Dictionary in _snowballs:
		var pos: Vector2 = sb["pos"] as Vector2
		var dir: Vector2i = sb["dir"] as Vector2i
		var end_p: Vector2 = pos + Vector2(dir) * ts * 2.5
		_ground_layer.draw_line(pos, end_p, Color(0.62, 0.88, 1.0, 0.42), 14.0, true)


func _draw_overlay() -> void:
	if not _active or _overlay_layer == null or _board == null or _board.grid == null:
		return
	var ts: float = float(Constants.TILE_SIZE)

	# 1) 地面待拾取「圣诞惊喜礼盒」
	for k: Variant in _gifts.keys():
		var cell := Vector2i(k)
		var g: Dictionary = _gifts[cell]
		var life: float = float(g["life"])
		if life < 3.2 and int(floorf(_visual_time * 10.0)) % 2 == 0:
			continue
		var bob: float = sin(_visual_time * 4.4 + float(g["bob_phase"])) * 3.8
		var center: Vector2 = _board.grid_to_local(cell) + Vector2(0.0, bob)
		_overlay_layer.draw_circle(center, 18.0, Color(1.0, 0.88, 0.42, 0.26))
		if _gift_tex != null:
			_overlay_layer.draw_texture_rect(_gift_tex, Rect2(center - Vector2(16.0, 16.0), Vector2(32.0, 32.0)), false)
		else:
			_overlay_layer.draw_circle(center, 12.0, Color(0.92, 0.26, 0.28, 0.95))

	# 2) 高弧下坠中的圣诞雪橇礼盒
	for ag: Dictionary in _air_gifts:
		var p: float = clampf(float(ag["elapsed"]) / maxf(float(ag["duration"]), 0.01), 0.0, 1.0)
		var from_p: Vector2 = ag["from"] as Vector2
		var to_p: Vector2 = ag["to"] as Vector2
		var arc_h: float = sin(p * PI) * 84.0
		var pos: Vector2 = from_p.lerp(to_p, p) + Vector2(0.0, -arc_h)
		var sc: float = lerpf(0.75, 1.15, sin(p * PI))
		if _gift_tex != null:
			var sz: float = 30.0 * sc
			_overlay_layer.draw_texture_rect(_gift_tex, Rect2(pos - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), false)

	# 3) 飞向中央圣诞树的金色星愿微光球
	for orb: Dictionary in _wish_orbs:
		var p: float = clampf(float(orb["elapsed"]) / maxf(float(orb["duration"]), 0.01), 0.0, 1.0)
		var pos: Vector2 = (orb["from"] as Vector2).lerp(orb["to"] as Vector2, p) + Vector2(0.0, -sin(p * PI) * 44.0)
		_overlay_layer.draw_circle(pos, 9.0, Color(1.0, 0.90, 0.44, 0.35))
		_overlay_layer.draw_circle(pos, 4.5, Color(1.0, 0.98, 0.80, 0.96))

	# 4) 巨型滚雪球渲染（带滚动自转与动态阴影）
	for sb: Dictionary in _snowballs:
		var pos: Vector2 = sb["pos"] as Vector2
		var rot: float = float(sb["rot"])
		_overlay_layer.draw_set_transform(pos + Vector2(0.0, 14.0), 0.0, Vector2(1.0, 0.36))
		_overlay_layer.draw_circle(Vector2.ZERO, 20.0, Color(0.18, 0.30, 0.46, 0.30))
		_overlay_layer.draw_set_transform(pos, rot, Vector2.ONE)
		if _snowball_tex != null:
			_overlay_layer.draw_texture_rect(_snowball_tex, Rect2(Vector2(-24.0, -24.0), Vector2(48.0, 48.0)), false)
		else:
			_overlay_layer.draw_circle(Vector2.ZERO, 20.0, Color(0.92, 0.97, 1.0, 0.96))
		_overlay_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5) 圣诞老人驯鹿雪橇天空飞跃动画！
	if _sleigh_active:
		var board_w: float = float(_board.grid.size.x * Constants.TILE_SIZE)
		var sx: float = (
			lerpf(-70.0, board_w + 70.0, _sleigh_progress)
			if _sleigh_dir > 0
			else lerpf(board_w + 70.0, -70.0, _sleigh_progress)
		)
		var sy: float = _sleigh_y + sin(_sleigh_progress * PI * 3.0) * 14.0
		var sp := Vector2(sx, sy)
		# Golden glittering flight trail behind sleigh
		for ti: int in range(6):
			var tp: Vector2 = sp + Vector2(-float(_sleigh_dir) * (24.0 + float(ti) * 16.0), sin(_visual_time * 9.0 + float(ti)) * 5.0)
			var ta: float = 0.72 - float(ti) * 0.11
			_overlay_layer.draw_circle(tp, 5.0 - float(ti) * 0.5, Color(1.0, 0.88, 0.38, ta))
		# Cozy storybook red-gold sleigh + prancing reindeer + Santa hat silhouette
		_overlay_layer.draw_set_transform(sp, 0.0, Vector2(float(_sleigh_dir), 1.0))
		# Sleigh runners (gold)
		_overlay_layer.draw_line(Vector2(-26.0, 14.0), Vector2(18.0, 14.0), Color(0.98, 0.80, 0.28), 3.0, true)
		_overlay_layer.draw_arc(Vector2(18.0, 8.0), 6.0, 0.0, PI * 0.65, 10, Color(0.98, 0.80, 0.28), 3.0, true)
		# Red sleigh body
		var hull := PackedVector2Array([
			Vector2(-24.0, 11.0), Vector2(12.0, 11.0), Vector2(16.0, -2.0),
			Vector2(6.0, -2.0), Vector2(2.0, 3.0), Vector2(-18.0, 3.0), Vector2(-24.0, -6.0)
		])
		_overlay_layer.draw_colored_polygon(hull, Color(0.86, 0.20, 0.22, 0.98))
		# Santa red hat & white pom-pom + gift sack
		_overlay_layer.draw_circle(Vector2(-12.0, -2.0), 8.0, Color(0.74, 0.52, 0.30, 0.96))
		_overlay_layer.draw_circle(Vector2(1.0, -6.0), 6.5, Color(0.94, 0.22, 0.24, 0.98))
		_overlay_layer.draw_circle(Vector2(-4.0, -11.0), 3.2, Color(1.0, 1.0, 1.0, 0.98))
		# Reins & prancing reindeer ahead!
		_overlay_layer.draw_line(Vector2(12.0, 2.0), Vector2(36.0, -2.0), Color(1.0, 0.88, 0.42, 0.90), 1.6, true)
		var gallop_y: float = sin(_visual_time * 14.0) * 3.5
		_overlay_layer.draw_circle(Vector2(42.0, 2.0 + gallop_y), 7.5, Color(0.68, 0.44, 0.26, 0.98))
		_overlay_layer.draw_circle(Vector2(50.0, -4.0 + gallop_y), 5.0, Color(0.74, 0.48, 0.28, 0.98))
		_overlay_layer.draw_circle(Vector2(55.0, -4.0 + gallop_y), 2.4, Color(0.98, 0.22, 0.22, 1.0))  # Rudolph red nose!
		_overlay_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6) 中央星愿圣诞树顶部充能胶囊（清晰展示 0/3 -> 3/3 星愿进度）
	var c_top: Vector2 = _board.grid_to_local(_board.grid.landmark_cell) + Vector2(0.0, -ts * 1.56)
	var stars_str: String = ""
	for s_i: int in range(Constants.CHRISTMAS_WISH_STARS_REQUIRED):
		stars_str += "★" if s_i < wish_stars else "☆"
	var tag_text: String = "星愿雪球 %s (%d/%d)" % [stars_str, wish_stars, Constants.CHRISTMAS_WISH_STARS_REQUIRED]
	var pill_w: float = 152.0
	var pill_h: float = 24.0
	var pill_rect := Rect2(c_top - Vector2(pill_w * 0.5, pill_h * 0.5), Vector2(pill_w, pill_h))
	_overlay_layer.draw_rect(pill_rect, Color(0.98, 0.99, 1.0, 0.93), true)
	_overlay_layer.draw_rect(pill_rect, Color(0.24, 0.60, 0.88, 0.92), false, 2.0)
	_overlay_layer.draw_string(
		FONT_BOLD,
		Vector2(pill_rect.position.x, pill_rect.position.y + 17.0),
		tag_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		pill_w,
		13,
		Color(0.14, 0.36, 0.62, 1.0)
	)

	# 7) 冰雪粒子
	for p: Dictionary in _snow_bursts:
		var a: float = clampf(float(p["life"]) / maxf(float(p["max_life"]), 0.01), 0.0, 1.0)
		var col: Color = p["col"] as Color
		_overlay_layer.draw_circle(p["pos"] as Vector2, float(p["r"]) * a, Color(col.r, col.g, col.b, a))
