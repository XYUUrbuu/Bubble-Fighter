class_name Bot extends Player

const DECISION_SECONDS: float = 0.20
const MAX_BFS_VISITS: int = 255
const DIRECTIONS: Array[Vector2i] = [
	Vector2i.LEFT,
	Vector2i.RIGHT,
	Vector2i.UP,
	Vector2i.DOWN,
]

@export var default_character_id: StringName = &"gpt"

enum State { IDLE, ESCAPE, COLLECT, CLEAR_CRATE, HUNT, WANDER }

var state: int = State.IDLE
var difficulty: StringName = &"normal"
var total_distance: float = 0.0
var tokens_placed: int = 0
var llm_active: bool = false
var llm_model_label: String = ""
var llm_status: String = ""
var llm_last_action: StringName = &""
var llm_last_thought: String = ""
var llm_calls_made: int = 0
var llm_directives_applied: int = 0

var _actors: Array = []
var _pickups: PickupSystem = null
var _gold_rush: GoldRushSystem = null
var _king_system: KingOfGardenSystem = null
var _market_stalls: MarketStallSystem = null
var _newyear_system: NewYearFirecrackerSystem = null
var _christmas_system: ChristmasTownSystem = null
var _sky_drop: SkyDropSystem = null
var _boss_raid: BossRaidSystem = null
var _configured: bool = false
var _decision_remaining: float = 0.0
var _decision_interval: float = Constants.BOT_NORMAL_DECISION_SECONDS
var _speed_scale: float = Constants.BOT_NORMAL_SPEED_SCALE
var _path: Array[Vector2i] = []
var _rng := RandomNumberGenerator.new()
var _bot_kick_cooldown: float = 0.0
var _bot_skill_cooldown: float = 0.0
var _llm_directive: Dictionary = {}
var _llm_directive_ttl: float = 0.0
var _llm_poll_cooldown: float = 0.0
var _llm_in_flight: bool = false
var _llm_request_id: int = 0
var _llm_bubble_cooldown: float = 0.0


func _ready() -> void:
	# 场景里显式配置的 character_id 优先，否则使用 Bot 的默认身份。
	var scene_id: StringName = character_id
	if scene_id == CharacterCatalog.DEFAULT_ID:
		scene_id = default_character_id
	apply_character(scene_id)
	apply_difficulty(Session.bot_difficulty)
	super._ready()


func apply_difficulty(difficulty_id: StringName) -> void:
	difficulty = difficulty_id if Session.is_valid_bot_difficulty(difficulty_id) else &"normal"
	match difficulty:
		&"easy":
			_decision_interval = Constants.BOT_EASY_DECISION_SECONDS
			_speed_scale = Constants.BOT_EASY_SPEED_SCALE
		&"hard":
			_decision_interval = Constants.BOT_HARD_DECISION_SECONDS
			_speed_scale = Constants.BOT_HARD_SPEED_SCALE
		_:
			_decision_interval = Constants.BOT_NORMAL_DECISION_SECONDS
			_speed_scale = Constants.BOT_NORMAL_SPEED_SCALE


func get_current_speed() -> float:
	if is_human_controlled:
		return super.get_current_speed()
	var base: float = super.get_current_speed() * _speed_scale
	if dash_remaining > 0.0:
		return maxf(base, Constants.DASH_SPEED)
	return base


func set_gold_rush_system(gold_rush: GoldRushSystem) -> void:
	_gold_rush = gold_rush


func set_king_of_garden_system(king_sys: KingOfGardenSystem) -> void:
	_king_system = king_sys


func set_market_stall_system(stalls: MarketStallSystem) -> void:
	_market_stalls = stalls


func set_newyear_firecracker_system(newyear_sys: NewYearFirecrackerSystem) -> void:
	_newyear_system = newyear_sys


func set_christmas_town_system(christmas_sys: ChristmasTownSystem) -> void:
	_christmas_system = christmas_sys


func set_sky_drop_system(sky_drop: SkyDropSystem) -> void:
	_sky_drop = sky_drop


func set_boss_raid_system(boss_sys: BossRaidSystem) -> void:
	_boss_raid = boss_sys


func _on_jump_landed() -> void:
	_path.clear()
	grid_step_active = false
	step_target_cell = grid_position
	_decision_remaining = 0.0


func _on_teleported() -> void:
	_path.clear()
	_decision_remaining = 0.0


func _append_ready_special_building_goals(goals: Dictionary, danger: Dictionary, max_dist: int = 8) -> void:
	if _board == null or _board.grid == null or sky_drop_mode:
		return
	for g_val: Variant in _board.grid.gimmicks.keys():
		var g_cell: Vector2i = Vector2i(g_val)
		var g_type: int = _board.grid.get_gimmick_type(g_cell)
		var is_ready_building: bool = false
		match g_type:
			Grid.GimmickType.CHARGE_SHRINE:
				is_ready_building = _board.grid.is_shrine_ready(g_cell)
			Grid.GimmickType.BOMB_TURRET:
				is_ready_building = _board.grid.is_turret_ready(g_cell)
			Grid.GimmickType.WIND_MILL:
				is_ready_building = _board.grid.is_windmill_ready(g_cell)
			Grid.GimmickType.FORTUNE_GONG:
				is_ready_building = _board.grid.is_gong_ready(g_cell)
			Grid.GimmickType.FROST_TOTEM:
				is_ready_building = _board.grid.is_frost_totem_ready(g_cell)
			_:
				continue
		if not is_ready_building:
			continue
		var dist: int = absi(g_cell.x - grid_position.x) + absi(g_cell.y - grid_position.y)
		if dist <= 0 or dist > max_dist:
			continue
		if _can_enter(g_cell, danger):
			goals[g_cell] = true


func configure_ai(actors: Array, pickups: PickupSystem, seed_value: int) -> void:
	_actors = actors.duplicate()
	_pickups = pickups
	_rng.seed = seed_value
	_path.clear()
	_decision_remaining = 0.0
	state = State.IDLE
	grid_step_active = false
	step_target_cell = grid_position
	_configured = true
	_init_llm_brain()


func _exit_tree() -> void:
	if _llm_request_id > 0:
		LlmBrain.cancel_request(_llm_request_id)
		_llm_request_id = 0
	_llm_in_flight = false


func _init_llm_brain() -> void:
	if _llm_request_id > 0:
		LlmBrain.cancel_request(_llm_request_id)
		_llm_request_id = 0
	_llm_in_flight = false
	_llm_directive.clear()
	_llm_directive_ttl = 0.0
	llm_last_action = &""
	llm_last_thought = ""
	llm_calls_made = 0
	llm_directives_applied = 0
	_llm_bubble_cooldown = 0.0
	# 落板求生 16 人局仅让阵营队长（squad_index == 1）调用 API，避免 15 个分身同时刷爆接口限额
	var allowed_by_mode: bool = (not sky_drop_mode) or (squad_index <= 1)
	llm_active = (not is_human_controlled) and allowed_by_mode and LlmBrain.is_slot_api_ready(character_id)
	if llm_active:
		llm_model_label = LlmBrain.get_slot_short_model_label(character_id)
		llm_status = "待命"
		_llm_poll_cooldown = 0.30 + _rng.randf_range(0.0, 0.75)
	else:
		llm_model_label = ""
		llm_status = ""
		_llm_poll_cooldown = 0.0


func _physics_process(delta: float) -> void:
	if is_human_controlled:
		super._physics_process(delta)
		return
	_visual_elapsed += delta
	freeze_remaining = maxf(freeze_remaining - delta, 0.0)
	dash_remaining = maxf(dash_remaining - delta, 0.0)
	dash_cooldown_remaining = maxf(dash_cooldown_remaining - delta, 0.0)
	jump_cooldown_remaining = maxf(jump_cooldown_remaining - delta, 0.0)
	magnet_remaining = maxf(magnet_remaining - delta, 0.0)
	if jump_active and alive and controls_enabled:
		var before_j: Vector2 = global_position
		_update_sky_jump(delta)
		total_distance += global_position.distance_to(before_j)
		_update_animation(true)
		return
	_sync_shield_visual()
	_update_invincibility(delta)
	update_boost(delta)
	_laser_cooldown_remaining = maxf(_laser_cooldown_remaining - delta, 0.0)
	_bot_kick_cooldown = maxf(_bot_kick_cooldown - delta, 0.0)
	_bot_skill_cooldown = maxf(_bot_skill_cooldown - delta, 0.0)
	if alive and controls_enabled and freeze_remaining <= 0.0 and not sky_drop_mode:
		add_ultimate_charge(Constants.ULTIMATE_PASSIVE_CHARGE_PER_SEC * delta)
	# Claude 机器人被冰冻且大招满能量时立即释放星芒领域净化脱困！
	if (
		alive
		and controls_enabled
		and _configured
		and freeze_remaining > 0.0
		and character_id == &"claude"
		and is_ultimate_ready()
		and _board != null
		and _tokens != null
		and _board.grid != null
	):
		try_cast_ultimate()
	if not alive or not controls_enabled or freeze_remaining > 0.0 or not _configured:
		dash_remaining = 0.0
		_settle_grid_step()
		velocity = Vector2.ZERO
		if alive:
			_update_animation(false)
		return
	if _board == null or _tokens == null or _board.grid == null:
		dash_remaining = 0.0
		_settle_grid_step()
		velocity = Vector2.ZERO
		_update_animation(false)
		return

	_decision_remaining = maxf(_decision_remaining - delta, 0.0)
	if llm_active:
		_tick_llm_brain(delta)
	# 防嵌墙自愈守卫：若缩圈落石、定时滑门等导致 AI 逻辑格或物理格落入非可行走格，立刻脱困到最近安全格！
	if not sky_drop_mode and not grid_step_active:
		var cur_phys: Vector2i = _board.global_to_grid(global_position)
		if not _board.grid.is_walkable(grid_position) or not _board.grid.is_walkable(cur_phys):
			var rescue: Vector2i = find_nearest_walkable_cell(cur_phys if _board.grid.is_inside(cur_phys) else grid_position)
			if rescue.x >= 0:
				teleport_to(rescue)
	# 步进中不重新决策，路径只在到达格中心后消费。
	if not grid_step_active:
		var danger: Dictionary = _tokens.get_danger_cells()
		if _boss_raid == null or not _boss_raid.is_active():
			if _try_use_skills(danger):
				danger = _tokens.get_danger_cells()
		if _decision_remaining <= 0.0 or _path_is_invalid(danger):
			_decide(danger)
		_try_use_dash(danger)
	_move_along_path(delta)


func _decide_boss_raid(danger: Dictionary) -> void:
	_path.clear()
	# 1) 躲避 Boss 激光、落雷、弹幕、震荡环等一切危险区！
	if danger.has(grid_position):
		state = State.ESCAPE
		_path = _find_escape_path(danger)
		if _path.is_empty():
			_path = _choose_least_danger_step(danger)
		if _path.is_empty():
			_choose_wander(danger)
		return

	# 2) 若有己方遥控炸弹位于 Boss 旁，立刻遥控引爆！
	if remote_charges > 0 and _tokens.get_active_token_count(self) > 0:
		for tok: Token in _tokens.get_active_tokens():
			if is_instance_valid(tok) and not tok.exploded and tok.owner_id == get_instance_id():
				if _boss_raid.get_perimeter_cells().has(tok.cell):
					if try_remote_detonate():
						return

	# 3) 面向 Boss 发射激光 / 寒冰 / 炎爆 / 终极技 / 踢弹暴击！
	var boss_dir: Vector2i = _find_line_direction_to_boss()
	if boss_dir != Vector2i.ZERO:
		facing_direction = boss_dir
		if is_ultimate_ready() and _bot_skill_cooldown <= 0.0:
			var can_cast_boss_ult: bool = true
			if character_id == &"doubao":
				# 豆包近身连环阵仅在紧邻 Boss 攻击圈时贴脸释放，避免远距离空放浪费 3 颗金弹！
				can_cast_boss_ult = _is_near_boss(2)
			elif character_id == &"deepseek":
				can_cast_boss_ult = _is_near_boss(3)
			if can_cast_boss_ult and try_cast_ultimate():
				_bot_skill_cooldown = 0.6
				if character_id == &"doubao":
					_path.clear()
					var post_d: Dictionary = _tokens.get_danger_cells()
					if post_d.has(grid_position):
						state = State.ESCAPE
						_path = _find_escape_path(post_d)
					_decision_remaining = 0.0
				return
		if _laser_cooldown_remaining <= 0.0:
			if laser_charges > 0 and _tokens.fire_laser(self, grid_position, boss_dir):
				laser_charges -= 1
				_laser_cooldown_remaining = Constants.LASER_COOLDOWN_SECONDS
				return
			if freeze_charges > 0 and _tokens.fire_freeze_ray(self, grid_position, boss_dir):
				freeze_charges -= 1
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
				return
			if fireball_charges > 0 and _tokens.fire_fireball_spread(self, global_position, boss_dir):
				fireball_charges -= 1
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
				return
		if can_kick and _bot_kick_cooldown <= 0.0:
			var adj: Vector2i = grid_position + boss_dir
			var tok: Token = _tokens.get_token_at(adj)
			if tok != null and not tok.exploded and not tok.is_sliding():
				if _tokens.try_kick_token(self, grid_position, boss_dir):
					_bot_kick_cooldown = Constants.BOT_KICK_COOLDOWN_SECONDS
					return

	# 4) 优先救援倒地队友！
	var downed_list: Array[Player] = _boss_raid.get_downed_actors()
	if not downed_list.is_empty():
		var rescue_goals: Dictionary = {}
		for d_hero: Player in downed_list:
			var d_cell: Vector2i = _board.global_to_grid(d_hero.global_position)
			if _can_enter(d_cell, danger):
				rescue_goals[d_cell] = true
			for dir: Vector2i in DIRECTIONS:
				var nb: Vector2i = d_cell + dir
				if _can_enter(nb, danger):
					rescue_goals[nb] = true
		if not rescue_goals.is_empty():
			var r_path: Array[Vector2i] = _find_path(grid_position, rescue_goals, danger)
			if not r_path.is_empty():
				state = State.COLLECT
				_path = r_path
				return

	# 5) 拾取附近实用道具与回血花蜜，顺路踩下就绪的灵光充能塔与花园炮台轰炸 Boss！
	var pk_goals: Dictionary = {}
	if _pickups != null:
		for p_cell: Vector2i in _pickups.get_pickup_cells():
			if _can_enter(p_cell, danger) and _pickups.can_actor_collect_cell(self, p_cell):
				pk_goals[p_cell] = true
	_append_ready_special_building_goals(pk_goals, danger, 7)
	if not pk_goals.is_empty():
		var pk_path: Array[Vector2i] = _find_path(grid_position, pk_goals, danger)
		if not pk_path.is_empty() and pk_path.size() <= 7:
			state = State.COLLECT
			_path = pk_path
			return

	# 6) 若正站在 Boss 攻击位且安全，放下炸弹轰炸 Boss！
	var boss_goals: Dictionary = {}
	var arm_reach: int = maxi(1, floori(float(blast_range - 1) / 2.0))
	for b_cell: Vector2i in _boss_raid.get_boss_cells():
		for dir: Vector2i in DIRECTIONS:
			for dist: int in range(1, arm_reach + 1):
				var candidate: Vector2i = b_cell + dir * dist
				if not _board.grid.is_walkable(candidate):
					break
				if _can_enter(candidate, danger):
					boss_goals[candidate] = true
	if boss_goals.has(grid_position):
		if _try_place_token_with_escape(danger):
			return

	# 7) 寻路前往 Boss 周围安全攻击位，或先清箱开路并攒大招
	if not boss_goals.is_empty():
		var atk_path: Array[Vector2i] = _find_path(grid_position, boss_goals, danger)
		if not atk_path.is_empty():
			state = State.HUNT
			_path = atk_path
			return

	var crate_goals: Dictionary = _make_crate_goals(danger)
	if crate_goals.has(grid_position):
		if _try_place_token_with_escape(danger):
			return
	if not crate_goals.is_empty():
		var c_path: Array[Vector2i] = _find_path(grid_position, crate_goals, danger)
		if not c_path.is_empty():
			state = State.CLEAR_CRATE
			_path = c_path
			return

	_choose_wander(danger)


func _find_line_direction_to_boss() -> Vector2i:
	if _boss_raid == null or _board == null or _board.grid == null:
		return Vector2i.ZERO
	for dir: Vector2i in DIRECTIONS:
		var cursor: Vector2i = grid_position + dir
		for _step: int in range(1, 9):
			if not _board.grid.is_inside(cursor):
				break
			if _boss_raid.is_boss_cell(cursor):
				return dir
			var ct: int = _board.grid.get_cell(cursor)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or ct == Grid.CellType.CRATE or _board.grid.is_gate_closed(cursor):
				break
			cursor += dir
	return Vector2i.ZERO


func _is_near_boss(max_manhattan: int = 2) -> bool:
	if _boss_raid == null or not _boss_raid.is_active():
		return false
	for bc: Vector2i in _boss_raid.get_boss_cells():
		var d: int = absi(bc.x - grid_position.x) + absi(bc.y - grid_position.y)
		if d <= max_manhattan:
			return true
	return false


func _decide(danger: Dictionary) -> void:
	_decision_remaining = _decision_interval
	if llm_active and _llm_directive_ttl > 0.0 and not _llm_directive.is_empty():
		if _apply_llm_directive(danger):
			return
	if _sky_drop != null and _sky_drop.is_active():
		_decide_sky_drop(danger)
		return
	if _boss_raid != null and _boss_raid.is_active():
		_decide_boss_raid(danger)
		return
	if _try_use_skills(danger):
		return
	if state == State.ESCAPE and not _path.is_empty() and not _path_is_invalid(danger):
		return
	_path.clear()

	if danger.has(grid_position):
		# 若具备踢弹能力，先尝试将紧邻的炸弹踢走解围。
		if _try_kick_adjacent_bomb(danger, true):
			danger = _tokens.get_danger_cells()
			if not danger.has(grid_position):
				return
		state = State.ESCAPE
		_path = _find_escape_path(danger)
		if _path.is_empty():
			_path = _choose_least_danger_step(danger)
		if _path.is_empty():
			_choose_wander(danger)
		return

	# 非危险状态下：若具备踢弹能力且能把身旁炸弹直线踢向敌方，主动发起远程踢弹攻击。
	if _try_kick_adjacent_bomb(danger, false):
		return

	# 简单难度：非危险状态下有概率休闲漫步，给新手玩家留出更大操作空间。
	if difficulty == &"easy" and _rng.randf() < Constants.BOT_EASY_WANDER_CHANCE:
		_choose_wander(danger)
		return

	# 王座争夺战：积极抢占并坚守当前发光王座区！
	if _king_system != null and _king_system.is_active():
		var zone_cells: Array[Vector2i] = _king_system.get_active_zone_cells()
		if not zone_cells.is_empty():
			if zone_cells.has(grid_position):
				# 已在王座区内：如有对手同在圈内争抢，伺机放弹逼退，否则稳守拿双倍分！
				if _king_system.zone_contested and _tokens.get_active_token_count(self) < token_capacity:
					if _should_attempt_bomb() and _try_place_token_with_escape(danger):
						return
				state = State.IDLE
				return
			var zone_goals: Dictionary = {}
			for zc: Vector2i in zone_cells:
				if _can_enter(zc, danger):
					zone_goals[zc] = true
			if not zone_goals.is_empty():
				var zpath: Array[Vector2i] = _find_path(grid_position, zone_goals, danger)
				if not zpath.is_empty():
					state = State.HUNT
					_path = zpath
					return

	if _pickups != null or (_gold_rush != null and _gold_rush.is_active()) or _market_stalls != null or (_newyear_system != null and _newyear_system.is_active()) or (_christmas_system != null and _christmas_system.is_active()):
		var pickup_goals: Dictionary = {}
		if _newyear_system != null and _newyear_system.is_active():
			for env_cell: Vector2i in _newyear_system.get_envelope_cells():
				if _can_enter(env_cell, danger):
					pickup_goals[env_cell] = true
		if _christmas_system != null and _christmas_system.is_active():
			for gift_cell: Vector2i in _christmas_system.get_gift_cells():
				if _can_enter(gift_cell, danger):
					pickup_goals[gift_cell] = true
		if _gold_rush != null and _gold_rush.is_active():
			for coin_cell: Vector2i in _gold_rush.get_coin_cells():
				if _can_enter(coin_cell, danger):
					pickup_goals[coin_cell] = true
		if _market_stalls != null:
			for promo_cell: Vector2i in _market_stalls.get_active_promo_cells():
				if _can_enter(promo_cell, danger) and (absi(promo_cell.x - grid_position.x) + absi(promo_cell.y - grid_position.y)) <= 7:
					pickup_goals[promo_cell] = true
		if _pickups != null:
			for cell: Vector2i in _pickups.get_pickup_cells():
				# 仅追逐对自身仍有提升空间的道具，避免属性满级后站在无法消费的道具上死锁。
				if _pickups.can_actor_collect_cell(self, cell) and _can_enter(cell, danger):
					pickup_goals[cell] = true
		_append_ready_special_building_goals(pickup_goals, danger, 8)
		if not pickup_goals.is_empty():
			var collect_path: Array[Vector2i] = _find_path(grid_position, pickup_goals, danger)
			if not collect_path.is_empty() or pickup_goals.has(grid_position):
				state = State.COLLECT
				_path = collect_path
				return

	var has_token_slot: bool = _tokens.get_active_token_count(self) < token_capacity
	if has_token_slot:
		var crate_goals: Dictionary = _make_crate_goals(danger)
		var crate_path: Array[Vector2i] = _find_path(grid_position, crate_goals, danger)
		if not crate_path.is_empty() or crate_goals.has(grid_position):
			state = State.CLEAR_CRATE
			_path = crate_path
			if _path.is_empty():
				if not _should_attempt_bomb() or not _try_place_token_with_escape(danger):
					_choose_wander(danger)
			return

		var hunt_goals: Dictionary = _make_hunt_goals(danger)
		var hunt_path: Array[Vector2i] = _find_path(grid_position, hunt_goals, danger)
		if not hunt_path.is_empty() or hunt_goals.has(grid_position):
			state = State.HUNT
			_path = hunt_path
			if _path.is_empty():
				if not _should_attempt_bomb() or not _try_place_token_with_escape(danger):
					_choose_wander(danger)
			return

	_choose_wander(danger)


func _should_attempt_bomb() -> bool:
	if difficulty == &"easy":
		return _rng.randf() < Constants.BOT_EASY_BOMB_CHANCE
	return true


func _try_fire_laser_at_enemy() -> bool:
	var has_weapon: bool = laser_charges > 0 or freeze_charges > 0 or fireball_charges > 0
	if not has_weapon or _laser_cooldown_remaining > 0.0 or _board == null or _tokens == null:
		return false
	for direction: Vector2i in DIRECTIONS:
		if laser_charges > 0 and _has_enemy_in_laser_line(direction, 99):
			if difficulty == &"easy" and _rng.randf() > 0.55:
				continue
			facing_direction = direction
			_update_animation(false)
			if _tokens.fire_laser(self, grid_position, direction):
				laser_charges = maxi(laser_charges - 1, 0)
				_laser_cooldown_remaining = Constants.LASER_COOLDOWN_SECONDS
				trigger_action_pop(0.9)
				_sync_shield_visual()
				return true
		if freeze_charges > 0 and _has_enemy_in_laser_line(direction, Constants.FREEZE_RANGE_CELLS):
			if difficulty == &"easy" and _rng.randf() > 0.55:
				continue
			facing_direction = direction
			_update_animation(false)
			if _tokens.fire_freeze_ray(self, grid_position, direction):
				freeze_charges = maxi(freeze_charges - 1, 0)
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
				trigger_action_pop(0.9)
				_sync_shield_visual()
				return true
		if fireball_charges > 0 and _has_enemy_in_fireball_cone(direction):
			if difficulty == &"easy" and _rng.randf() > 0.55:
				continue
			facing_direction = direction
			_update_animation(false)
			if _tokens.fire_fireball_spread(self, global_position, direction):
				fireball_charges = maxi(fireball_charges - 1, 0)
				_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
				trigger_action_pop(0.95)
				_sync_shield_visual()
				return true
	return false


func _has_enemy_in_laser_line(direction: Vector2i, max_range: int = 99) -> bool:
	var steps: int = 0
	var cursor: Vector2i = grid_position + direction
	while _board.grid.is_inside(cursor) and steps < max_range:
		steps += 1
		var cell_type: int = _board.grid.get_cell(cursor)
		if (
			cell_type == Grid.CellType.HARD_WALL
			or cell_type == Grid.CellType.STONE_BLOCK
			or cell_type == Grid.CellType.CRATE
			or _board.grid.is_gate_closed(cursor)
		):
			return false
		for actor: Variant in _actors:
			if not is_instance_valid(actor) or actor == self:
				continue
			var opponent := actor as Player
			if opponent != null and opponent.alive and opponent.grid_position == cursor:
				return true
		cursor += direction
	return false


func _has_enemy_in_fireball_cone(direction: Vector2i) -> bool:
	var front_cell: Vector2i = grid_position + direction
	if not _board.grid.is_inside(front_cell):
		return false
	var front_type: int = _board.grid.get_cell(front_cell)
	if front_type == Grid.CellType.HARD_WALL or front_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(front_cell):
		return false
	if _has_enemy_in_laser_line(direction, 9):
		return true
	# 炎爆散射为 ±24° 三连火球：检测前方锥形视野内 7 格内的存活对手。
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opponent := actor as Player
		if opponent == null or not opponent.alive:
			continue
		var diff: Vector2i = opponent.grid_position - grid_position
		var fwd: int = diff.x * direction.x + diff.y * direction.y
		var side: int = absi(diff.x * direction.y - diff.y * direction.x)
		if fwd >= 1 and fwd <= 7 and float(side) <= float(fwd) * 0.55:
			return true
	return false


func _try_use_skills(danger: Dictionary) -> bool:
	if sky_drop_mode:
		return false
	if _try_fire_laser_at_enemy():
		return true
	if _try_use_remote_detonator():
		return true
	if _try_use_ultimate(danger):
		return true
	return false


func _try_use_remote_detonator() -> bool:
	if remote_charges <= 0 or _tokens == null or _board == null or _board.grid == null:
		return false
	if _tokens.get_active_token_count(self) <= 0:
		return false
	var oid: int = get_instance_id()
	var blast_cells: Dictionary = {}
	var has_early_token: bool = false
	for tok: Token in _tokens._tokens:
		if not is_instance_valid(tok) or tok.exploded or tok.owner_id != oid:
			continue
		if tok.fuse_remaining > 0.30:
			has_early_token = true
		_collect_token_blast_preview(tok, blast_cells)
	if blast_cells.is_empty():
		return false
	# 避免遥控引爆把自己炸伤（除非护盾/无敌保护）
	if blast_cells.has(grid_position) and invincible_remaining <= 0.25 and not has_shield:
		return false
	var hits_enemy: bool = false
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opp := actor as Player
		if opp != null and opp.alive and blast_cells.has(opp.grid_position):
			hits_enemy = true
			break
	var hits_crate: bool = false
	if not hits_enemy and has_early_token and difficulty != &"easy":
		for c_val: Variant in blast_cells.keys():
			var c: Vector2i = Vector2i(c_val)
			if _board.grid.get_cell(c) == Grid.CellType.CRATE:
				hits_crate = true
				break
	if not hits_enemy and not hits_crate:
		return false
	return try_remote_detonate()


func _collect_token_blast_preview(token: Token, out_cells: Dictionary) -> void:
	out_cells[token.cell] = true
	var arm_len: int = floori(float(token.blast_range - 1) / 2.0)
	for dir: Vector2i in DIRECTIONS:
		for dist: int in range(1, arm_len + 1):
			var c: Vector2i = token.cell + dir * dist
			var ct: int = _board.grid.get_cell(c)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(c):
				break
			out_cells[c] = true
			if ct == Grid.CellType.CRATE and not token.is_mega:
				break


func _try_use_ultimate(danger: Dictionary) -> bool:
	if not is_ultimate_ready() or _board == null or _tokens == null or _board.grid == null:
		return false
	if difficulty == &"easy":
		if _bot_skill_cooldown > 0.0:
			return false
		_bot_skill_cooldown = 1.4
		if _rng.randf() > 0.45:
			return false

	match character_id:
		&"claude":
			var in_zone_fight: bool = (
				_king_system != null
				and _king_system.is_active()
				and _king_system.zone_contested
				and _king_system.get_active_zone_cells().has(grid_position)
			)
			var should_cast: bool = (
				freeze_remaining > 0.0
				or danger.has(grid_position)
				or _has_nearby_token(2)
				or in_zone_fight
				or (not has_shield and _has_nearby_opponent(8))
			)
			if should_cast and try_cast_ultimate():
				return true
		&"deepseek":
			var best_dir: Vector2i = _choose_best_deepseek_direction(danger)
			if best_dir != Vector2i.ZERO:
				facing_direction = best_dir
				if try_cast_ultimate():
					_path.clear()
					_decision_remaining = 0.0
					return true
		&"grok":
			var best_dir: Vector2i = _choose_best_grok_direction(danger)
			if best_dir != Vector2i.ZERO:
				facing_direction = best_dir
				if try_cast_ultimate():
					_path.clear()
					var new_danger: Dictionary = _tokens.get_danger_cells()
					if new_danger.has(grid_position):
						state = State.ESCAPE
						_path = _find_escape_path(new_danger)
					_decision_remaining = 0.0
					return true
		&"gpt":
			var has_line_target: bool = false
			for d: Vector2i in DIRECTIONS:
				if _has_enemy_in_laser_line(d, 11):
					has_line_target = true
					break
			var cross_crates: int = _count_cardinal_crates()
			if has_line_target or _has_nearby_opponent(8) or cross_crates >= 2:
				if try_cast_ultimate():
					return true
		&"chinatsu":
			var best_ch_dir: Vector2i = _choose_best_chinatsu_direction()
			var has_line_enemy: bool = best_ch_dir != Vector2i.ZERO and _has_enemy_in_laser_line(best_ch_dir, 14)
			var sonic_crates: int = _count_cardinal_crates()
			if danger.has(grid_position) or has_line_enemy or (best_ch_dir != Vector2i.ZERO and sonic_crates >= 2):
				if best_ch_dir != Vector2i.ZERO:
					facing_direction = best_ch_dir
					_update_animation(false)
				if try_cast_ultimate():
					return true
		&"doubao":
			var near_crates: int = _count_cardinal_crates()
			var near_foe: bool = _has_nearby_opponent(5)
			if near_foe or near_crates >= 2 or danger.has(grid_position):
				var best_db_dir: Vector2i = _choose_best_doubao_direction()
				if best_db_dir != Vector2i.ZERO:
					facing_direction = best_db_dir
				if try_cast_ultimate():
					_path.clear()
					var after_danger: Dictionary = _tokens.get_danger_cells()
					if after_danger.has(grid_position):
						state = State.ESCAPE
						_path = _find_escape_path(after_danger)
					_decision_remaining = 0.0
					return true
		_:
			if _has_nearby_opponent(8) and try_cast_ultimate():
				return true
	return false


func _choose_best_chinatsu_direction() -> Vector2i:
	if _board == null or _board.grid == null or _tokens == null:
		return Vector2i.ZERO
	var best_dir: Vector2i = Vector2i.ZERO
	var best_score: int = 0
	for dir: Vector2i in DIRECTIONS:
		var score: int = 0
		if _has_enemy_in_laser_line(dir, 14):
			score += 100
		var cursor: Vector2i = grid_position + dir
		var steps: int = 0
		while _board.grid.is_inside(cursor) and steps < 10:
			steps += 1
			var ctype: int = _board.grid.get_cell(cursor)
			if (
				ctype == Grid.CellType.HARD_WALL
				or ctype == Grid.CellType.STONE_BLOCK
				or _board.grid.is_gate_closed(cursor)
			):
				break
			if _tokens.has_token(cursor):
				score += 20
			if ctype == Grid.CellType.CRATE:
				score += 15
				break
			cursor += dir
		if score > best_score:
			best_score = score
			best_dir = dir
	return best_dir


func _choose_best_doubao_direction() -> Vector2i:
	if _board == null or _board.grid == null or _tokens == null:
		return Vector2i.ZERO
	var best_dir: Vector2i = Vector2i.ZERO
	var best_score: int = -999
	for dir: Vector2i in DIRECTIONS:
		var perp_a := Vector2i(-dir.y, dir.x)
		var perp_b := Vector2i(dir.y, -dir.x)
		var wedge: Array[Vector2i] = [grid_position + dir, grid_position + dir + perp_a, grid_position + dir + perp_b]
		var score: int = 0
		var valid_slots: int = 0
		for wc: Vector2i in wedge:
			if _board.grid.is_inside(wc) and _board.grid.is_walkable(wc) and not _tokens.has_token(wc):
				valid_slots += 1
				score += 8
				# 检查该方向前方的木箱与对手分布
				for step_d: Vector2i in DIRECTIONS:
					var adj: Vector2i = wc + step_d
					if _board.grid.is_inside(adj) and _board.grid.get_cell(adj) == Grid.CellType.CRATE:
						score += 10
		if valid_slots == 0:
			continue
		# 若身后格子通畅，说明放完前叉金弹后留有绝佳撤退空间！
		var rear: Vector2i = grid_position - dir
		if _board.grid.is_inside(rear) and _board.grid.is_walkable(rear) and not _tokens.has_token(rear):
			score += 14
		# 朝向最近的存活敌方加高权重，精准封杀
		for actor: Variant in _actors:
			if not is_instance_valid(actor) or actor == self:
				continue
			var opp := actor as Player
			if opp == null or not opp.alive or (co_op_ally_team and opp.co_op_ally_team):
				continue
			var delta_v: Vector2i = opp.grid_position - grid_position
			var dist: int = absi(delta_v.x) + absi(delta_v.y)
			if dist <= 6:
				var align: int = delta_v.x * dir.x + delta_v.y * dir.y
				if align > 0:
					score += (7 - dist) * 12
		if score > best_score:
			best_score = score
			best_dir = dir
	return best_dir


func _choose_best_deepseek_direction(danger: Dictionary) -> Vector2i:
	var in_danger: bool = danger.has(grid_position)
	var cur_enemy_dist: int = _nearest_opponent_distance(grid_position)
	var best_dir: Vector2i = Vector2i.ZERO
	var best_score: int = 0
	var zone_cells: Array[Vector2i] = []
	if _king_system != null and _king_system.is_active():
		zone_cells = _king_system.get_active_zone_cells()

	for dir: Vector2i in DIRECTIONS:
		var dest: Vector2i = grid_position
		var jumped_obstacle: bool = false
		for step: int in range(1, 4):
			var cand: Vector2i = grid_position + dir * step
			if _board.grid.is_inside(cand) and _board.grid.is_walkable(cand) and not _tokens.has_token(cand):
				dest = cand
			elif step < 3:
				jumped_obstacle = true
		if dest == grid_position or danger.has(dest) or _is_living_actor_at(dest):
			continue
		var score: int = 0
		if in_danger:
			score += 120
		var new_enemy_dist: int = _nearest_opponent_distance(dest)
		if cur_enemy_dist <= 10 and new_enemy_dist < cur_enemy_dist:
			score += (cur_enemy_dist - new_enemy_dist) * 18
		if jumped_obstacle and cur_enemy_dist <= 11:
			score += 24
		if not zone_cells.is_empty() and zone_cells.has(dest) and not zone_cells.has(grid_position):
			score += 45
		if _has_adjacent_crate(grid_position):
			score += 18
		if score > best_score:
			best_score = score
			best_dir = dir
	return best_dir if best_score >= 24 else Vector2i.ZERO


func _choose_best_grok_direction(danger: Dictionary) -> Vector2i:
	var best_dir: Vector2i = Vector2i.ZERO
	var best_score: int = 0
	var zone_cells: Array[Vector2i] = []
	if _king_system != null and _king_system.is_active():
		zone_cells = _king_system.get_active_zone_cells()

	for dir: Vector2i in DIRECTIONS:
		var spawn_cell: Vector2i = grid_position
		if _tokens.has_token(spawn_cell) or not _board.grid.is_walkable(spawn_cell):
			spawn_cell = grid_position + dir
			if not _board.grid.is_walkable(spawn_cell) or _tokens.has_token(spawn_cell):
				continue
		var slide_first: Vector2i = spawn_cell + dir
		var can_slide_away: bool = _board.grid.is_walkable(slide_first) and not _tokens.has_token(slide_first) and not _is_living_actor_at(slide_first)
		if not can_slide_away:
			# 无法向前滑出时，至少确保自身有安全逃生路才放巨弹。
			if _find_escape_path(_danger_with_candidate(danger)).is_empty():
				continue
		var score: int = 10 if can_slide_away else 0
		var crates_in_line: int = 0
		var enemy_in_line: bool = false
		var zone_in_line: bool = false
		var cursor: Vector2i = spawn_cell + dir
		for _step: int in range(1, 10):
			if not _board.grid.is_inside(cursor):
				break
			var ct: int = _board.grid.get_cell(cursor)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cursor):
				break
			if ct == Grid.CellType.CRATE:
				crates_in_line += 1
			if not zone_cells.is_empty() and zone_cells.has(cursor):
				zone_in_line = true
			for actor: Variant in _actors:
				if not is_instance_valid(actor) or actor == self:
					continue
				var opp := actor as Player
				if opp != null and opp.alive:
					var d_perp: int = absi(opp.grid_position.x - cursor.x) + absi(opp.grid_position.y - cursor.y)
					if d_perp <= 1:
						enemy_in_line = true
			cursor += dir
		if enemy_in_line:
			score += 70
		score += crates_in_line * 16
		if zone_in_line:
			score += 28
		if score > best_score:
			best_score = score
			best_dir = dir
	return best_dir if best_score >= 28 else Vector2i.ZERO


func _try_use_dash(danger: Dictionary) -> bool:
	if dash_cooldown_remaining > 0.0 or dash_remaining > 0.0 or _path.is_empty():
		return false
	if _board == null or _board.grid == null:
		return false
	var next_cell: Vector2i = _path[0]
	var dir: Vector2i = next_cell - grid_position
	if not DIRECTIONS.has(dir) or not _can_occupy(next_cell):
		return false
	# 1) 紧急避险冲刺：脚下即将引爆（≤ 0.95s）时立刻冲刺脱险并享受闪避无敌帧！
	if danger.has(grid_position) and float(danger[grid_position]) <= 0.95:
		if difficulty == &"easy" and _rng.randf() > 0.30:
			return false
		return try_dash(dir)
	# 2) 进攻/抢点/抢道具直线冲刺（普通与困难 AI）：前方连续 2 格安全直行时爆发加速！
	if difficulty != &"easy" and _path.size() >= 2 and (state == State.HUNT or state == State.COLLECT):
		var second_cell: Vector2i = _path[1]
		if (second_cell - next_cell) == dir and _can_enter(next_cell, danger) and _can_enter(second_cell, danger):
			return try_dash(dir)
	return false


func _has_nearby_token(max_manhattan: int) -> bool:
	if _tokens == null:
		return false
	for tok: Token in _tokens._tokens:
		if not is_instance_valid(tok) or tok.exploded:
			continue
		var d: int = absi(tok.cell.x - grid_position.x) + absi(tok.cell.y - grid_position.y)
		if d > 0 and d <= max_manhattan:
			return true
	return false


func _count_cardinal_crates() -> int:
	var count: int = 0
	for dir: Vector2i in DIRECTIONS:
		var cursor: Vector2i = grid_position + dir
		for _step: int in range(1, 9):
			if not _board.grid.is_inside(cursor):
				break
			var ct: int = _board.grid.get_cell(cursor)
			if ct == Grid.CellType.HARD_WALL or ct == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cursor):
				break
			if ct == Grid.CellType.CRATE:
				count += 1
				break
			cursor += dir
	return count


func _has_adjacent_crate(cell: Vector2i) -> bool:
	for dir: Vector2i in DIRECTIONS:
		if _board.grid.get_cell(cell + dir) == Grid.CellType.CRATE:
			return true
	return false


func _nearest_opponent_distance(from_cell: Vector2i) -> int:
	var best: int = 999
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opp := actor as Player
		if opp != null and opp.alive:
			var d: int = absi(opp.grid_position.x - from_cell.x) + absi(opp.grid_position.y - from_cell.y)
			if d < best:
				best = d
	return best


func _is_living_actor_at(cell: Vector2i) -> bool:
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opp := actor as Player
		if opp != null and opp.alive and opp.grid_position == cell:
			return true
	return false


func _try_kick_adjacent_bomb(_danger: Dictionary, defensive: bool) -> bool:
	if not can_kick or _bot_kick_cooldown > 0.0 or _board == null or _tokens == null:
		return false
	for direction: Vector2i in DIRECTIONS:
		var bomb_cell: Vector2i = grid_position + direction
		var token: Token = _tokens.get_token_at(bomb_cell)
		if token == null or token.exploded or token.is_sliding():
			continue
		var next_cell: Vector2i = bomb_cell + direction
		if not _board.grid.is_walkable(next_cell) or _tokens.has_token(next_cell):
			continue
		if not defensive:
			if not _has_enemy_in_slide_line(bomb_cell, direction):
				continue
			if difficulty == &"easy" and _rng.randf() > 0.4:
				continue
		facing_direction = direction
		if _tokens.try_kick_token(self, grid_position, direction):
			_bot_kick_cooldown = Constants.BOT_KICK_COOLDOWN_SECONDS
			return true
	return false


func _has_enemy_in_slide_line(from_cell: Vector2i, direction: Vector2i) -> bool:
	var cursor: Vector2i = from_cell + direction
	while _board.grid.is_inside(cursor):
		if not _board.grid.is_walkable(cursor) or _tokens.has_token(cursor):
			return false
		for actor: Variant in _actors:
			if not is_instance_valid(actor) or actor == self:
				continue
			var opponent := actor as Player
			if opponent != null and opponent.alive and opponent.grid_position == cursor:
				return true
		cursor += direction
	return false


func _choose_least_danger_step(danger: Dictionary) -> Array[Vector2i]:
	# 当周围全被缩圈预警/爆炸区覆盖而无绝对安全格时，主动朝向剩余时间更长且更靠近棋盘中心的可行走邻格撤离！
	var best_cell: Vector2i = Vector2i(-1, -1)
	var best_score: float = -INF
	var center: Vector2 = Vector2(_board.grid.size) * 0.5
	var cur_time: float = float(danger.get(grid_position, 0.0))
	for dir: Vector2i in DIRECTIONS:
		var cand: Vector2i = grid_position + dir
		if not _can_occupy(cand):
			continue
		var cand_time: float = float(danger.get(cand, 99.0))
		if cand_time < cur_time and cand_time < 0.35:
			continue
		var center_bonus: float = -Vector2(cand).distance_to(center) * 0.15
		var score: float = minf(cand_time, 10.0) * 3.0 + center_bonus
		if score > best_score:
			best_score = score
			best_cell = cand
	if best_cell.x >= 0:
		return [best_cell]
	return []


func _choose_wander(danger: Dictionary) -> void:
	state = State.WANDER
	_path.clear()
	var first_direction: int = _rng.randi_range(0, DIRECTIONS.size() - 1)
	for offset: int in range(DIRECTIONS.size()):
		var direction: Vector2i = DIRECTIONS[(first_direction + offset) % DIRECTIONS.size()]
		var candidate: Vector2i = grid_position + direction
		if _can_enter(candidate, danger):
			_path.append(candidate)
			return


func _try_place_token_with_escape(danger: Dictionary) -> bool:
	if _tokens.get_active_token_count(self) >= token_capacity:
		return false

	var simulated_danger: Dictionary = _danger_with_candidate(danger)
	var escape_path: Array[Vector2i] = _find_escape_path(simulated_danger)
	if escape_path.is_empty():
		return false
	if not _tokens.try_place_token(grid_position, self, blast_range, token_capacity):
		return false

	tokens_placed += 1
	state = State.ESCAPE
	_path = escape_path
	return true


func _danger_with_candidate(danger: Dictionary) -> Dictionary:
	var simulated: Dictionary = danger.duplicate()
	var candidate_fuse: float = Constants.TOKEN_FUSE_SECONDS
	if simulated.has(grid_position):
		candidate_fuse = minf(candidate_fuse, float(simulated[grid_position]))
	var arm_length: int = floori(float(blast_range - 1) / 2.0)

	# 预检查候选炸弹是否会被已有炸弹连锁提前引爆，并保留最短剩余引信时间。
	var candidate_cells: Array[Vector2i] = [grid_position]
	for direction: Vector2i in DIRECTIONS:
		for distance: int in range(1, arm_length + 1):
			var cell: Vector2i = grid_position + direction * distance
			var cell_type: int = _board.grid.get_cell(cell)
			if cell_type == Grid.CellType.HARD_WALL or cell_type == Grid.CellType.STONE_BLOCK or _board.grid.is_gate_closed(cell):
				break
			candidate_cells.append(cell)
			var existing_token: Token = _tokens.get_token_at(cell)
			if existing_token != null and not existing_token.exploded:
				candidate_fuse = minf(candidate_fuse, existing_token.fuse_remaining)
			if cell_type == Grid.CellType.CRATE:
				break

	for cell: Vector2i in candidate_cells:
		if not simulated.has(cell) or candidate_fuse < float(simulated[cell]):
			simulated[cell] = candidate_fuse
	return simulated


func _find_escape_path(danger: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var start: Vector2i = grid_position
	var frontier: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	var arrival_times: Dictionary = {start: 0.0}
	came_from[start] = start
	var head: int = 0
	var visits: int = 0
	var visit_limit: int = mini(MAX_BFS_VISITS, _board.grid.size.x * _board.grid.size.y)
	var step_time: float = float(Constants.TILE_SIZE) / get_current_speed()

	while head < frontier.size() and visits < visit_limit:
		var current: Vector2i = frontier[head]
		head += 1
		visits += 1
		for direction: Vector2i in DIRECTIONS:
			var next: Vector2i = current + direction
			if came_from.has(next) or not _can_occupy(next):
				continue
			var arrival_time: float = float(arrival_times[current]) + step_time
			if danger.has(next) and float(danger[next]) <= arrival_time + 0.15:
				continue
			came_from[next] = current
			arrival_times[next] = arrival_time
			frontier.append(next)
			if not danger.has(next):
				return _reconstruct_path(came_from, start, next)
	return result


func _make_crate_goals(danger: Dictionary) -> Dictionary:
	var goals: Dictionary = {}
	var max_reach: int = maxi(1, floori(float(blast_range - 1) / 2.0)) if difficulty == &"hard" else 1
	for y: int in range(_board.grid.size.y):
		for x: int in range(_board.grid.size.x):
			var crate_cell := Vector2i(x, y)
			if _board.grid.get_cell(crate_cell) != Grid.CellType.CRATE:
				continue
			for direction: Vector2i in DIRECTIONS:
				for dist: int in range(1, max_reach + 1):
					var goal: Vector2i = crate_cell + direction * dist
					if not _board.grid.is_walkable(goal):
						break
					if _can_enter(goal, danger):
						goals[goal] = true
	return goals


func _make_hunt_goals(danger: Dictionary) -> Dictionary:
	var goals: Dictionary = {}
	var max_reach: int = maxi(1, floori(float(blast_range - 1) / 2.0)) if difficulty == &"hard" else 1
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opponent := actor as Player
		if opponent == null or not opponent.alive:
			continue
		for direction: Vector2i in DIRECTIONS:
			for dist: int in range(1, max_reach + 1):
				var goal: Vector2i = opponent.grid_position + direction * dist
				if not _board.grid.is_walkable(goal):
					break
				if _can_enter(goal, danger):
					goals[goal] = true
	return goals


func _find_path(start: Vector2i, goals: Dictionary, danger: Dictionary) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if goals.has(start):
		return result

	var frontier: Array[Vector2i] = [start]
	var came_from: Dictionary = {}
	came_from[start] = start
	var head: int = 0
	var visits: int = 0
	var visit_limit: int = mini(MAX_BFS_VISITS, _board.grid.size.x * _board.grid.size.y)

	while head < frontier.size() and visits < visit_limit:
		var current: Vector2i = frontier[head]
		head += 1
		visits += 1
		for direction: Vector2i in DIRECTIONS:
			var next: Vector2i = current + direction
			if came_from.has(next) or not _can_enter(next, danger):
				continue
			came_from[next] = current
			frontier.append(next)
			if goals.has(next):
				return _reconstruct_path(came_from, start, next)
	return result


func _reconstruct_path(came_from: Dictionary, start: Vector2i, goal: Vector2i) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var current: Vector2i = goal
	while current != start:
		result.push_front(current)
		current = came_from[current]
	return result


func _can_enter(cell: Vector2i, danger: Dictionary) -> bool:
	return not danger.has(cell) and _can_occupy(cell)


func _can_occupy(cell: Vector2i) -> bool:
	if not _board.grid.is_walkable(cell) or _tokens.has_token(cell):
		return false
	if _sky_drop != null and _sky_drop.is_active() and _sky_drop.is_cell_void(cell):
		return false
	var gimmick_type: int = _board.grid.get_gimmick_type(cell)
	# 允许机器人正常踏上传送带与加速板，仅主动规避传送门避免往返循环。
	if gimmick_type == Grid.GimmickType.PORTAL:
		return false
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var other := actor as Player
		if other != null and other.alive and other.grid_position == cell:
			return false
	return true


func _path_is_invalid(danger: Dictionary) -> bool:
	if _path.is_empty():
		return false
	if state != State.ESCAPE and danger.has(grid_position):
		return true

	var first_offset: Vector2i = _path[0] - grid_position
	if absi(first_offset.x) + absi(first_offset.y) > 1:
		return true
	var step_time: float = float(Constants.TILE_SIZE) / get_current_speed()
	var arrival_time: float = 0.0
	for index: int in range(_path.size()):
		var cell: Vector2i = _path[index]
		if not _can_occupy(cell):
			return true
		arrival_time += step_time
		if danger.has(cell) and float(danger[cell]) <= arrival_time + 0.15:
			return true
		if index > 0:
			var offset: Vector2i = cell - _path[index - 1]
			if absi(offset.x) + absi(offset.y) != 1:
				return true
	return false


func _move_along_path(delta: float) -> void:
	var previous_position: Vector2 = global_position
	var remaining: float = delta

	if grid_step_active:
		var target_cell: Vector2i = step_target_cell
		remaining = _advance_grid_step(delta)
		if not grid_step_active:
			if grid_position != target_cell:
				# 步中被动态阻挡并退回起始格，放弃路径等待重新决策。
				_path.clear()
				_decision_remaining = 0.0
			else:
				if not _path.is_empty() and _path[0] == target_cell:
					_path.remove_at(0)
				# 每抵达一个格中心即检测技能（武器/遥控引爆/终极技/避险冲刺），绝不因走长路径错过施放时机！
				if _tokens != null:
					var mid_danger: Dictionary = _tokens.get_danger_cells()
					if _try_use_skills(mid_danger):
						mid_danger = _tokens.get_danger_cells()
					_try_use_dash(mid_danger)

	# 到达格中心后若仍有剩余帧时间，立即衔接下一相邻节点，避免格中心停顿帧。
	while not grid_step_active and remaining > 0.0:
		# 踩上传送带且下一步并非顺/逆带轴向（如横穿或停在带上）时，让传送带真实带动 AI 顺向滑行一格！
		_apply_conveyor_carry_if_needed()
		if _path.is_empty():
			break
		var offset: Vector2i = _path[0] - grid_position
		if absi(offset.x) + absi(offset.y) != 1:
			_path.clear()
			_decision_remaining = 0.0
			break
		facing_direction = offset
		if not _try_start_step(offset):
			_path.clear()
			_decision_remaining = 0.0
			break
		remaining = _advance_grid_step(remaining)
		if not grid_step_active and not _path.is_empty() and _path[0] == step_target_cell:
			_path.remove_at(0)

	if not grid_step_active:
		velocity = Vector2.ZERO

	var movement: Vector2 = global_position - previous_position
	total_distance += movement.length()
	if grid_step_active and not movement.is_zero_approx():
		_update_facing(movement)
	_update_animation(grid_step_active)


func _apply_conveyor_carry_if_needed() -> void:
	if _board == null or _board.grid == null:
		return
	# 仅当 AI 停留在传送带上无主动寻路目标时由传送带温和带动；
	# 有主动路径（如横穿或脱离传送带环）时不再劫持路径，防止被困在闭环传送带上。
	if not _path.is_empty():
		return
	if _board.grid.get_gimmick_type(grid_position) != Grid.GimmickType.CONVEYOR:
		return
	var belt_dir: Vector2i = _board.grid.get_gimmick(grid_position).get("direction", Vector2i.ZERO)
	if belt_dir == Vector2i.ZERO:
		return
	var carried_cell: Vector2i = grid_position + belt_dir
	if not _can_occupy(carried_cell):
		return
	if state == State.ESCAPE and _tokens != null and _tokens.get_danger_cells().has(carried_cell):
		return
	_path = [carried_cell]
	_decision_remaining = 0.0


func _has_nearby_opponent(max_manhattan: int) -> bool:
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opponent := actor as Player
		if opponent != null and opponent.alive:
			var d: int = absi(opponent.grid_position.x - grid_position.x) + absi(opponent.grid_position.y - grid_position.y)
			if d <= max_manhattan:
				return true
	return false


func _update_facing(movement: Vector2) -> void:
	if absf(movement.x) > absf(movement.y):
		facing_direction = Vector2i.RIGHT if movement.x > 0.0 else Vector2i.LEFT
	else:
		facing_direction = Vector2i.DOWN if movement.y > 0.0 else Vector2i.UP


func _decide_sky_drop(danger: Dictionary) -> void:
	if jump_active:
		return
	if state == State.ESCAPE and not _path.is_empty() and not _path_is_invalid(danger):
		return
	_path.clear()

	# 1) 评估当前立足点是否孤立/狭窄；若周围有跨空跳跃可达的更大稳固浮岛，立即按空格机制跃过空洞！
	var cur_solid_neighbors: int = _count_sky_solid_neighbors(grid_position, danger)
	if jump_cooldown_remaining <= 0.0 and cur_solid_neighbors <= 2:
		var best_jump_dir: Vector2i = Vector2i.ZERO
		var best_jump_score: int = cur_solid_neighbors
		for d: Vector2i in DIRECTIONS:
			if not _sky_drop.has_void_gap_ahead(grid_position, d):
				continue
			var land_cell: Vector2i = _sky_drop.find_jump_target(grid_position, d)
			if land_cell == Vector2i(-1, -1):
				continue
			var land_nb: int = _count_sky_solid_neighbors(land_cell, danger)
			if land_nb > best_jump_score or (cur_solid_neighbors == 0 and land_nb >= 0):
				best_jump_score = land_nb
				best_jump_dir = d
		if best_jump_dir != Vector2i.ZERO and try_sky_jump(best_jump_dir):
			state = State.ESCAPE
			return

	# 2) 已站在较宽阔浮板上：保留适度自然驻足，否则向更大、更少拥挤的稳固浮岛核心分散移动
	if cur_solid_neighbors >= 3 and _rng.randf() < (0.58 if difficulty == &"easy" else 0.38):
		state = State.IDLE
		return

	var occupied_cells: Dictionary = {}
	for other: Variant in _actors:
		if other is Player and is_instance_valid(other) and other != self and (other as Player).alive:
			occupied_cells[(other as Player).grid_position] = true

	var safe_hubs: Dictionary = {}
	var solid_cells: Array[Vector2i] = _sky_drop.get_solid_cells()
	var cx: int = _board.grid.size.x / 2
	var cy: int = _board.grid.size.y / 2
	for c: Vector2i in solid_cells:
		if not _can_enter(c, danger) or occupied_cells.has(c):
			continue
		var n_cnt: int = _count_sky_solid_neighbors(c, danger)
		if n_cnt >= 3 and (absi(c.x - cx) + absi(c.y - cy)) <= 9:
			safe_hubs[c] = true
	if safe_hubs.is_empty():
		for c: Vector2i in solid_cells:
			if _can_enter(c, danger) and _count_sky_solid_neighbors(c, danger) >= 2:
				safe_hubs[c] = true
	if not safe_hubs.is_empty():
		var hub_path: Array[Vector2i] = _find_path(grid_position, safe_hubs, danger)
		if not hub_path.is_empty():
			state = State.HUNT
			_path = hub_path
			return

	_choose_wander(danger)


func _count_sky_solid_neighbors(cell: Vector2i, danger: Dictionary) -> int:
	if _sky_drop == null:
		return 0
	var count: int = 0
	for d: Vector2i in DIRECTIONS:
		var nb: Vector2i = cell + d
		if _sky_drop.is_cell_safe(nb) and not danger.has(nb):
			count += 1
	return count



func get_llm_hud_label() -> String:
	if not llm_active:
		return ""
	var act_cn: String = ""
	match llm_last_action:
		&"hunt":
			act_cn = "追击"
		&"farm":
			act_cn = "发育"
		&"pickup":
			act_cn = "抢道具"
		&"evade":
			act_cn = "走位"
		&"boss_attack":
			act_cn = "集火Boss"
		&"rescue":
			act_cn = "救队友"
		&"capture_zone":
			act_cn = "抢王座"
		&"use_ultimate":
			act_cn = "开大"
		&"detonate_remote":
			act_cn = "遥控爆"
		_:
			act_cn = llm_status if not llm_status.is_empty() else "在线"
	if llm_status == "思考中":
		act_cn = "思考中"
	elif llm_status == "降级":
		act_cn = "回退AI"
	return "🧠 %s·%s" % [llm_model_label, act_cn]


func _tick_llm_brain(delta: float) -> void:
	if _llm_directive_ttl > 0.0:
		_llm_directive_ttl = maxf(_llm_directive_ttl - delta, 0.0)
	if _llm_bubble_cooldown > 0.0:
		_llm_bubble_cooldown = maxf(_llm_bubble_cooldown - delta, 0.0)
	if _llm_in_flight:
		return
	_llm_poll_cooldown = maxf(_llm_poll_cooldown - delta, 0.0)
	if _llm_poll_cooldown > 0.0:
		return
	var prompt: String = build_llm_state_prompt()
	var req_id: int = LlmBrain.request_tactical_decision(character_id, prompt, _on_llm_decision_received)
	if req_id > 0:
		_llm_request_id = req_id
		_llm_in_flight = true
		llm_status = "思考中"
		llm_calls_made += 1
		_llm_poll_cooldown = LlmBrain.request_interval
	else:
		_llm_poll_cooldown = 2.0


func _on_llm_decision_received(res: Dictionary) -> void:
	_llm_in_flight = false
	_llm_request_id = 0
	if not is_instance_valid(self) or not alive:
		return
	if bool(res.get("ok", false)):
		_llm_directive = res.duplicate(true)
		_llm_directive_ttl = maxf(LlmBrain.request_interval * 1.9, 4.2)
		llm_status = "在线"
		llm_last_action = res.get("action", &"hold") as StringName
		llm_last_thought = String(res.get("say", ""))
		if state != State.ESCAPE:
			_path.clear()
		_decision_remaining = 0.0
		if LlmBrain.show_thought_bubbles and not llm_last_thought.is_empty() and _llm_bubble_cooldown <= 0.0:
			_llm_bubble_cooldown = 2.8
			var bubble_offset: Vector2 = Vector2(0.0, 32.0) if grid_position.y <= 2 else Vector2(0.0, -36.0)
			Events.floating_text_requested.emit(
				global_position + bubble_offset,
				"🧠 " + llm_last_thought,
				Color(0.22, 0.72, 0.98)
			)
	else:
		llm_status = "降级"


func build_llm_state_prompt() -> String:
	var mode_str: String = String(Session.game_mode)
	var danger: Dictionary = _tokens.get_danger_cells() if _tokens != null else {}
	var weapons: Array[String] = []
	if laser_charges > 0:
		weapons.append("laser:%d" % laser_charges)
	if freeze_charges > 0:
		weapons.append("freeze:%d" % freeze_charges)
	if fireball_charges > 0:
		weapons.append("fireball:%d" % fireball_charges)
	if remote_charges > 0:
		weapons.append("remote:%d" % remote_charges)
	if can_kick:
		weapons.append("kick")
	if has_shield:
		weapons.append("shield")

	var kit_desc: String = ""
	match character_id:
		&"gpt":
			kit_desc = "range+1,ult:4way_fireballs"
		&"claude":
			kit_desc = "start_shield,ult:shield+cleanse+repel_bombs"
		&"grok":
			kit_desc = "kick_bombs,ult:kicked_mega_pierce_bomb"
		&"deepseek":
			kit_desc = "high_speed,ult:3tile_blink+short_bomb"
		&"doubao":
			kit_desc = "2bombs+1.7s_fast_fuse+chain+8%ult,ult:3_golden_cluster_bombs+invuln+speed"
		&"chinatsu":
			kit_desc = "2_fireballs+agile_speed,ult:piercing_sonic_laser+repel_bombs+speed"

	var lines: Array[String] = []
	lines.append("mode=%s" % mode_str)
	lines.append(
		"self=%s kit=[%s] pos=(%d,%d) hp=%d/%d cap=%d active_bombs=%d range=%d ult=%d%% in_danger=%s weapons=[%s]"
		% [
			String(character_id),
			kit_desc,
			grid_position.x,
			grid_position.y,
			health,
			max_health,
			token_capacity,
			_tokens.get_active_token_count(self) if _tokens != null else 0,
			blast_range,
			roundi(get_ultimate_ratio() * 100.0),
			str(danger.has(grid_position)),
			",".join(weapons),
		]
	)

	var others_desc: Array[String] = []
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var p := actor as Player
		if p == null:
			continue
		if sky_drop_mode and p.squad_index > 1 and not p.is_human_controlled:
			continue
		var dist: int = absi(p.grid_position.x - grid_position.x) + absi(p.grid_position.y - grid_position.y)
		var role_tag: String = "ally" if co_op_ally_team else ("ally" if (sky_drop_mode and p.character_id == character_id) else "foe")
		var extra: String = ""
		if _gold_rush != null:
			extra = " score=%d" % _gold_rush.get_score(p)
		elif _king_system != null:
			extra = " score=%d" % _king_system.get_score(p)
		var alive_s: String = "alive" if p.alive else "down"
		others_desc.append("%s(%s,%s,pos=%d,%d,hp=%d,d=%d%s)" % [String(p.character_id), role_tag, alive_s, p.grid_position.x, p.grid_position.y, p.health, dist, extra])
	if not others_desc.is_empty():
		lines.append("others: " + "; ".join(others_desc))

	if _boss_raid != null and _boss_raid.is_active():
		var downed_names: Array[String] = []
		for dh: Player in _boss_raid.get_downed_actors():
			downed_names.append(String(dh.character_id))
		lines.append(
			"boss=%s hp=%d/%d phase=%d center=(%d,%d) downed_allies=[%s]"
			% [
				String(_boss_raid.boss_id),
				_boss_raid.current_hp,
				_boss_raid.max_hp,
				_boss_raid.phase,
				_boss_raid.center_cell.x,
				_boss_raid.center_cell.y,
				",".join(downed_names),
			]
		)
	elif _king_system != null and _king_system.is_active():
		var zc_arr: Array[Vector2i] = _king_system.get_active_zone_cells()
		var z_mid: Vector2i = zc_arr[zc_arr.size() / 2] if not zc_arr.is_empty() else Vector2i(8, 7)
		lines.append("throne_center=(%d,%d) contested=%s in_zone=%s" % [z_mid.x, z_mid.y, str(_king_system.zone_contested), str(zc_arr.has(grid_position))])
	elif _sky_drop != null and _sky_drop.is_active():
		lines.append("sky_solid_tiles=%d next_drop=%.1fs solid_neighbors=%d" % [_sky_drop.get_solid_cells().size(), _sky_drop.next_wave_in, _count_sky_solid_neighbors(grid_position, danger)])

	if _pickups != null:
		var pk_cells: Array[Vector2i] = _pickups.get_pickup_cells()
		var pk_desc: Array[String] = []
		for pc: Vector2i in pk_cells:
			if pk_desc.size() >= 4:
				break
			pk_desc.append("(%d,%d)" % [pc.x, pc.y])
		if not pk_desc.is_empty():
			lines.append("pickups=" + ",".join(pk_desc))

	return "\n".join(lines)


func _apply_llm_directive(danger: Dictionary) -> bool:
	var action: StringName = _llm_directive.get("action", &"hold") as StringName
	var target_str: String = String(_llm_directive.get("target", "nearest"))
	var target_cell: Vector2i = _llm_directive.get("target_cell", Vector2i(-1, -1)) as Vector2i
	var want_bomb: bool = bool(_llm_directive.get("bomb", false))
	var want_dash: bool = bool(_llm_directive.get("dash", false))

	# 1) 60Hz 保命反射层：身处即刻引爆危险区时优先避险（仅允许 Claude/DeepSeek/豆包 防御型大招脱险）
	if danger.has(grid_position):
		if action == &"use_ultimate" and is_ultimate_ready() and (character_id == &"claude" or character_id == &"deepseek" or character_id == &"doubao" or character_id == &"chinatsu"):
			if _try_use_ultimate(danger):
				llm_directives_applied += 1
				_llm_directive["action"] = &"evade"
				return true
		return false

	# 2) 落板求生：如大模型指定走位或目标安全格，优先向稳固浮岛靠拢
	if _sky_drop != null and _sky_drop.is_active():
		if target_cell != Vector2i(-1, -1) and _can_enter(target_cell, danger):
			var sd_path: Array[Vector2i] = _find_path(grid_position, {target_cell: true}, danger)
			if not sd_path.is_empty():
				state = State.HUNT
				_path = sd_path
				llm_directives_applied += 1
				return true
		return false

	# 3) 响应真实大模型主动技能指令：开大 / 遥控引爆
	if action == &"use_ultimate" and is_ultimate_ready():
		if _boss_raid != null and _boss_raid.is_active():
			var b_dir: Vector2i = _find_line_direction_to_boss()
			if b_dir != Vector2i.ZERO:
				facing_direction = b_dir
		if try_cast_ultimate():
			llm_directives_applied += 1
			_llm_directive["action"] = &"boss_attack" if (_boss_raid != null and _boss_raid.is_active()) else &"hunt"
			return true

	if action == &"detonate_remote" and remote_charges > 0 and _tokens.get_active_token_count(self) > 0:
		if _try_use_remote_detonator():
			llm_directives_applied += 1
			_llm_directive["action"] = &"hunt"
			return true

	# 4) Boss 合作突袭专属指令（救队友 / 集火 Boss）
	if _boss_raid != null and _boss_raid.is_active():
		if action == &"rescue":
			var downed_list: Array[Player] = _boss_raid.get_downed_actors()
			if not downed_list.is_empty():
				var chosen_down: Player = downed_list[0]
				for dh: Player in downed_list:
					if String(dh.character_id) == target_str:
						chosen_down = dh
						break
				var d_cell: Vector2i = _board.global_to_grid(chosen_down.global_position)
				var r_goals: Dictionary = {}
				if _can_enter(d_cell, danger):
					r_goals[d_cell] = true
				for dir: Vector2i in DIRECTIONS:
					if _can_enter(d_cell + dir, danger):
						r_goals[d_cell + dir] = true
				var r_path: Array[Vector2i] = _find_path(grid_position, r_goals, danger)
				if not r_path.is_empty():
					state = State.COLLECT
					_path = r_path
					llm_directives_applied += 1
					if want_dash:
						_try_llm_dash_along_path(danger)
					return true
		if action == &"boss_attack" or action == &"hunt":
			var b_dir: Vector2i = _find_line_direction_to_boss()
			if b_dir != Vector2i.ZERO:
				facing_direction = b_dir
				if _laser_cooldown_remaining <= 0.0:
					if laser_charges > 0 and _tokens.fire_laser(self, grid_position, b_dir):
						laser_charges -= 1
						_laser_cooldown_remaining = Constants.LASER_COOLDOWN_SECONDS
						llm_directives_applied += 1
						return true
					if freeze_charges > 0 and _tokens.fire_freeze_ray(self, grid_position, b_dir):
						freeze_charges -= 1
						_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
						llm_directives_applied += 1
						return true
					if fireball_charges > 0 and _tokens.fire_fireball_spread(self, global_position, b_dir):
						fireball_charges -= 1
						_laser_cooldown_remaining = Constants.WEAPON_COOLDOWN_SECONDS
						llm_directives_applied += 1
						return true
			var boss_goals: Dictionary = {}
			var arm_reach: int = maxi(1, floori(float(blast_range - 1) / 2.0))
			for bc: Vector2i in _boss_raid.get_boss_cells():
				for dir: Vector2i in DIRECTIONS:
					for dist: int in range(1, arm_reach + 1):
						var cand: Vector2i = bc + dir * dist
						if not _board.grid.is_walkable(cand):
							break
						if _can_enter(cand, danger):
							boss_goals[cand] = true
			if boss_goals.has(grid_position):
				if _try_place_token_with_escape(danger):
					llm_directives_applied += 1
					return true
			var b_path: Array[Vector2i] = _find_path(grid_position, boss_goals, danger)
			if not b_path.is_empty():
				state = State.HUNT
				_path = b_path
				llm_directives_applied += 1
				if want_dash:
					_try_llm_dash_along_path(danger)
				return true

	# 5) 常规 & 限时模式战术指令执行
	match action:
		&"capture_zone":
			if _king_system != null and _king_system.is_active():
				var z_cells: Array[Vector2i] = _king_system.get_active_zone_cells()
				if z_cells.has(grid_position):
					if want_bomb and _king_system.zone_contested:
						_try_place_token_with_escape(danger)
					state = State.IDLE
					llm_directives_applied += 1
					return true
				var z_goals: Dictionary = {}
				for zc: Vector2i in z_cells:
					if _can_enter(zc, danger):
						z_goals[zc] = true
				var z_path: Array[Vector2i] = _find_path(grid_position, z_goals, danger)
				if not z_path.is_empty():
					state = State.HUNT
					_path = z_path
					llm_directives_applied += 1
					if want_dash:
						_try_llm_dash_along_path(danger)
					return true
		&"hunt":
			if _try_fire_laser_at_enemy():
				llm_directives_applied += 1
				return true
			var target_actor: Player = _find_target_actor_by_name(target_str)
			var h_goals: Dictionary = (
				_make_specific_hunt_goals(target_actor, danger)
				if target_actor != null
				else _make_hunt_goals(danger)
			)
			if h_goals.has(grid_position):
				if _try_place_token_with_escape(danger):
					llm_directives_applied += 1
					return true
			var h_path: Array[Vector2i] = _find_path(grid_position, h_goals, danger)
			if not h_path.is_empty():
				state = State.HUNT
				_path = h_path
				llm_directives_applied += 1
				if want_dash:
					_try_llm_dash_along_path(danger)
				return true
			# 若目标被木箱阻隔无法直达，主动向目标方向开路炸箱！
			var breach_goals: Dictionary = _make_crate_goals(danger)
			if breach_goals.has(grid_position):
				if _try_place_token_with_escape(danger):
					llm_directives_applied += 1
					return true
			var breach_path: Array[Vector2i] = _find_path(grid_position, breach_goals, danger)
			if not breach_path.is_empty():
				state = State.CLEAR_CRATE
				_path = breach_path
				llm_directives_applied += 1
				return true
			# 若当前炸弹上限已满且正在等待炸箱开路，朝目标方向移动到最近的安全推进格或原地待机伏击
			var ref_pos: Vector2i = target_actor.grid_position if target_actor != null else Vector2i(8, 7)
			var advance_cell: Vector2i = _find_closest_safe_cell_toward(ref_pos, danger)
			if advance_cell != Vector2i(-1, -1) and advance_cell != grid_position:
				var adv_path: Array[Vector2i] = _find_path(grid_position, {advance_cell: true}, danger)
				if not adv_path.is_empty():
					state = State.HUNT
					_path = adv_path
					llm_directives_applied += 1
					if want_dash:
						_try_llm_dash_along_path(danger)
					return true
			if breach_goals.has(grid_position):
				state = State.HUNT
				_path.clear()
				llm_directives_applied += 1
				return true
		&"pickup":
			var p_goals: Dictionary = {}
			if _gold_rush != null and _gold_rush.is_active():
				for c: Vector2i in _gold_rush.get_coin_cells():
					if _can_enter(c, danger):
						p_goals[c] = true
			if _pickups != null:
				for pc: Vector2i in _pickups.get_pickup_cells():
					if _pickups.can_actor_collect_cell(self, pc) and _can_enter(pc, danger):
						p_goals[pc] = true
			if not p_goals.is_empty():
				var p_path: Array[Vector2i] = _find_path(grid_position, p_goals, danger)
				if not p_path.is_empty():
					state = State.COLLECT
					_path = p_path
					llm_directives_applied += 1
					if want_dash:
						_try_llm_dash_along_path(danger)
					return true
		&"farm":
			var c_goals: Dictionary = _make_crate_goals(danger)
			if c_goals.has(grid_position):
				if _try_place_token_with_escape(danger):
					llm_directives_applied += 1
					return true
			var c_path: Array[Vector2i] = _find_path(grid_position, c_goals, danger)
			if not c_path.is_empty():
				state = State.CLEAR_CRATE
				_path = c_path
				llm_directives_applied += 1
				return true
		&"evade":
			if target_cell != Vector2i(-1, -1) and _can_enter(target_cell, danger):
				var ev_path: Array[Vector2i] = _find_path(grid_position, {target_cell: true}, danger)
				if not ev_path.is_empty():
					state = State.ESCAPE
					_path = ev_path
					llm_directives_applied += 1
					if want_dash:
						_try_llm_dash_along_path(danger)
					return true
			var best_step: Vector2i = Vector2i(-1, -1)
			var best_dist: int = _nearest_opponent_distance(grid_position)
			for dir: Vector2i in DIRECTIONS:
				var cand: Vector2i = grid_position + dir
				if _can_enter(cand, danger):
					var nd: int = _nearest_opponent_distance(cand)
					if nd >= best_dist:
						best_dist = nd
						best_step = cand
			if best_step != Vector2i(-1, -1):
				state = State.ESCAPE
				_path = [best_step]
				llm_directives_applied += 1
				if want_dash:
					_try_llm_dash_along_path(danger)
				return true
		&"hold":
			if want_bomb and _tokens.get_active_token_count(self) < token_capacity:
				if _try_place_token_with_escape(danger):
					llm_directives_applied += 1
					return true
			state = State.IDLE
			_path.clear()
			llm_directives_applied += 1
			return true

	return false


func _try_llm_dash_along_path(danger: Dictionary) -> void:
	if dash_cooldown_remaining > 0.0 or dash_remaining > 0.0 or _path.is_empty():
		return
	var next_c: Vector2i = _path[0]
	var dir: Vector2i = next_c - grid_position
	if DIRECTIONS.has(dir) and _can_enter(next_c, danger):
		try_dash(dir)


func _find_target_actor_by_name(target_str: String) -> Player:
	if target_str.is_empty() or target_str == "nearest" or target_str == "boss":
		return null
	for actor: Variant in _actors:
		if not is_instance_valid(actor) or actor == self:
			continue
		var opp := actor as Player
		if opp != null and opp.alive and String(opp.character_id).to_lower() == target_str:
			return opp
	return null


func _make_specific_hunt_goals(target_actor: Player, danger: Dictionary) -> Dictionary:
	var goals: Dictionary = {}
	if target_actor == null or not is_instance_valid(target_actor) or not target_actor.alive:
		return goals
	var max_reach: int = maxi(1, floori(float(blast_range - 1) / 2.0))
	for direction: Vector2i in DIRECTIONS:
		for dist: int in range(1, max_reach + 1):
			var goal: Vector2i = target_actor.grid_position + direction * dist
			if not _board.grid.is_walkable(goal):
				break
			if _can_enter(goal, danger):
				goals[goal] = true
	return goals


func _find_closest_safe_cell_toward(target_pos: Vector2i, danger: Dictionary) -> Vector2i:
	var best_cell: Vector2i = grid_position
	var best_dist: int = absi(grid_position.x - target_pos.x) + absi(grid_position.y - target_pos.y)
	var frontier: Array[Vector2i] = [grid_position]
	var visited: Dictionary = {grid_position: true}
	var head: int = 0
	var visits: int = 0
	while head < frontier.size() and visits < 64:
		var cur: Vector2i = frontier[head]
		head += 1
		visits += 1
		for dir: Vector2i in DIRECTIONS:
			var nxt: Vector2i = cur + dir
			if visited.has(nxt) or not _can_enter(nxt, danger):
				continue
			visited[nxt] = true
			frontier.append(nxt)
			var d: int = absi(nxt.x - target_pos.x) + absi(nxt.y - target_pos.y)
			if d < best_dist:
				best_dist = d
				best_cell = nxt
	return best_cell
