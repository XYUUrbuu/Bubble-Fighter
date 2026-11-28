class_name NewYearFirecrackerSystem
extends Node2D

signal fuse_ignited(charge: int, required: int, igniter: Player)
signal salvo_started(igniter: Player, total_cells: int)
signal salvo_wave_detonated(cells: Array[Vector2i])
signal red_envelope_collected(actor: Player, blessing_name: String)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const RED_ENVELOPE_TEX_PATH: String = "res://art/pickups/pickup_red_envelope.png"

enum SalvoState { IDLE, WARNING, FIRING }

var _board: Board = null
var _tokens: TokenSystem = null
var _pickups: PickupSystem = null
var _actors: Array[Player] = []
var _gold_rush: GoldRushSystem = null
var _king_system: KingOfGardenSystem = null
var _active: bool = false

var fuse_charge: int = 0
var salvo_state: int = SalvoState.IDLE
var total_salvos_triggered: int = 0
var total_envelopes_collected: int = 0

var _ignite_cooldown: float = 0.0
var _salvo_owner: Player = null
var _warning_remaining: float = 0.0
var _wave_timer: float = 0.0
var _wave_index: int = 0
var _salvo_waves: Array[Array] = []
var _warning_cells: Dictionary = {}
var _envelopes: Dictionary = {}
var _confetti: Array[Dictionary] = []
var _visual_time: float = 0.0
var _envelope_tex: Texture2D = null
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

	fuse_charge = 0
	salvo_state = SalvoState.IDLE
	total_salvos_triggered = 0
	total_envelopes_collected = 0
	_ignite_cooldown = 0.0
	_salvo_owner = null
	_warning_remaining = 0.0
	_wave_timer = 0.0
	_wave_index = 0
	_salvo_waves.clear()
	_warning_cells.clear()
	_envelopes.clear()
	_confetti.clear()
	_visual_time = 0.0

	if ResourceLoader.exists(RED_ENVELOPE_TEX_PATH):
		_envelope_tex = ResourceLoader.load(RED_ENVELOPE_TEX_PATH) as Texture2D

	_active = _board != null and _board.map_id == &"newyear_fair"
	if not _active:
		set_physics_process(false)
		set_process(false)
		return

	_ensure_layers()
	if not Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.connect(_on_explosion_resolved)
	if not Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.connect(_on_crate_destroyed)

	set_physics_process(true)
	set_process(true)
	_redraw_all()


func stop() -> void:
	_active = false
	salvo_state = SalvoState.IDLE
	_warning_cells.clear()
	_salvo_waves.clear()
	if Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.disconnect(_on_explosion_resolved)
	if Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.disconnect(_on_crate_destroyed)
	set_physics_process(false)
	set_process(false)
	_redraw_all()


func _exit_tree() -> void:
	stop()


func is_active() -> bool:
	return _active


func get_warning_cells() -> Dictionary:
	if not _active or _warning_cells.is_empty():
		return {}
	return _warning_cells.duplicate()


func get_envelope_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for k: Variant in _envelopes.keys():
		cells.append(Vector2i(k))
	return cells


func has_envelope(cell: Vector2i) -> bool:
	return _envelopes.has(cell)


func spawn_red_envelope(cell: Vector2i) -> bool:
	if not _active or _board == null or _board.grid == null:
		return false
	if not _board.grid.is_walkable(cell) or _envelopes.has(cell):
		return false
	if _envelopes.size() >= Constants.NEWYEAR_MAX_ENVELOPES:
		return false
	_envelopes[cell] = {
		"lifetime": Constants.NEWYEAR_ENVELOPE_LIFETIME_SECONDS,
		"phase": _rng.randf_range(0.0, TAU),
	}
	_redraw_all()
	return true


func ignite_fuse(igniter: Player = null, force_trigger: bool = false) -> bool:
	if not _active or _board == null or _board.grid == null:
		return false
	if salvo_state != SalvoState.IDLE:
		return false
	if not force_trigger and _ignite_cooldown > 0.0:
		return false

	_ignite_cooldown = 0.42
	if force_trigger:
		fuse_charge = Constants.NEWYEAR_IGNITE_REQUIRED
	else:
		fuse_charge = mini(fuse_charge + 1, Constants.NEWYEAR_IGNITE_REQUIRED)

	var center_pos: Vector2 = _board.grid_to_global(_board.grid.landmark_cell)
	if igniter != null and is_instance_valid(igniter) and igniter.alive:
		igniter.add_ultimate_charge(Constants.NEWYEAR_IGNITE_ULT_CHARGE)
		_salvo_owner = igniter

	_spawn_confetti_burst(center_pos + Vector2(0.0, -34.0), 14)
	fuse_ignited.emit(fuse_charge, Constants.NEWYEAR_IGNITE_REQUIRED, igniter)

	if fuse_charge >= Constants.NEWYEAR_IGNITE_REQUIRED:
		_begin_firecracker_salvo(igniter)
	else:
		Audio.play_sfx(&"ui_hover")
		Events.floating_text_requested.emit(
			center_pos + Vector2(0.0, -104.0),
			"引线点燃 %d/%d!" % [fuse_charge, Constants.NEWYEAR_IGNITE_REQUIRED],
			Color(1.0, 0.78, 0.24)
		)
	_redraw_all()
	return true


func _ensure_layers() -> void:
	if _ground_layer == null:
		_ground_layer = Node2D.new()
		_ground_layer.name = "NewYearGroundLayer"
		_ground_layer.z_index = 2
		_ground_layer.draw.connect(_draw_ground)
		add_child(_ground_layer)
	if _overlay_layer == null:
		_overlay_layer = Node2D.new()
		_overlay_layer.name = "NewYearOverlayLayer"
		_overlay_layer.z_index = 26
		_overlay_layer.draw.connect(_draw_overlay)
		add_child(_overlay_layer)


func _on_explosion_resolved(blast_cells: Array[Vector2i]) -> void:
	if not _active or salvo_state != SalvoState.IDLE or _board == null or _board.grid == null:
		return
	if _ignite_cooldown > 0.0:
		return
	var center: Vector2i = _board.grid.landmark_cell
	var ring_half: int = Constants.CENTER_LANDMARK_HALF_SIZE + 1
	var touched_ring: bool = false
	for c: Vector2i in blast_cells:
		if absi(c.x - center.x) <= ring_half and absi(c.y - center.y) <= ring_half and not _board.grid.is_landmark(c):
			touched_ring = true
			break
	if not touched_ring:
		return

	# 查找最近的爆炸发起者作为点火英雄，享受鸿运护体与充能奖励。
	var igniter: Player = _find_nearest_living_actor(center)
	ignite_fuse(igniter, false)


func _on_crate_destroyed(cell: Vector2i) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	if _envelopes.size() >= Constants.NEWYEAR_MAX_ENVELOPES:
		return
	if _pickups != null and _pickups.has_pickup(cell):
		return
	if _rng.randf() < Constants.NEWYEAR_CRATE_ENVELOPE_CHANCE:
		spawn_red_envelope(cell)


func _begin_firecracker_salvo(igniter: Player) -> void:
	salvo_state = SalvoState.WARNING
	_warning_remaining = Constants.NEWYEAR_SALVO_WARNING_SECONDS
	_salvo_owner = igniter
	_wave_index = 0
	_wave_timer = 0.0
	total_salvos_triggered += 1
	_salvo_waves = _build_salvo_waves()

	_warning_cells.clear()
	var total_cells: int = 0
	for w_idx: int in range(_salvo_waves.size()):
		var delay_for_wave: float = _warning_remaining + float(w_idx) * Constants.NEWYEAR_SALVO_WAVE_INTERVAL
		for c: Vector2i in _salvo_waves[w_idx]:
			_warning_cells[c] = delay_for_wave
			total_cells += 1

	var center_pos: Vector2 = _board.grid_to_global(_board.grid.landmark_cell)
	_spawn_confetti_burst(center_pos + Vector2(0.0, -40.0), 28)
	Audio.play_sfx(&"fuse_merge")
	if igniter != null and is_instance_valid(igniter) and igniter.alive:
		igniter.apply_speed_boost(2.5)
		Events.floating_text_requested.emit(
			igniter.global_position + Vector2(0.0, -28.0),
			"鸿运加身 · 点燃爆竹!",
			Color(1.0, 0.86, 0.24)
		)
	Events.floating_text_requested.emit(
		center_pos + Vector2(0.0, -106.0),
		"新春鞭炮大齐鸣!!",
		Color(1.0, 0.34, 0.22)
	)
	salvo_started.emit(igniter, total_cells)


func _build_salvo_waves() -> Array[Array]:
	var waves: Array[Array] = []
	if _board == null or _board.grid == null:
		return waves
	var c: Vector2i = _board.grid.landmark_cell
	var half: int = Constants.CENTER_LANDMARK_HALF_SIZE

	# 第 1 波：中庭 5×5 外环四边重点炮位（共 12 格，留出斜角缝隙供极限身法闪避）
	var w0: Array[Vector2i] = []
	for d: int in [-1, 0, 1]:
		_append_valid_salvo_cell(w0, c + Vector2i(d, -(half + 1)))
		_append_valid_salvo_cell(w0, c + Vector2i(d, half + 1))
		_append_valid_salvo_cell(w0, c + Vector2i(-(half + 1), d))
		_append_valid_salvo_cell(w0, c + Vector2i(half + 1, d))
	waves.append(w0)

	# 第 2 波：十字迎春大道中段 + 四象限广场斜角
	var w1: Array[Vector2i] = []
	for offset: Vector2i in [
		Vector2i(0, -3), Vector2i(0, 3), Vector2i(-3, 0), Vector2i(3, 0),
		Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-2, 2), Vector2i(2, 2),
	]:
		_append_valid_salvo_cell(w1, c + offset)
	waves.append(w1)

	# 第 3 波：外展礼花纵横炮点
	var w2: Array[Vector2i] = []
	for offset: Vector2i in [
		Vector2i(0, -4), Vector2i(0, 4),
		Vector2i(-3, -3), Vector2i(3, -3), Vector2i(-3, 3), Vector2i(3, 3),
		Vector2i(-6, 0), Vector2i(6, 0),
	]:
		_append_valid_salvo_cell(w2, c + offset)
	waves.append(w2)

	# 第 4 波：四向迎春大道尽头烟花收尾
	var w3: Array[Vector2i] = []
	for offset: Vector2i in [
		Vector2i(0, -5), Vector2i(0, 5),
		Vector2i(-5, -3), Vector2i(5, -3), Vector2i(-5, 3), Vector2i(5, 3),
		Vector2i(-3, -5), Vector2i(3, -5), Vector2i(-3, 5), Vector2i(3, 5),
	]:
		_append_valid_salvo_cell(w3, c + offset)
	waves.append(w3)

	return waves


func _append_valid_salvo_cell(out: Array[Vector2i], cell: Vector2i) -> void:
	if not _board.grid.is_inside(cell):
		return
	var ct: int = _board.grid.get_cell(cell)
	if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_landmark(cell) or _board.grid.is_side_building_cell(cell):
		return
	if not out.has(cell):
		out.append(cell)


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	_ignite_cooldown = maxf(_ignite_cooldown - delta, 0.0)
	_update_salvo(delta)
	_update_envelopes(delta)


func _update_salvo(delta: float) -> void:
	if salvo_state == SalvoState.WARNING:
		_warning_remaining = maxf(_warning_remaining - delta, 0.0)
		for k: Variant in _warning_cells.keys():
			_warning_cells[k] = maxf(float(_warning_cells[k]) - delta, 0.0)
		if _warning_remaining <= 0.0:
			salvo_state = SalvoState.FIRING
			_wave_index = 0
			_wave_timer = 0.0
	elif salvo_state == SalvoState.FIRING:
		_wave_timer -= delta
		for k: Variant in _warning_cells.keys():
			_warning_cells[k] = maxf(float(_warning_cells[k]) - delta, 0.0)
		if _wave_timer <= 0.0:
			if _wave_index < _salvo_waves.size():
				_detonate_wave(_salvo_waves[_wave_index])
				_wave_index += 1
				_wave_timer = Constants.NEWYEAR_SALVO_WAVE_INTERVAL
			else:
				_finish_salvo()


func _detonate_wave(raw_cells: Array) -> void:
	var cells: Array[Vector2i] = []
	var broke_crate: bool = false
	for item: Variant in raw_cells:
		var cell: Vector2i = Vector2i(item)
		_warning_cells.erase(cell)
		var ct: int = _board.grid.get_cell(cell)
		if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK:
			continue
		cells.append(cell)
		var exp_fx := Explosion.new()
		exp_fx.setup(Explosion.Piece.CENTER, Vector2i.ZERO)
		add_child(exp_fx)
		exp_fx.global_position = _board.grid_to_global(cell)
		_spawn_confetti_burst(exp_fx.global_position, 5)
		if ct == Grid.CellType.CRATE:
			_board.grid.set_cell(cell, Grid.CellType.FLOOR)
			broke_crate = true
			if _tokens != null:
				_tokens.spawn_crate_break_at(cell)
			Events.crate_destroyed.emit(cell)
		if _tokens != null:
			var tok: Token = _tokens.get_token_at(cell)
			if tok != null and not tok.exploded:
				_tokens.trigger_token_chain(tok)

	if broke_crate:
		_board.sync_grid()

	for actor: Player in _actors:
		if actor == null or not is_instance_valid(actor) or not actor.alive:
			continue
		# 点燃第 3 格引线的幸运触发者享受本次齐鸣免疫护体！
		if actor == _salvo_owner:
			continue
		if cells.has(actor.grid_position):
			actor.set_pending_attacker(_salvo_owner, false)
			actor.take_damage()

	Audio.play_sfx(&"explosion")
	salvo_wave_detonated.emit(cells)


func _finish_salvo() -> void:
	salvo_state = SalvoState.IDLE
	fuse_charge = 0
	_warning_cells.clear()
	_salvo_waves.clear()
	_salvo_owner = null
	_spawn_red_envelope_rain(Constants.NEWYEAR_SALVO_ENVELOPE_COUNT)
	var center_pos: Vector2 = _board.grid_to_global(_board.grid.landmark_cell)
	Events.floating_text_requested.emit(
		center_pos + Vector2(0.0, -104.0),
		"红包雨降临 · 抢压岁钱!",
		Color(1.0, 0.84, 0.24)
	)
	Audio.play_sfx(&"ui_confirm")


func _spawn_red_envelope_rain(count: int) -> void:
	if _board == null or _board.grid == null:
		return
	var candidates: Array[Vector2i] = []
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var cell := Vector2i(x, y)
			if not _board.grid.is_walkable(cell):
				continue
			if _envelopes.has(cell):
				continue
			if _pickups != null and _pickups.has_pickup(cell):
				continue
			if _tokens != null and _tokens.has_token(cell):
				continue
			var occupied: bool = false
			for actor: Player in _actors:
				if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
					occupied = true
					break
			if not occupied:
				candidates.append(cell)

	for i: int in range(candidates.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var spawned: int = 0
	for cell: Vector2i in candidates:
		if spawned >= count or _envelopes.size() >= Constants.NEWYEAR_MAX_ENVELOPES:
			break
		if spawn_red_envelope(cell):
			spawned += 1


func _update_envelopes(delta: float) -> void:
	if _envelopes.is_empty():
		return
	var to_remove: Array[Vector2i] = []
	for k: Variant in _envelopes.keys():
		var cell: Vector2i = Vector2i(k)
		var info: Dictionary = _envelopes[cell] as Dictionary
		var rem: float = float(info["lifetime"]) - delta
		info["lifetime"] = rem
		if rem <= 0.0:
			to_remove.append(cell)
			continue
		for actor: Player in _actors:
			if actor != null and is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
				_grant_red_envelope_blessing(actor)
				to_remove.append(cell)
				break
	for cell: Vector2i in to_remove:
		_envelopes.erase(cell)


func _grant_red_envelope_blessing(actor: Player) -> void:
	total_envelopes_collected += 1
	actor.add_ultimate_charge(Constants.NEWYEAR_ENVELOPE_ULT_CHARGE)
	actor.trigger_action_pop(1.0)
	_spawn_confetti_burst(actor.global_position, 16)
	Audio.play_sfx(&"pickup")

	var mode_bonus: String = ""
	if _gold_rush != null and _gold_rush.is_active():
		_gold_rush.add_score(actor, 20)
		mode_bonus = " +20分"
	elif _king_system != null and _king_system.is_active():
		_king_system.add_score(actor, 20.0)
		mode_bonus = " +20分"

	var roll: int = _rng.randi_range(0, 3)
	var label: String = "红包大吉!"
	var col: Color = Color(1.0, 0.84, 0.24)
	match roll:
		0:
			if actor.blast_range < Constants.MAX_BLAST_RANGE:
				actor.blast_range = mini(actor.blast_range + Constants.BLAST_RANGE_STEP, Constants.MAX_BLAST_RANGE)
				label = "红包·火力爆棚!"
			elif actor.token_capacity < Constants.MAX_TOKEN_CAPACITY:
				actor.token_capacity = mini(actor.token_capacity + 1, Constants.MAX_TOKEN_CAPACITY)
				label = "红包·连弹扩容!"
			else:
				actor.apply_speed_boost(3.5)
				label = "红包·守岁疾行!"
			col = Color(1.0, 0.56, 0.26)
		1:
			actor.apply_speed_boost(3.5)
			actor.dash_cooldown_remaining = 0.0
			label = "红包·疾风贺岁!"
			col = Color(1.0, 0.86, 0.26)
		2:
			if not actor.has_shield:
				actor.has_shield = true
				actor._sync_shield_visual()
				label = "红包·平安护身符!"
			elif actor.health < actor.max_health:
				actor.health = mini(actor.health + 1, actor.max_health)
				label = "红包·岁岁安康+1血!"
			else:
				actor.add_ultimate_charge(20.0)
				label = "红包·福运满格!"
			col = Color(0.98, 0.52, 0.64)
		_:
			if actor.remote_charges < Constants.REMOTE_MAX_CHARGES:
				actor.remote_charges = mini(actor.remote_charges + 1, Constants.REMOTE_MAX_CHARGES)
				label = "红包·遥控礼炮+1!"
			else:
				actor.apply_speed_boost(3.2)
				label = "红包·步步高升!"
			col = Color(1.0, 0.42, 0.34)

	Events.floating_text_requested.emit(actor.global_position + Vector2(0.0, -24.0), label + mode_bonus, col)
	red_envelope_collected.emit(actor, label)


func _find_nearest_living_actor(target_cell: Vector2i) -> Player:
	var best: Player = null
	var best_dist: int = 999
	for actor: Player in _actors:
		if actor == null or not is_instance_valid(actor) or not actor.alive:
			continue
		var d: int = absi(actor.grid_position.x - target_cell.x) + absi(actor.grid_position.y - target_cell.y)
		if d < best_dist:
			best_dist = d
			best = actor
	return best


func _spawn_confetti_burst(world_pos: Vector2, count: int) -> void:
	var palette: Array[Color] = [
		Color(0.96, 0.24, 0.22),
		Color(1.0, 0.82, 0.24),
		Color(1.0, 0.56, 0.26),
		Color(1.0, 0.94, 0.72),
	]
	for _i: int in range(count):
		var ang: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(32.0, 120.0)
		_confetti.append({
			"pos": world_pos,
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd - 42.0),
			"life": 0.0,
			"max_life": _rng.randf_range(0.42, 0.82),
			"size": _rng.randf_range(2.6, 5.0),
			"color": palette[_rng.randi_range(0, palette.size() - 1)],
		})


func _process(delta: float) -> void:
	_visual_time += delta
	for i: int in range(_confetti.size() - 1, -1, -1):
		var p: Dictionary = _confetti[i]
		p["life"] = float(p["life"]) + delta
		if float(p["life"]) >= float(p["max_life"]):
			_confetti.remove_at(i)
			continue
		var vel: Vector2 = p["vel"] as Vector2
		vel.y += 145.0 * delta
		p["vel"] = vel
		p["pos"] = (p["pos"] as Vector2) + vel * delta
	_redraw_all()


func _redraw_all() -> void:
	if _ground_layer != null:
		_ground_layer.queue_redraw()
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()


func _draw_ground() -> void:
	if _ground_layer == null or not _active or _board == null or _board.grid == null:
		return
	var tile: float = float(Constants.TILE_SIZE)

	# 1) 中庭鞭炮台脚下暖金喜庆蓄能光环（显示 0~3 格点火热度）
	var center_pos: Vector2 = _ground_layer.to_local(_board.grid_to_global(_board.grid.landmark_cell))
	var heat_ratio: float = float(fuse_charge) / float(Constants.NEWYEAR_IGNITE_REQUIRED)
	if salvo_state != SalvoState.IDLE:
		heat_ratio = 1.0
	if heat_ratio > 0.0:
		var pulse: float = 0.5 + 0.5 * sin(_visual_time * (8.5 if salvo_state != SalvoState.IDLE else 4.8))
		var ring_r: float = tile * (1.88 + 0.08 * pulse)
		_ground_layer.draw_arc(
			center_pos,
			ring_r,
			0.0,
			TAU,
			40,
			Color(1.0, 0.36 + 0.42 * (1.0 - heat_ratio), 0.18, 0.35 + 0.30 * heat_ratio),
			3.2,
			true
		)

	# 2) 鞭炮大齐鸣地面预警靶圈（让玩家与 AI 清晰读懂走位空间）
	for c_val: Variant in _warning_cells.keys():
		var cell: Vector2i = Vector2i(c_val)
		var rem: float = float(_warning_cells[c_val])
		var wp: Vector2 = _ground_layer.to_local(_board.grid_to_global(cell))
		var urgency: float = clampf(1.0 - rem / maxf(Constants.NEWYEAR_SALVO_WARNING_SECONDS, 0.1), 0.0, 1.0)
		var flash: float = 0.5 + 0.5 * sin(_visual_time * 16.0)
		var rect := Rect2(wp - Vector2(tile * 0.45, tile * 0.45), Vector2(tile * 0.90, tile * 0.90))
		_ground_layer.draw_rect(rect, Color(0.98, 0.24, 0.18, 0.18 + 0.22 * urgency + 0.08 * flash), true)
		_ground_layer.draw_rect(rect, Color(1.0, 0.84, 0.24, 0.58 + 0.34 * flash), false, 1.8)
		_ground_layer.draw_arc(wp, tile * (0.14 + 0.24 * (1.0 - urgency)), 0.0, TAU, 16, Color(1.0, 0.90, 0.36, 0.85), 2.0, true)

	# 3) 地上闪亮悬浮的幸运大红包！
	for c_val: Variant in _envelopes.keys():
		var cell: Vector2i = Vector2i(c_val)
		var info: Dictionary = _envelopes[cell] as Dictionary
		var rem: float = float(info["lifetime"])
		if rem < 3.5 and int(_visual_time * 12.0) % 2 == 0:
			continue
		var phase: float = float(info["phase"])
		var bob: float = sin(_visual_time * 4.5 + phase) * 3.0
		var wp: Vector2 = _ground_layer.to_local(_board.grid_to_global(cell))
		_ground_layer.draw_circle(wp + Vector2(0.0, 10.0), 13.0, Color(0.45, 0.12, 0.08, 0.18))
		_ground_layer.draw_circle(wp + Vector2(0.0, bob), 18.5, Color(1.0, 0.78, 0.24, 0.22 + 0.10 * sin(_visual_time * 5.0 + phase)))
		if _envelope_tex != null:
			var sz: float = 38.0
			_ground_layer.draw_texture_rect(_envelope_tex, Rect2(wp + Vector2(-sz * 0.5, -sz * 0.5 + bob), Vector2(sz, sz)), false)
		else:
			var env_r := Rect2(wp + Vector2(-11.0, -14.0 + bob), Vector2(22.0, 28.0))
			_ground_layer.draw_rect(env_r, Color(0.88, 0.16, 0.16, 1.0), true)
			_ground_layer.draw_rect(env_r, Color(1.0, 0.84, 0.28, 1.0), false, 2.0)
			_ground_layer.draw_circle(wp + Vector2(0.0, -2.0 + bob), 5.0, Color(1.0, 0.86, 0.30, 1.0))


func _draw_overlay() -> void:
	if _overlay_layer == null or not _active or _board == null or _board.grid == null:
		return

	# 1) 中央鞭炮台顶部的喜庆点火进度胶囊（炸周边 3 次即触发鞭炮齐鸣+红包雨）
	var center_pos: Vector2 = _overlay_layer.to_local(_board.grid_to_global(_board.grid.landmark_cell))
	var badge_pos: Vector2 = center_pos + Vector2(0.0, -82.0 + sin(_visual_time * 3.8) * 2.0)
	var badge_text: String = "迎春爆竹台  %d/%d" % [fuse_charge, Constants.NEWYEAR_IGNITE_REQUIRED]
	var border_col: Color = Color(0.86, 0.24, 0.18, 0.96)
	var bg_col: Color = Color(1.0, 0.98, 0.92, 0.94)
	if salvo_state != SalvoState.IDLE:
		badge_text = "★ 新春鞭炮大齐鸣! ★"
		border_col = Color(1.0, 0.72, 0.16, 1.0)
		bg_col = Color(0.92, 0.22, 0.18, 0.96)
	elif fuse_charge > 0:
		var dots: String = ""
		for i: int in range(Constants.NEWYEAR_IGNITE_REQUIRED):
			dots += "★" if i < fuse_charge else "☆"
		badge_text = "爆竹引线 %s (%d/%d)" % [dots, fuse_charge, Constants.NEWYEAR_IGNITE_REQUIRED]

	var bw: float = 138.0
	var bh: float = 22.0
	var rect := Rect2(badge_pos - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh))
	_overlay_layer.draw_rect(rect.grow(1.5), Color(0.28, 0.10, 0.08, 0.20), true)
	_overlay_layer.draw_rect(rect, bg_col, true)
	_overlay_layer.draw_rect(rect, border_col, false, 2.0)
	var text_col: Color = Color(1.0, 0.97, 0.86, 1.0) if salvo_state != SalvoState.IDLE else Color(0.56, 0.14, 0.10, 1.0)
	_overlay_layer.draw_string(
		FONT_BOLD,
		Vector2(rect.position.x, rect.position.y + 15.2),
		badge_text,
		HORIZONTAL_ALIGNMENT_CENTER,
		bw,
		11,
		text_col
	)

	# 2) 红金喜庆礼花纸屑粒子
	for p: Dictionary in _confetti:
		var t: float = 1.0 - float(p["life"]) / float(p["max_life"])
		var lp: Vector2 = _overlay_layer.to_local(p["pos"] as Vector2)
		var col: Color = p["color"] as Color
		col.a = t
		var s: float = float(p["size"]) * (0.6 + 0.4 * t)
		_overlay_layer.draw_rect(Rect2(lp - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), col, true)
