class_name GimmickSystem
extends Node2D

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.LEFT,
	Vector2i.DOWN,
	Vector2i.UP,
]

var total_spring_launches: int = 0
var total_shrine_activations: int = 0
var total_turret_fires: int = 0
var total_windmill_gusts: int = 0
var total_gong_rings: int = 0
var total_frost_pulses: int = 0

var _board: Board = null
var _tokens: TokenSystem = null
var _actors: Array = []
var _boss_raid: BossRaidSystem = null
var _portal_pairs: Dictionary = {}
var _portal_cooldowns: Dictionary = {}
var _spring_cooldowns: Dictionary = {}
var _gate_remaining: Dictionary = {}
var _gimmick_contacts: Dictionary = {}


func _ready() -> void:
	set_physics_process(false)


func set_boss_raid_system(boss_sys: BossRaidSystem) -> void:
	_boss_raid = boss_sys


func setup(board: Board, tokens: TokenSystem, actors: Array) -> void:
	set_physics_process(false)
	_board = board
	_tokens = tokens
	_actors = actors
	_boss_raid = null
	_portal_pairs.clear()
	_portal_cooldowns.clear()
	_spring_cooldowns.clear()
	_gate_remaining.clear()
	_gimmick_contacts.clear()
	total_spring_launches = 0
	total_shrine_activations = 0
	total_turret_fires = 0
	total_windmill_gusts = 0
	total_gong_rings = 0
	total_frost_pulses = 0
	if _board == null or _board.grid == null or _tokens == null:
		return

	_configure_gimmicks()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _board == null or _board.grid == null or _tokens == null:
		return

	_update_cooldowns(_portal_cooldowns, delta)
	_update_cooldowns(_spring_cooldowns, delta)
	_update_gates(delta)
	_update_special_building_timers(delta)

	var current_contacts: Dictionary = {}
	for actor in _actors:
		if not is_instance_valid(actor) or not actor.alive:
			continue
		if actor is Player and ((actor as Player).jump_active or (actor as Player).is_ghost):
			continue
		var cell: Vector2i = actor.grid_position
		var phys_cell: Vector2i = _board.global_to_grid(actor.global_position)
		if (
			_board.grid.get_gimmick_type(cell) == Grid.GimmickType.BOOST_PAD
			or _board.grid.get_gimmick_type(phys_cell) == Grid.GimmickType.BOOST_PAD
		):
			actor.apply_speed_boost(Constants.BOOST_PAD_DURATION_SECONDS)
		var contact_cell: Vector2i = phys_cell if _board.grid.get_gimmick_type(phys_cell) >= 0 else cell
		_track_gimmick_contact(actor, contact_cell, current_contacts)
		if actor is Player:
			var p: Player = actor as Player
			if _try_charge_shrine(p, contact_cell):
				continue
			if _try_fire_turret_from_actor(p, contact_cell):
				continue
			if _try_trigger_windmill(p, contact_cell):
				continue
			if _try_trigger_fortune_gong(p, contact_cell):
				continue
			if _try_trigger_frost_totem(p, contact_cell):
				continue
			if _try_spring_actor(p, contact_cell):
				continue
		_move_entity(actor, contact_cell, delta)

	for token in _tokens.get_active_tokens().duplicate():
		if not is_instance_valid(token) or token.exploded:
			continue
		if token.is_catapulting():
			continue
		_track_gimmick_contact(token, token.cell, current_contacts)
		if _try_spring_token(token, token.cell):
			continue
		_move_entity(token, token.cell, delta)
	_gimmick_contacts = current_contacts


func on_explosion_blast(blast_cells: Array[Vector2i], attacker: Node2D) -> void:
	if _board == null or _board.grid == null or _tokens == null:
		return
	for cell: Vector2i in blast_cells:
		match _board.grid.get_gimmick_type(cell):
			Grid.GimmickType.BOMB_TURRET:
				if _board.grid.is_turret_ready(cell):
					var aim_dir: Vector2i = _choose_turret_aim_direction(cell, attacker)
					_fire_turret(cell, attacker, aim_dir)
			Grid.GimmickType.WIND_MILL:
				if _board.grid.is_windmill_ready(cell):
					_activate_windmill(cell, attacker)
			Grid.GimmickType.FORTUNE_GONG:
				if _board.grid.is_gong_ready(cell):
					_activate_fortune_gong(cell, attacker)
			Grid.GimmickType.FROST_TOTEM:
				if _board.grid.is_frost_totem_ready(cell):
					_activate_frost_totem(cell, attacker)


func _configure_gimmicks() -> void:
	var portal_cells: Array[Vector2i] = []
	for cell_value in _board.grid.gimmicks.keys():
		var cell: Vector2i = cell_value
		match _board.grid.get_gimmick_type(cell):
			Grid.GimmickType.PORTAL:
				portal_cells.append(cell)
			Grid.GimmickType.GATE:
				_board.grid.set_gate_state(cell, Grid.GateState.OPEN)
				_gate_remaining[cell] = Constants.GATE_OPEN_SECONDS
			Grid.GimmickType.SPRING_PAD:
				_board.grid.set_gimmick_state_value(cell, "bounce_timer", 0.0)
			Grid.GimmickType.CHARGE_SHRINE:
				_board.grid.set_gimmick_state_value(cell, "cooldown", 0.0)
				_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.CHARGE_SHRINE_RECHARGE_SECONDS)
			Grid.GimmickType.BOMB_TURRET:
				var g_dir: Vector2i = _board.grid.get_gimmick(cell).get("direction", Vector2i.RIGHT)
				_board.grid.set_gimmick_state_value(cell, "cooldown", 0.0)
				_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.TURRET_COOLDOWN_SECONDS)
				_board.grid.set_gimmick_state_value(cell, "fire_flash", 0.0)
				_board.grid.set_gimmick_state_value(cell, "aim_dir", g_dir)
			Grid.GimmickType.WIND_MILL:
				var w_dir: Vector2i = _board.grid.get_gimmick(cell).get("direction", _inward_direction(cell))
				_board.grid.set_gimmick_state_value(cell, "cooldown", 0.0)
				_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.WIND_MILL_COOLDOWN_SECONDS)
				_board.grid.set_gimmick_state_value(cell, "burst_timer", 0.0)
				_board.grid.set_gimmick_state_value(cell, "wind_dir", w_dir)
			Grid.GimmickType.FORTUNE_GONG:
				_board.grid.set_gimmick_state_value(cell, "cooldown", 0.0)
				_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.FORTUNE_GONG_COOLDOWN_SECONDS)
				_board.grid.set_gimmick_state_value(cell, "ring_timer", 0.0)
			Grid.GimmickType.FROST_TOTEM:
				_board.grid.set_gimmick_state_value(cell, "cooldown", 0.0)
				_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.FROST_TOTEM_COOLDOWN_SECONDS)
				_board.grid.set_gimmick_state_value(cell, "pulse_timer", 0.0)

	if portal_cells.size() == 2:
		_portal_pairs[portal_cells[0]] = portal_cells[1]
		_portal_pairs[portal_cells[1]] = portal_cells[0]
	if not _gate_remaining.is_empty():
		_board.sync_grid()


func invalidate_gimmick(cell: Vector2i) -> void:
	if _board == null or _board.grid == null:
		return
	_gate_remaining.erase(cell)
	if _portal_pairs.has(cell):
		var partner: Vector2i = _portal_pairs[cell]
		_portal_pairs.erase(cell)
		_portal_pairs.erase(partner)
		if _board.grid.get_gimmick_type(partner) == Grid.GimmickType.PORTAL:
			_board.grid.clear_gimmick(partner)
			_board.sync_grid()


func _update_cooldowns(cooldowns: Dictionary, delta: float) -> void:
	for entity_id in cooldowns:
		cooldowns[entity_id] = maxf(float(cooldowns[entity_id]) - delta, 0.0)


func _update_special_building_timers(delta: float) -> void:
	for cell_val: Variant in _board.grid.gimmicks.keys():
		var cell: Vector2i = Vector2i(cell_val)
		var gtype: int = _board.grid.get_gimmick_type(cell)
		var state: Dictionary = _board.grid.get_gimmick_state(cell)
		if state.is_empty():
			continue
		match gtype:
			Grid.GimmickType.SPRING_PAD:
				var bt: float = float(state.get("bounce_timer", 0.0))
				if bt > 0.0:
					state["bounce_timer"] = maxf(bt - delta, 0.0)
			Grid.GimmickType.CHARGE_SHRINE:
				var cd: float = float(state.get("cooldown", 0.0))
				if cd > 0.0:
					state["cooldown"] = maxf(cd - delta, 0.0)
			Grid.GimmickType.BOMB_TURRET:
				var tcd: float = float(state.get("cooldown", 0.0))
				if tcd > 0.0:
					state["cooldown"] = maxf(tcd - delta, 0.0)
				var ff: float = float(state.get("fire_flash", 0.0))
				if ff > 0.0:
					state["fire_flash"] = maxf(ff - delta, 0.0)
			Grid.GimmickType.WIND_MILL:
				var wcd: float = float(state.get("cooldown", 0.0))
				if wcd > 0.0:
					state["cooldown"] = maxf(wcd - delta, 0.0)
				var wb: float = float(state.get("burst_timer", 0.0))
				if wb > 0.0:
					state["burst_timer"] = maxf(wb - delta, 0.0)
			Grid.GimmickType.FORTUNE_GONG:
				var gcd: float = float(state.get("cooldown", 0.0))
				if gcd > 0.0:
					state["cooldown"] = maxf(gcd - delta, 0.0)
				var gr: float = float(state.get("ring_timer", 0.0))
				if gr > 0.0:
					state["ring_timer"] = maxf(gr - delta, 0.0)
			Grid.GimmickType.FROST_TOTEM:
				var fcd: float = float(state.get("cooldown", 0.0))
				if fcd > 0.0:
					state["cooldown"] = maxf(fcd - delta, 0.0)
				var fp: float = float(state.get("pulse_timer", 0.0))
				if fp > 0.0:
					state["pulse_timer"] = maxf(fp - delta, 0.0)


func _try_spring_actor(actor: Player, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.SPRING_PAD:
		return false
	if actor.sky_drop_mode or not actor.controls_enabled:
		return false
	var entity_id: int = actor.get_instance_id()
	if float(_spring_cooldowns.get(entity_id, 0.0)) > 0.0:
		return false

	var pref_dir: Vector2i = actor.facing_direction
	if actor.velocity.length() > 8.0:
		if absf(actor.velocity.x) >= absf(actor.velocity.y):
			pref_dir = Vector2i.RIGHT if actor.velocity.x > 0.0 else Vector2i.LEFT
		else:
			pref_dir = Vector2i.DOWN if actor.velocity.y > 0.0 else Vector2i.UP
	if not CARDINAL_DIRS.has(pref_dir):
		pref_dir = _inward_direction(cell)

	var landing: Dictionary = _find_spring_landing(cell, pref_dir, actor)
	if landing.is_empty():
		return false
	var target_cell: Vector2i = landing["cell"] as Vector2i
	var chosen_dir: Vector2i = landing["dir"] as Vector2i
	if not actor.launch_spring_jump(target_cell, chosen_dir, Constants.SPRING_PAD_JUMP_DURATION_SECONDS):
		return false

	_spring_cooldowns[entity_id] = Constants.SPRING_PAD_COOLDOWN_SECONDS
	_board.grid.set_gimmick_state_value(cell, "bounce_timer", 0.44)
	total_spring_launches += 1
	Audio.play_sfx(&"boost")
	Events.floating_text_requested.emit(
		actor.global_position + Vector2(0.0, -26.0),
		"弹跳飞跃!",
		Color(1.0, 0.56, 0.42)
	)
	return true


func _try_spring_token(token: Token, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.SPRING_PAD:
		return false
	var token_id: int = token.get_instance_id()
	if float(_spring_cooldowns.get(token_id, 0.0)) > 0.0:
		return false

	var pref_dir: Vector2i = Vector2i.ZERO
	if token.is_sliding():
		pref_dir = token.slide_direction
	elif token.is_wind_drifting():
		pref_dir = token.wind_direction
	elif is_instance_valid(token.placed_by) and token.placed_by is Player:
		pref_dir = (token.placed_by as Player).facing_direction
	if not CARDINAL_DIRS.has(pref_dir):
		pref_dir = _inward_direction(cell)

	var landing: Dictionary = _find_spring_landing(cell, pref_dir, token)
	if landing.is_empty():
		return false
	var target_cell: Vector2i = landing["cell"] as Vector2i
	var start_pos: Vector2 = _board.grid_to_global(cell)
	var end_pos: Vector2 = _board.grid_to_global(target_cell)

	token.stop_slide(_board)
	token.stop_wind_drift(_board)
	if not _tokens.sync_token_cell(token, target_cell):
		return false
	token.launch_catapult_arc(start_pos, end_pos, 0.26)
	_spring_cooldowns[token_id] = Constants.SPRING_PAD_COOLDOWN_SECONDS
	_board.grid.set_gimmick_state_value(cell, "bounce_timer", 0.44)
	total_spring_launches += 1
	Audio.play_sfx(&"push")
	Events.floating_text_requested.emit(
		start_pos + Vector2(0.0, -22.0),
		"飞弹弹射!",
		Color(1.0, 0.80, 0.34)
	)
	return true


func _find_spring_landing(origin: Vector2i, preferred_dir: Vector2i, entity: Node2D) -> Dictionary:
	var dir_order: Array[Vector2i] = []
	if CARDINAL_DIRS.has(preferred_dir):
		dir_order.append(preferred_dir)
	var inward: Vector2i = _inward_direction(origin)
	if not dir_order.has(inward):
		dir_order.append(inward)
	for d: Vector2i in CARDINAL_DIRS:
		if not dir_order.has(d):
			dir_order.append(d)

	for dir: Vector2i in dir_order:
		for dist: int in range(Constants.SPRING_PAD_JUMP_CELLS, 0, -1):
			var cand: Vector2i = origin + dir * dist
			if not _is_interior(cand):
				continue
			if _boss_raid != null and _boss_raid.is_boss_cell(cand):
				continue
			if _can_entity_enter(cand, entity):
				return {"cell": cand, "dir": dir}
	return {}


func _try_charge_shrine(actor: Player, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.CHARGE_SHRINE:
		return false
	if actor.sky_drop_mode or not _board.grid.is_shrine_ready(cell):
		return false

	_board.grid.set_gimmick_state_value(cell, "cooldown", Constants.CHARGE_SHRINE_RECHARGE_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.CHARGE_SHRINE_RECHARGE_SECONDS)
	total_shrine_activations += 1

	actor.apply_speed_boost(Constants.CHARGE_SHRINE_BOOST_SECONDS)
	actor.trigger_action_pop(0.95)
	if actor.ultimate_charge < Constants.ULTIMATE_MAX_CHARGE - 0.1:
		actor.add_ultimate_charge(Constants.CHARGE_SHRINE_ULT_BONUS)
		Events.floating_text_requested.emit(
			actor.global_position + Vector2(0.0, -28.0),
			"✦ 灵光充能 +%d%%!" % roundi(Constants.CHARGE_SHRINE_ULT_BONUS),
			Color(0.36, 0.94, 0.96)
		)
	else:
		actor.magnet_remaining = maxf(actor.magnet_remaining, Constants.CHARGE_SHRINE_MAGNET_SECONDS)
		if not actor.has_shield:
			actor.has_shield = true
			actor._sync_shield_visual()
		Events.floating_text_requested.emit(
			actor.global_position + Vector2(0.0, -28.0),
			"✦ 满能圣盾祝福!",
			Color(1.0, 0.88, 0.34)
		)
	Audio.play_sfx(&"pickup")
	Audio.play_sfx(&"ui_confirm")
	return true


func _try_fire_turret_from_actor(actor: Player, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.BOMB_TURRET:
		return false
	if actor.sky_drop_mode or not _board.grid.is_turret_ready(cell):
		return false
	var aim_dir: Vector2i = _choose_turret_aim_direction(cell, actor)
	_fire_turret(cell, actor, aim_dir)
	actor.trigger_action_pop(0.85)
	return true


func _choose_turret_aim_direction(cell: Vector2i, activator: Node2D) -> Vector2i:
	# 1) Boss 突袭模式下，自动优先锁定 Boss 本体方向！
	if _boss_raid != null and _boss_raid.is_active():
		for dir: Vector2i in CARDINAL_DIRS:
			var cursor: Vector2i = cell + dir
			for _step: int in range(1, 14):
				if not _board.grid.is_inside(cursor):
					break
				if _boss_raid.is_boss_cell(cursor):
					return dir
				var ct: int = _board.grid.get_cell(cursor)
				if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cursor):
					break
				cursor += dir
		var boss_center := Vector2i(_board.grid.size.x / 2, _board.grid.size.y / 2)
		var bdiff: Vector2i = boss_center - cell
		var cand_boss: Array[Vector2i] = []
		if absi(bdiff.x) >= absi(bdiff.y):
			if bdiff.x != 0:
				cand_boss.append(Vector2i(signi(bdiff.x), 0))
			if bdiff.y != 0:
				cand_boss.append(Vector2i(0, signi(bdiff.y)))
		else:
			if bdiff.y != 0:
				cand_boss.append(Vector2i(0, signi(bdiff.y)))
			if bdiff.x != 0:
				cand_boss.append(Vector2i(signi(bdiff.x), 0))
		for bd: Vector2i in cand_boss:
			if _is_turret_lane_open(cell + bd):
				return bd

	# 2) 扫描四个正交走廊，优先锁定无硬墙阻挡且最近的敌方目标！
	var best_line_dir: Vector2i = Vector2i.ZERO
	var best_line_dist: int = 999
	for dir: Vector2i in CARDINAL_DIRS:
		var cursor: Vector2i = cell + dir
		for step: int in range(1, 15):
			if not _board.grid.is_inside(cursor):
				break
			var ct: int = _board.grid.get_cell(cursor)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cursor):
				break
			for actor_val: Variant in _actors:
				var opp: Player = actor_val as Player
				if not _is_valid_turret_target(opp, activator):
					continue
				if opp.grid_position == cursor and step < best_line_dist:
					best_line_dist = step
					best_line_dir = dir
			if ct == Grid.CellType.CRATE:
				break
			cursor += dir
	if best_line_dir != Vector2i.ZERO:
		return best_line_dir

	# 3) 次选：朝向最近存活敌人的主轴方向（前提是炮口正前方无硬墙阻挡）
	var nearest_enemy: Player = null
	var nearest_dist: int = 999
	for actor_val: Variant in _actors:
		var opp: Player = actor_val as Player
		if not _is_valid_turret_target(opp, activator):
			continue
		var d: int = absi(opp.grid_position.x - cell.x) + absi(opp.grid_position.y - cell.y)
		if d < nearest_dist:
			nearest_dist = d
			nearest_enemy = opp
	if nearest_enemy != null:
		var diff: Vector2i = nearest_enemy.grid_position - cell
		var candidates: Array[Vector2i] = []
		if absi(diff.x) >= absi(diff.y):
			if diff.x != 0:
				candidates.append(Vector2i(signi(diff.x), 0))
			if diff.y != 0:
				candidates.append(Vector2i(0, signi(diff.y)))
		else:
			if diff.y != 0:
				candidates.append(Vector2i(0, signi(diff.y)))
			if diff.x != 0:
				candidates.append(Vector2i(signi(diff.x), 0))
		for cd: Vector2i in candidates:
			if _is_turret_lane_open(cell + cd):
				return cd

	# 4) 兜底：使用触发者朝向或默认朝向棋盘内侧
	if activator is Player:
		var fd: Vector2i = (activator as Player).facing_direction
		if CARDINAL_DIRS.has(fd) and _is_turret_lane_open(cell + fd):
			return fd
	var def_dir: Vector2i = _board.grid.get_gimmick(cell).get("direction", _inward_direction(cell))
	if CARDINAL_DIRS.has(def_dir) and _is_turret_lane_open(cell + def_dir):
		return def_dir
	for d: Vector2i in CARDINAL_DIRS:
		if _is_turret_lane_open(cell + d):
			return d
	return Vector2i.RIGHT


func _is_valid_turret_target(opp: Player, activator: Node2D) -> bool:
	if opp == null or not is_instance_valid(opp) or not opp.alive or opp == activator:
		return false
	if opp.co_op_ally_team and activator is Player and (activator as Player).co_op_ally_team:
		return false
	return true


func _is_turret_lane_open(next_cell: Vector2i) -> bool:
	if not _board.grid.is_inside(next_cell):
		return false
	var ct: int = _board.grid.get_cell(next_cell)
	return ct != Grid.CellType.HARD_WALL and ct != Grid.CellType.STONE_BLOCK and not _board.grid.is_gate_closed(next_cell)


func _fire_turret(cell: Vector2i, activator: Node2D, aim_dir: Vector2i) -> void:
	_board.grid.set_gimmick_state_value(cell, "aim_dir", aim_dir)
	_board.grid.set_gimmick_state_value(cell, "cooldown", Constants.TURRET_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.TURRET_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "fire_flash", Constants.TURRET_FIRE_FLASH_SECONDS)
	total_turret_fires += 1
	var world_pos: Vector2 = _board.grid_to_global(cell)
	_tokens.fire_turret_cannonball(activator, world_pos, aim_dir)
	Events.floating_text_requested.emit(
		world_pos + Vector2(0.0, -26.0),
		"🌹 蔷薇炮开火!",
		Color(0.98, 0.50, 0.66)
	)


func _try_trigger_windmill(actor: Player, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.WIND_MILL:
		return false
	if actor.sky_drop_mode or not _board.grid.is_windmill_ready(cell):
		return false
	_activate_windmill(cell, actor)
	actor.trigger_action_pop(0.9)
	return true


func _activate_windmill(cell: Vector2i, activator: Node2D) -> void:
	var wind_dir: Vector2i = _inward_direction(cell)
	if activator is Player and CARDINAL_DIRS.has((activator as Player).facing_direction):
		wind_dir = (activator as Player).facing_direction
	_board.grid.set_gimmick_state_value(cell, "wind_dir", wind_dir)
	_board.grid.set_gimmick_state_value(cell, "cooldown", Constants.WIND_MILL_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.WIND_MILL_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "burst_timer", Constants.WIND_MILL_SPIN_BURST_SECONDS)
	total_windmill_gusts += 1

	var blown: int = _tokens.blow_nearby_tokens(activator, cell, wind_dir, Constants.WIND_MILL_RADIUS_CELLS)
	if activator is Player and is_instance_valid(activator):
		var p: Player = activator as Player
		p.apply_speed_boost(Constants.WIND_MILL_BOOST_SECONDS)
		p.invincible_remaining = maxf(p.invincible_remaining, 0.25)
	Audio.play_sfx(&"boost")
	var label: String = "🍃 清风吹弹 ×%d!" % blown if blown > 0 else "🍃 清风疾行!"
	Events.floating_text_requested.emit(
		_board.grid_to_global(cell) + Vector2(0.0, -26.0),
		label,
		Color(0.36, 0.84, 0.72)
	)


func _try_trigger_fortune_gong(actor: Player, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.FORTUNE_GONG:
		return false
	if actor.sky_drop_mode or not _board.grid.is_gong_ready(cell):
		return false
	_activate_fortune_gong(cell, actor)
	actor.trigger_action_pop(1.0)
	return true


func _activate_fortune_gong(cell: Vector2i, activator: Node2D) -> void:
	_board.grid.set_gimmick_state_value(cell, "cooldown", Constants.FORTUNE_GONG_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.FORTUNE_GONG_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "ring_timer", Constants.FORTUNE_GONG_RING_SECONDS)
	total_gong_rings += 1

	# 1) 音波震飞半径 4 格内所有炸弹
	_tokens.repel_nearby_tokens(activator, cell, Constants.FORTUNE_GONG_RADIUS_CELLS)

	# 2) 震晕半径 4 格内非友方对手；若处于 Boss 突袭则共振重创 Boss！
	for actor_val: Variant in _actors:
		var opp: Player = actor_val as Player
		if not _is_valid_turret_target(opp, activator):
			continue
		var d: int = absi(opp.grid_position.x - cell.x) + absi(opp.grid_position.y - cell.y)
		if d <= Constants.FORTUNE_GONG_RADIUS_CELLS:
			opp.apply_freeze(Constants.FORTUNE_GONG_FREEZE_SECONDS)

	if _boss_raid != null and _boss_raid.is_active():
		_boss_raid.apply_weapon_hit(activator, &"laser", _board.grid_to_global(cell))

	# 3) 赐予敲锣者鸿运回能 +22% 与全图磁吸祝福（狂吸新春红包与道具！）
	if activator is Player and is_instance_valid(activator):
		var p: Player = activator as Player
		p.add_ultimate_charge(Constants.FORTUNE_GONG_ULT_BONUS)
		p.magnet_remaining = maxf(p.magnet_remaining, Constants.FORTUNE_GONG_MAGNET_SECONDS)

	Audio.play_sfx(&"fuse_merge")
	Audio.play_sfx(&"ui_confirm")
	Events.floating_text_requested.emit(
		_board.grid_to_global(cell) + Vector2(0.0, -28.0),
		"🔔 福运金锣 +%d%%!" % roundi(Constants.FORTUNE_GONG_ULT_BONUS),
		Color(1.0, 0.78, 0.24)
	)


func _try_trigger_frost_totem(actor: Player, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.FROST_TOTEM:
		return false
	if actor.sky_drop_mode or not _board.grid.is_frost_totem_ready(cell):
		return false
	_activate_frost_totem(cell, actor)
	actor.trigger_action_pop(0.95)
	return true


func _activate_frost_totem(cell: Vector2i, activator: Node2D) -> void:
	_board.grid.set_gimmick_state_value(cell, "cooldown", Constants.FROST_TOTEM_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "max_cooldown", Constants.FROST_TOTEM_COOLDOWN_SECONDS)
	_board.grid.set_gimmick_state_value(cell, "pulse_timer", Constants.FROST_TOTEM_PULSE_SECONDS)
	total_frost_pulses += 1

	var hit_cells: Array[Vector2i] = []
	var boss_hit: bool = false
	for dir: Vector2i in CARDINAL_DIRS:
		for step: int in range(1, Constants.FROST_TOTEM_RANGE_CELLS + 1):
			var c: Vector2i = cell + dir * step
			if not _board.grid.is_inside(c):
				break
			if _boss_raid != null and _boss_raid.is_boss_cell(c):
				boss_hit = true
				hit_cells.append(c)
				break
			var ct: int = _board.grid.get_cell(c)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(c):
				break
			hit_cells.append(c)
			if ct == Grid.CellType.CRATE:
				break

	for actor_val: Variant in _actors:
		var opp: Player = actor_val as Player
		if not _is_valid_turret_target(opp, activator):
			continue
		if hit_cells.has(opp.grid_position):
			opp.apply_freeze(Constants.FROST_TOTEM_FREEZE_SECONDS)

	if boss_hit and _boss_raid != null and _boss_raid.is_active():
		_boss_raid.apply_weapon_hit(activator, &"freeze", _board.grid_to_global(cell))

	if activator is Player and is_instance_valid(activator):
		(activator as Player).apply_speed_boost(Constants.FROST_TOTEM_BOOST_SECONDS)

	Audio.play_sfx(&"freeze")
	Events.floating_text_requested.emit(
		_board.grid_to_global(cell) + Vector2(0.0, -28.0),
		"❄ 寒霜冰封波!",
		Color(0.46, 0.86, 1.0)
	)


func _inward_direction(cell: Vector2i) -> Vector2i:
	var center := Vector2i(_board.grid.size.x / 2, _board.grid.size.y / 2)
	var diff: Vector2i = center - cell
	if absi(diff.x) >= absi(diff.y):
		return Vector2i.RIGHT if diff.x >= 0 else Vector2i.LEFT
	return Vector2i.DOWN if diff.y >= 0 else Vector2i.UP


func _is_interior(cell: Vector2i) -> bool:
	return cell.x >= 1 and cell.x < _board.grid.size.x - 1 and cell.y >= 1 and cell.y < _board.grid.size.y - 1


func _update_gates(delta: float) -> void:
	for cell_value in _gate_remaining.keys():
		var cell: Vector2i = cell_value
		if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.GATE:
			_gate_remaining.erase(cell)
			continue
		var remaining: float = maxf(float(_gate_remaining[cell]) - delta, 0.0)
		_gate_remaining[cell] = remaining
		if remaining > 0.0:
			continue

		match _board.grid.get_gate_state(cell):
			Grid.GateState.OPEN:
				_transition_gate(cell, Grid.GateState.WARNING, Constants.GATE_WARNING_SECONDS)
			Grid.GateState.WARNING:
				if not _gate_is_occupied(cell):
					_transition_gate(cell, Grid.GateState.CLOSED, Constants.GATE_CLOSED_SECONDS)
			Grid.GateState.CLOSED:
				_transition_gate(cell, Grid.GateState.OPEN, Constants.GATE_OPEN_SECONDS)


func _transition_gate(cell: Vector2i, state: int, duration: float) -> void:
	_board.grid.set_gate_state(cell, state)
	_gate_remaining[cell] = duration
	_board.sync_grid()
	if state == Grid.GateState.WARNING:
		Audio.play_sfx(&"gate_warning")


func _gate_is_occupied(cell: Vector2i) -> bool:
	for actor in _actors:
		if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return true
	for token in _tokens.get_active_tokens():
		if is_instance_valid(token) and not token.exploded and token.cell == cell:
			return true
	return false


func _move_entity(entity: Node2D, cell: Vector2i, delta: float) -> void:
	if _try_teleport(entity, cell):
		return
	# 被踢出的高速滑行炸弹由 TokenSystem 驱动，不被低速传送带截停。
	if entity is Token and (entity as Token).is_sliding():
		return
	# Bot 正在逐格步进时由步进接管，避免同一帧重复位移；原地停留时可被传送带正常运送。
	if entity is Bot and (entity as Bot).is_grid_moving():
		return
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.CONVEYOR:
		return

	var gimmick: Dictionary = _board.grid.get_gimmick(cell)
	var direction: Vector2i = gimmick.get("direction", Vector2i.ZERO)
	if direction == Vector2i.ZERO:
		return
	var target_cell: Vector2i = cell + direction
	if not _can_entity_enter(target_cell, entity):
		if entity is Token:
			var cell_center: Vector2 = _board.grid_to_global(cell)
			if not entity.global_position.is_equal_approx(cell_center):
				entity.global_position = entity.global_position.move_toward(
					cell_center,
					Constants.CONVEYOR_SPEED * delta
				)
		return

	if entity is Player:
		var player: Player = entity as Player
		player.move_and_collide(Vector2(direction) * Constants.CONVEYOR_SPEED * delta)
		player.sync_grid_position()
		return

	var target_position: Vector2 = _board.grid_to_global(target_cell)
	var new_position: Vector2 = entity.global_position.move_toward(
		target_position,
		Constants.CONVEYOR_SPEED * delta
	)
	entity.global_position = new_position
	if new_position.is_equal_approx(target_position):
		_set_entity_cell(entity, target_cell)


func _try_teleport(entity: Node2D, cell: Vector2i) -> bool:
	if _board.grid.get_gimmick_type(cell) != Grid.GimmickType.PORTAL:
		return false
	var entity_id: int = entity.get_instance_id()
	if float(_portal_cooldowns.get(entity_id, 0.0)) > 0.0 or not _portal_pairs.has(cell):
		return false

	var target_cell: Vector2i = _portal_pairs[cell]
	if not _can_entity_enter(target_cell, entity) or not _set_entity_cell(entity, target_cell):
		return false
	entity.global_position = _board.grid_to_global(target_cell)
	_portal_cooldowns[entity_id] = Constants.PORTAL_COOLDOWN_SECONDS
	Audio.play_sfx(&"portal")
	return true


func _track_gimmick_contact(entity: Node2D, cell: Vector2i, current_contacts: Dictionary) -> void:
	var cue: StringName = &""
	match _board.grid.get_gimmick_type(cell):
		Grid.GimmickType.BOOST_PAD:
			cue = &"boost"
		Grid.GimmickType.CONVEYOR:
			cue = &"conveyor"
		_:
			return

	var entity_id: int = entity.get_instance_id()
	current_contacts[entity_id] = cell
	if _gimmick_contacts.get(entity_id) != cell:
		Audio.play_sfx(cue)


func _set_entity_cell(entity: Node2D, cell: Vector2i) -> bool:
	if entity is Token:
		return _tokens.sync_token_cell(entity as Token, cell)
	# 传送门/传送带让角色落格时必须清掉步进状态，逻辑格与位置同步到格中心。
	if entity is Player:
		(entity as Player).teleport_to(cell)
		return true
	entity.set("grid_position", cell)
	return true


func _can_entity_enter(cell: Vector2i, entity: Node2D) -> bool:
	if not _board.grid.is_walkable(cell):
		return false
	for actor in _actors:
		if actor == entity:
			continue
		if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return false
	for token in _tokens.get_active_tokens():
		if token == entity:
			continue
		if is_instance_valid(token) and not token.exploded and token.cell == cell:
			return false
	return true
