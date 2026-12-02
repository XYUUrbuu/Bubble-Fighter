class_name BossRaidSystem
extends Node2D

signal boss_defeated(mvp_actor: Player)
signal all_heroes_down
signal boss_phase_changed(new_phase: int, banner_text: String)
signal boss_damaged(amount: int, current_hp: int, max_hp: int)

const TEX_BEHEMOTH: Texture2D = preload("res://art/bosses/boss_compute_behemoth.png")
const TEX_SNOWMAN_KING: Texture2D = preload("res://art/bosses/boss_snowman_king.png")
const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

enum BossState { IDLE, TELEGRAPH, EXECUTING, STAGGERED, DEFEATED }

const PATTERN_BARRAGE: StringName = &"barrage"
const PATTERN_LASER: StringName = &"laser_sweep"
const PATTERN_METEOR: StringName = &"meteor_volley"
const PATTERN_NOVA: StringName = &"nova_ring"
const PATTERN_SNIPE: StringName = &"aimed_snipe"
const PHASE1_CYCLE: Array[StringName] = [PATTERN_BARRAGE, PATTERN_LASER, PATTERN_METEOR, PATTERN_NOVA]
const PHASE2_CYCLE: Array[StringName] = [PATTERN_BARRAGE, PATTERN_LASER, PATTERN_SNIPE, PATTERN_METEOR, PATTERN_NOVA]
const PHASE3_CYCLE: Array[StringName] = [PATTERN_BARRAGE, PATTERN_SNIPE, PATTERN_LASER, PATTERN_NOVA, PATTERN_METEOR]

var boss_id: StringName = &"compute_behemoth"
var boss_name: String = "失控算力巨兽 · 过载机甲"
var max_hp: int = Constants.BOSS_RAID_MAX_HP
var current_hp: int = Constants.BOSS_RAID_MAX_HP
var phase: int = 1
var boss_state: int = BossState.IDLE
var center_cell: Vector2i = Vector2i(8, 7)
var boss_cells: Array[Vector2i] = []
var perimeter_cells: Array[Vector2i] = []
var outer_ring_cells: Array[Vector2i] = []
var damage_by_actor: Dictionary = {}
var rescues_by_actor: Dictionary = {}
var total_attacks_launched: int = 0
var total_rescues: int = 0

var _board: Board = null
var _tokens: TokenSystem = null
var _pickups: PickupSystem = null
var _actors: Array[Player] = []
var _boss_texture: Texture2D = TEX_BEHEMOTH
var _primary_color: Color = Color(0.96, 0.42, 0.24, 1.0)
var _secondary_color: Color = Color(0.28, 0.84, 0.96, 1.0)
var _active: bool = false
var _elapsed: float = 0.0
var _attack_cooldown: float = 1.5
var _pattern_cursor: int = 0
var _active_pattern: StringName = &""
var _state_timer: float = 0.0
var _hit_flash_remaining: float = 0.0
var _stagger_remaining: float = 0.0
var _stagger_immunity_remaining: float = 0.0
var _phase_armor_remaining: float = 0.0
var _freeze_slow_remaining: float = 0.0
var _defeat_anim_elapsed: float = 0.0
var _supply_timer: float = 9.0
var _pending_subwaves: int = 0
var _subwave_timer: float = 0.0
var _subwave_interval: float = 0.30
var _subwave_index: int = 0
var _nova_outer_armed: bool = false
var _nova_outer_fired: bool = false
var _rng := RandomNumberGenerator.new()

# 实时预警与攻击实体数据
var _laser_cells: Array[Vector2i] = []
var _laser_lanes: Array[Dictionary] = []
var _meteor_cells: Array[Vector2i] = []
var _nova_cells: Array[Vector2i] = []
var _nova_outer_cells: Array[Vector2i] = []
var _snipe_lines: Array[Dictionary] = []
var _barrage_orbs: Array[Dictionary] = []
var _impact_bursts: Array[Dictionary] = []
var _downed_heroes: Dictionary = {} # Player -> {"timer": float, "pos": Vector2}
var _all_down_emitted: bool = false
var _boss_defeated_emitted: bool = false
var _overlay_fx: Node2D = null


func _ready() -> void:
	z_index = 11
	_rng.randomize()
	_overlay_fx = Node2D.new()
	_overlay_fx.name = "BossOverlayFx"
	_overlay_fx.z_as_relative = false
	_overlay_fx.z_index = 24
	_overlay_fx.draw.connect(_draw_overlay_fx)
	add_child(_overlay_fx)


func setup(board: Board, tokens: TokenSystem, pickups: PickupSystem, actors: Array[Player]) -> void:
	_board = board
	_tokens = tokens
	_pickups = pickups
	_actors = actors
	_active = _board != null and _board.grid != null
	if not _active:
		return

	if _board.map_id == &"christmas_town":
		boss_id = &"snowman_king"
		boss_name = "愤怒雪人王 · 霜冠暴君"
		_boss_texture = TEX_SNOWMAN_KING
		_primary_color = Color(0.26, 0.72, 0.98, 1.0)
		_secondary_color = Color(0.96, 0.34, 0.36, 1.0)
	else:
		boss_id = &"compute_behemoth"
		boss_name = "失控算力巨兽 · 过载机甲"
		_boss_texture = TEX_BEHEMOTH
		_primary_color = Color(0.96, 0.44, 0.22, 1.0)
		_secondary_color = Color(0.28, 0.84, 0.96, 1.0)

	var squad_count: int = clampi(_actors.size(), 1, 4)
	max_hp = maxi(
		Constants.BOSS_RAID_MAX_HP - (4 - squad_count) * Constants.BOSS_RAID_HP_PER_MISSING_HERO,
		3200
	)
	current_hp = max_hp
	phase = 1
	boss_state = BossState.IDLE
	_attack_cooldown = 1.5
	_pattern_cursor = 0
	_active_pattern = &""
	_state_timer = 0.0
	_hit_flash_remaining = 0.0
	_stagger_remaining = 0.0
	_stagger_immunity_remaining = 0.0
	_phase_armor_remaining = 0.0
	_freeze_slow_remaining = 0.0
	_defeat_anim_elapsed = 0.0
	_supply_timer = 9.0
	_pending_subwaves = 0
	_subwave_timer = 0.0
	_subwave_interval = 0.30
	_subwave_index = 0
	_nova_outer_armed = false
	_nova_outer_fired = false
	_laser_cells.clear()
	_laser_lanes.clear()
	_meteor_cells.clear()
	_nova_cells.clear()
	_nova_outer_cells.clear()
	_snipe_lines.clear()
	_barrage_orbs.clear()
	_impact_bursts.clear()
	_downed_heroes.clear()
	_all_down_emitted = false
	_boss_defeated_emitted = false
	damage_by_actor.clear()
	rescues_by_actor.clear()

	for actor: Player in _actors:
		damage_by_actor[actor] = 0
		rescues_by_actor[actor] = 0

	center_cell = Vector2i(_board.grid.size.x / 2, _board.grid.size.y / 2)
	_setup_boss_cells()
	queue_redraw()
	if _overlay_fx != null:
		_overlay_fx.queue_redraw()


func _setup_boss_cells() -> void:
	boss_cells.clear()
	perimeter_cells.clear()
	outer_ring_cells.clear()
	if _board == null or _board.grid == null:
		return
	var half: int = Constants.CENTER_LANDMARK_HALF_SIZE
	for dy: int in range(-half, half + 1):
		for dx: int in range(-half, half + 1):
			var c: Vector2i = center_cell + Vector2i(dx, dy)
			boss_cells.append(c)
			_board.grid.landmark_cells[c] = true
			_board.grid.clear_gimmick(c)
			_board.grid.set_cell(c, Grid.CellType.HARD_WALL)
	# 清理 Boss 周围 5x5 环绕战区确保畅通攻击站位
	var ring: int = half + 1
	for dy: int in range(-ring, ring + 1):
		for dx: int in range(-ring, ring + 1):
			if absi(dx) <= half and absi(dy) <= half:
				continue
			var p: Vector2i = center_cell + Vector2i(dx, dy)
			if _board.grid.is_inside(p):
				if _board.grid.get_cell(p) != Grid.CellType.FLOOR:
					_board.grid.set_cell(p, Grid.CellType.FLOOR)
				perimeter_cells.append(p)
	# 记录 7x7 外环格供二/三阶段双环震荡波扩张使用
	var outer: int = ring + 1
	for dy: int in range(-outer, outer + 1):
		for dx: int in range(-outer, outer + 1):
			if absi(dx) <= ring and absi(dy) <= ring:
				continue
			var op: Vector2i = center_cell + Vector2i(dx, dy)
			if _board.grid.is_inside(op):
				outer_ring_cells.append(op)
	_board.sync_grid()


func is_active() -> bool:
	return _active


func is_boss_cell(cell: Vector2i) -> bool:
	return _active and boss_cells.has(cell)


func get_boss_cells() -> Array[Vector2i]:
	return boss_cells


func get_perimeter_cells() -> Array[Vector2i]:
	return perimeter_cells


func get_boss_world_center() -> Vector2:
	if _board == null:
		return Vector2.ZERO
	return _board.grid_to_global(center_cell)


func get_hp_ratio() -> float:
	return clampf(float(current_hp) / maxf(float(max_hp), 1.0), 0.0, 1.0)


func get_phase_label() -> String:
	match phase:
		1:
			return "第一阶段"
		2:
			return "第二阶段 · 狂暴"
		_:
			return "第三阶段 · 终极过载"


func get_damage_for(actor: Player) -> int:
	return int(damage_by_actor.get(actor, 0))


func get_rescues_for(actor: Player) -> int:
	return int(rescues_by_actor.get(actor, 0))


func get_ranked_heroes() -> Array[Player]:
	var ranked: Array[Player] = _actors.duplicate()
	ranked.sort_custom(func(a: Player, b: Player) -> bool:
		var da: int = get_damage_for(a)
		var db: int = get_damage_for(b)
		if da != db:
			return da > db
		return get_rescues_for(a) > get_rescues_for(b)
	)
	return ranked


func is_actor_downed(actor: Player) -> bool:
	return _downed_heroes.has(actor)


func get_downed_actors() -> Array[Player]:
	var out: Array[Player] = []
	for key: Variant in _downed_heroes.keys():
		var p: Player = key as Player
		if p != null and is_instance_valid(p):
			out.append(p)
	return out


func get_downed_remaining(actor: Player) -> float:
	var rec: Dictionary = _downed_heroes.get(actor, {}) as Dictionary
	return float(rec.get("timer", 0.0))


func get_living_hero_count() -> int:
	var count: int = 0
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and not _downed_heroes.has(actor):
			count += 1
	return count


func handle_hero_downed(actor: Player) -> void:
	if not _active or actor == null or _boss_defeated_emitted:
		return
	if _downed_heroes.has(actor):
		return
	_downed_heroes[actor] = {
		"timer": Constants.BOSS_RAID_AUTO_REVIVE_SECONDS,
		"pos": actor.global_position,
	}
	Events.floating_text_requested.emit(
		actor.global_position + Vector2(0.0, -24.0),
		"倒地！队友靠近可瞬救",
		Color(1.0, 0.62, 0.34)
	)
	if get_living_hero_count() <= 0 and not _all_down_emitted:
		_all_down_emitted = true
		all_heroes_down.emit()


func apply_explosion_hit(
	attacker: Node2D,
	is_mega: bool,
	was_kicked: bool = false,
	hit_pos: Vector2 = Vector2.ZERO,
	is_doubao_cluster: bool = false
) -> int:
	if not _active or boss_state == BossState.DEFEATED:
		return 0
	var dmg: int = Constants.BOSS_RAID_MEGA_BOMB_DAMAGE if is_mega else (
		Constants.BOSS_RAID_KICK_BOMB_DAMAGE if was_kicked else (
			Constants.BOSS_RAID_DOUBAO_CLUSTER_DAMAGE if is_doubao_cluster else Constants.BOSS_RAID_BOMB_DAMAGE
		)
	)
	var label: String = (
		"巨弹破甲 -%d!" % dmg
		if is_mega
		else (
			"踢弹暴击 -%d!" % dmg
			if was_kicked
			else ("元气连爆 -%d!" % dmg if is_doubao_cluster else "-%d" % dmg)
		)
	)
	return apply_damage(dmg, attacker, label, is_mega, false, hit_pos)


func apply_weapon_hit(attacker: Node2D, weapon_kind: StringName, hit_pos: Vector2 = Vector2.ZERO) -> int:
	if not _active or boss_state == BossState.DEFEATED:
		return 0
	match weapon_kind:
		&"laser":
			return apply_damage(Constants.BOSS_RAID_LASER_DAMAGE, attacker, "激光贯通 -%d!" % Constants.BOSS_RAID_LASER_DAMAGE, false, false, hit_pos)
		&"fireball":
			return apply_damage(Constants.BOSS_RAID_FIREBALL_DAMAGE, attacker, "炎爆 -%d" % Constants.BOSS_RAID_FIREBALL_DAMAGE, false, false, hit_pos)
		&"freeze":
			return apply_damage(Constants.BOSS_RAID_FREEZE_DAMAGE, attacker, "霜冻缓速 -%d!" % Constants.BOSS_RAID_FREEZE_DAMAGE, false, true, hit_pos)
	return 0


func apply_damage(
	amount: int,
	attacker: Node2D = null,
	label: String = "",
	stagger: bool = false,
	slow_freeze: bool = false,
	hit_pos: Vector2 = Vector2.ZERO
) -> int:
	if not _active or boss_state == BossState.DEFEATED or amount <= 0:
		return 0
	var effective_amount: int = amount
	if _phase_armor_remaining > 0.0:
		effective_amount = maxi(roundi(float(amount) * 0.5), 1)
	var applied: int = mini(effective_amount, current_hp)
	current_hp = maxi(current_hp - applied, 0)
	_hit_flash_remaining = 0.16
	if attacker is Player:
		var hero: Player = attacker as Player
		damage_by_actor[hero] = int(damage_by_actor.get(hero, 0)) + applied
		hero.add_ultimate_charge(clampf(float(applied) * 0.045, 4.0, 14.0))
	if slow_freeze:
		_freeze_slow_remaining = maxf(_freeze_slow_remaining, Constants.BOSS_RAID_FREEZE_SLOW_SECONDS)
	var did_stagger: bool = false
	if stagger and current_hp > 0:
		if _stagger_immunity_remaining <= 0.0:
			did_stagger = true
			_stagger_remaining = maxf(_stagger_remaining, Constants.BOSS_RAID_STAGGER_SECONDS)
			_stagger_immunity_remaining = Constants.BOSS_RAID_STAGGER_IMMUNITY_SECONDS
			boss_state = BossState.STAGGERED
			_clear_active_telegraphs()
			Audio.play_sfx(&"fuse_merge")
		else:
			Events.floating_text_requested.emit(
				get_boss_world_center() + Vector2(0.0, -56.0),
				"霸体免疫眩晕!",
				Color(1.0, 0.72, 0.34)
			)

	var popup_pos: Vector2 = hit_pos if hit_pos != Vector2.ZERO else get_boss_world_center() + Vector2(_rng.randf_range(-28.0, 28.0), -42.0)
	var popup_text: String = label if not label.is_empty() else "-%d" % applied
	if _phase_armor_remaining > 0.0:
		popup_text = "减伤 -%d" % applied
	var popup_col: Color = Color(1.0, 0.88, 0.24) if (did_stagger or applied >= 180) else (Color(0.54, 0.92, 1.0) if slow_freeze else Color(1.0, 0.48, 0.34))
	Events.floating_text_requested.emit(popup_pos, popup_text, popup_col)
	_spawn_burst(popup_pos, popup_col, 34.0 if did_stagger else 22.0)
	boss_damaged.emit(applied, current_hp, max_hp)

	# 检查阶段切换：阶段突破瞬间释放全屏反击震荡弹环 + 震退近身炸弹 + 短暂霸体减伤！
	var ratio: float = get_hp_ratio()
	if current_hp > 0:
		if phase < 2 and ratio <= Constants.BOSS_RAID_PHASE2_RATIO:
			phase = 2
			_trigger_phase_break_burst(12, 225.0, 0.80)
			boss_phase_changed.emit(2, "⚠ %s 进入第二阶段 · 狂暴弹幕与狙击齐射！" % boss_name)
			Audio.play_sfx(&"last_30_warning")
			_spawn_burst(get_boss_world_center(), _primary_color, 112.0)
		if phase < 3 and ratio <= Constants.BOSS_RAID_PHASE3_RATIO:
			phase = 3
			_trigger_phase_break_burst(16, 255.0, 1.00)
			boss_phase_changed.emit(3, "🔥 %s 终极过载！全屏高频弹幕与激光矩阵！" % boss_name)
			Audio.play_sfx(&"last_30_warning")
			_spawn_burst(get_boss_world_center(), Color(1.0, 0.28, 0.22), 132.0)
	else:
		_trigger_boss_defeated()

	queue_redraw()
	if _overlay_fx != null:
		_overlay_fx.queue_redraw()
	return applied


func _trigger_phase_break_burst(orb_count: int, speed: float, armor_sec: float) -> void:
	_phase_armor_remaining = maxf(_phase_armor_remaining, armor_sec)
	if _tokens != null:
		_tokens.repel_nearby_tokens(self, center_cell, 3)
	var origin: Vector2 = get_boss_world_center()
	for i: int in range(orb_count):
		var ang: float = TAU * float(i) / float(orb_count)
		var dir := Vector2(cos(ang), sin(ang))
		_barrage_orbs.append({
			"pos": origin + dir * 46.0,
			"vel": dir * speed,
			"life": 0.0,
			"max_life": 3.4,
			"color": Color(1.0, 0.34, 0.26) if (i % 2 == 0) else Color(1.0, 0.84, 0.28),
		})
	if boss_state == BossState.IDLE:
		_attack_cooldown = minf(_attack_cooldown, 0.55)


func _clear_active_telegraphs() -> void:
	_laser_cells.clear()
	_laser_lanes.clear()
	_meteor_cells.clear()
	_nova_cells.clear()
	_nova_outer_cells.clear()
	_snipe_lines.clear()
	_pending_subwaves = 0
	_subwave_timer = 0.0
	_subwave_index = 0
	_nova_outer_armed = false
	_nova_outer_fired = false
	_active_pattern = &""


func _trigger_boss_defeated() -> void:
	if _boss_defeated_emitted:
		return
	_boss_defeated_emitted = true
	boss_state = BossState.DEFEATED
	_defeat_anim_elapsed = 0.0
	_clear_active_telegraphs()
	_barrage_orbs.clear()
	Audio.play_sfx(&"explosion")
	_spawn_burst(get_boss_world_center(), Color(1.0, 0.88, 0.26), 130.0)
	var ranked: Array[Player] = get_ranked_heroes()
	var mvp: Player = ranked[0] if not ranked.is_empty() else null
	boss_defeated.emit(mvp)


func trigger_attack_now(pattern: StringName = &"") -> bool:
	if not _active or boss_state == BossState.DEFEATED:
		return false
	var chosen: StringName = pattern
	if chosen == &"":
		var cycle: Array[StringName] = PHASE1_CYCLE
		if phase == 2:
			cycle = PHASE2_CYCLE
		elif phase >= 3:
			cycle = PHASE3_CYCLE
		chosen = cycle[_pattern_cursor % cycle.size()]
		_pattern_cursor += 1
	_start_pattern(chosen)
	return true


func get_danger_cells() -> Dictionary:
	var danger: Dictionary = {}
	if not _active or boss_state == BossState.DEFEATED:
		return danger
	var rem: float = maxf(_state_timer, 0.15)
	for c: Vector2i in _laser_cells:
		danger[c] = minf(float(danger.get(c, 99.0)), rem)
	for c: Vector2i in _meteor_cells:
		danger[c] = minf(float(danger.get(c, 99.0)), rem)
	for c: Vector2i in _nova_cells:
		danger[c] = minf(float(danger.get(c, 99.0)), rem)
	for c: Vector2i in _nova_outer_cells:
		danger[c] = minf(float(danger.get(c, 99.0)), rem + 0.30)
	if _board != null and _board.grid != null:
		for orb: Dictionary in _barrage_orbs:
			var pos: Vector2 = orb["pos"] as Vector2
			var vel: Vector2 = orb["vel"] as Vector2
			var c_now: Vector2i = _board.global_to_grid(pos)
			if _board.grid.is_inside(c_now):
				danger[c_now] = minf(float(danger.get(c_now, 99.0)), 0.22)
			var c_next: Vector2i = _board.global_to_grid(pos + vel * 0.24)
			if _board.grid.is_inside(c_next):
				danger[c_next] = minf(float(danger.get(c_next, 99.0)), 0.32)
	return danger


func get_active_barrage_count() -> int:
	return _barrage_orbs.size()


func _physics_process(delta: float) -> void:
	if not _active:
		return
	_elapsed += delta
	if _hit_flash_remaining > 0.0:
		_hit_flash_remaining = maxf(_hit_flash_remaining - delta, 0.0)
	if _freeze_slow_remaining > 0.0:
		_freeze_slow_remaining = maxf(_freeze_slow_remaining - delta, 0.0)
	if _stagger_immunity_remaining > 0.0:
		_stagger_immunity_remaining = maxf(_stagger_immunity_remaining - delta, 0.0)
	if _phase_armor_remaining > 0.0:
		_phase_armor_remaining = maxf(_phase_armor_remaining - delta, 0.0)

	_update_impact_bursts(delta)

	if boss_state == BossState.DEFEATED:
		_defeat_anim_elapsed += delta
		queue_redraw()
		if _overlay_fx != null:
			_overlay_fx.queue_redraw()
		return

	_update_barrage_orbs(delta)
	_update_downed_heroes(delta)
	_update_supply_drops(delta)

	var speed_scale: float = 0.62 if _freeze_slow_remaining > 0.0 else 1.0
	var boss_dt: float = delta * speed_scale

	match boss_state:
		BossState.STAGGERED:
			_stagger_remaining -= delta
			if _stagger_remaining <= 0.0:
				boss_state = BossState.IDLE
				_attack_cooldown = 0.85 if phase == 1 else (0.60 if phase == 2 else 0.45)
		BossState.IDLE:
			_attack_cooldown -= boss_dt
			if _attack_cooldown <= 0.0:
				trigger_attack_now()
		BossState.TELEGRAPH:
			_state_timer -= boss_dt
			if _active_pattern == PATTERN_SNIPE:
				_build_snipe_lines()
			if _state_timer <= 0.0:
				_execute_active_pattern()
		BossState.EXECUTING:
			_state_timer -= delta
			if _active_pattern == PATTERN_LASER:
				_damage_heroes_in_cells(_laser_cells)
			elif _active_pattern == PATTERN_BARRAGE and _pending_subwaves > 0:
				_subwave_timer -= boss_dt
				if _subwave_timer <= 0.0:
					_pending_subwaves -= 1
					_subwave_index += 1
					_subwave_timer = _subwave_interval
					_spawn_barrage_wave(_subwave_index)
					Audio.play_sfx(&"fireball")
			elif _active_pattern == PATTERN_SNIPE and _pending_subwaves > 0:
				_subwave_timer -= boss_dt
				if _subwave_timer <= 0.0:
					_pending_subwaves -= 1
					_subwave_index += 1
					_subwave_timer = _subwave_interval
					_spawn_snipe_fan(_subwave_index)
					Audio.play_sfx(&"fireball")
			elif _active_pattern == PATTERN_NOVA and _nova_outer_armed and not _nova_outer_fired:
				_subwave_timer -= boss_dt
				if _subwave_timer <= 0.0:
					_nova_outer_fired = true
					Audio.play_sfx(&"explosion")
					_damage_heroes_in_cells(_nova_outer_cells)
					_spawn_burst(get_boss_world_center(), _primary_color, 152.0)
			if _state_timer <= 0.0:
				_clear_active_telegraphs()
				boss_state = BossState.IDLE
				_attack_cooldown = 1.35 if phase == 1 else (0.90 if phase == 2 else 0.55)

	queue_redraw()
	if _overlay_fx != null:
		_overlay_fx.queue_redraw()


func _start_pattern(pattern: StringName) -> void:
	_clear_active_telegraphs()
	_active_pattern = pattern
	total_attacks_launched += 1

	match pattern:
		PATTERN_BARRAGE:
			boss_state = BossState.TELEGRAPH
			_state_timer = 0.55 if phase == 1 else (0.48 if phase == 2 else 0.42)
			Audio.play_sfx(&"gate_warning")
		PATTERN_LASER:
			boss_state = BossState.TELEGRAPH
			_state_timer = 1.08 if phase == 1 else (0.95 if phase == 2 else 0.85)
			_build_laser_lanes()
			Audio.play_sfx(&"gate_warning")
		PATTERN_METEOR:
			boss_state = BossState.TELEGRAPH
			_state_timer = 1.05 if phase == 1 else (0.92 if phase == 2 else 0.82)
			_build_meteor_targets()
			Audio.play_sfx(&"gate_warning")
		PATTERN_NOVA:
			boss_state = BossState.TELEGRAPH
			_state_timer = 0.98 if phase == 1 else (0.88 if phase == 2 else 0.78)
			_nova_cells = perimeter_cells.duplicate()
			if phase >= 2:
				_nova_outer_cells = outer_ring_cells.duplicate()
				_nova_outer_armed = true
			Audio.play_sfx(&"gate_warning")
		PATTERN_SNIPE:
			boss_state = BossState.TELEGRAPH
			_state_timer = 0.62 if phase <= 2 else 0.52
			_build_snipe_lines()
			_build_corner_hazard_meteors()
			Audio.play_sfx(&"gate_warning")
		_:
			boss_state = BossState.IDLE
			_attack_cooldown = 1.0


func _execute_active_pattern() -> void:
	match _active_pattern:
		PATTERN_BARRAGE:
			var total_waves: int = 2 if phase == 1 else (3 if phase == 2 else 4)
			_subwave_interval = 0.34 if phase == 1 else (0.28 if phase == 2 else 0.24)
			_subwave_index = 0
			_pending_subwaves = total_waves - 1
			_subwave_timer = _subwave_interval
			_spawn_barrage_wave(0)
			Audio.play_sfx(&"fireball")
			boss_state = BossState.EXECUTING
			_state_timer = float(total_waves - 1) * _subwave_interval + 0.32
		PATTERN_LASER:
			Audio.play_sfx(&"laser")
			_damage_heroes_in_cells(_laser_cells)
			boss_state = BossState.EXECUTING
			_state_timer = 0.48
		PATTERN_METEOR:
			Audio.play_sfx(&"explosion")
			_damage_heroes_in_cells(_meteor_cells)
			for mc: Vector2i in _meteor_cells:
				if _board != null:
					_spawn_burst(_board.grid_to_global(mc), _primary_color, 28.0)
				if _pickups != null and _board != null and _board.grid.is_walkable(mc) and not _pickups.has_pickup(mc):
					if _rng.randf() < 0.14:
						_pickups.spawn_airdrop_pickup(mc, _rng.randi_range(Pickup.Type.RANGE, Pickup.Type.REMOTE))
			if phase >= 2:
				_spawn_barrage_wave(0, 6 if phase == 2 else 8, 220.0 if phase == 2 else 245.0, false)
			boss_state = BossState.EXECUTING
			_state_timer = 0.32
		PATTERN_NOVA:
			Audio.play_sfx(&"explosion")
			_damage_heroes_in_cells(_nova_cells)
			_spawn_burst(get_boss_world_center(), _secondary_color, 120.0)
			# 震荡波把近身炸弹向外推开 2~3 格，并爆发尖刺弹环！
			if _tokens != null:
				_tokens.repel_nearby_tokens(self, center_cell, 3)
			_spawn_barrage_wave(0, 8 if phase == 1 else 12, 220.0 if phase == 1 else 248.0, false)
			boss_state = BossState.EXECUTING
			if _nova_outer_armed:
				_subwave_timer = 0.38
				_state_timer = 0.72
			else:
				_state_timer = 0.34
		PATTERN_SNIPE:
			Audio.play_sfx(&"fireball")
			_damage_heroes_in_cells(_meteor_cells)
			for mc: Vector2i in _meteor_cells:
				if _board != null:
					_spawn_burst(_board.grid_to_global(mc), _primary_color, 26.0)
			_subwave_interval = 0.36 if phase <= 2 else 0.30
			_subwave_index = 0
			_pending_subwaves = 1 if phase <= 2 else 2
			_subwave_timer = _subwave_interval
			_spawn_snipe_fan(0)
			_snipe_lines.clear()
			boss_state = BossState.EXECUTING
			_state_timer = float(_pending_subwaves) * _subwave_interval + 0.32


func _build_laser_lanes() -> void:
	_laser_cells.clear()
	_laser_lanes.clear()
	if _board == null or _board.grid == null:
		return
	var rows: Array[int] = [center_cell.y]
	var cols: Array[int] = [center_cell.x]
	# 锁定一名存活英雄所在行列，打破远离中轴的站桩安全区！
	var living: Array[Player] = _get_living_heroes()
	if not living.is_empty():
		var locked: Player = living[_pattern_cursor % living.size()]
		var lr: int = clampi(locked.grid_position.y, 1, _board.grid.size.y - 2)
		var lc: int = clampi(locked.grid_position.x, 1, _board.grid.size.x - 2)
		if not rows.has(lr):
			rows.append(lr)
		if not cols.has(lc):
			cols.append(lc)
	if phase >= 2:
		var alt_offset: int = 2 if (_pattern_cursor % 2 == 0) else 4
		for cand_r: int in [
			clampi(center_cell.y - alt_offset, 1, _board.grid.size.y - 2),
			clampi(center_cell.y + alt_offset, 1, _board.grid.size.y - 2),
		]:
			if not rows.has(cand_r):
				rows.append(cand_r)
	if phase >= 3:
		var col_off: int = 3 if (_pattern_cursor % 2 == 0) else 5
		for cand_c: int in [
			clampi(center_cell.x - col_off, 1, _board.grid.size.x - 2),
			clampi(center_cell.x + col_off, 1, _board.grid.size.x - 2),
		]:
			if not cols.has(cand_c):
				cols.append(cand_c)

	var seen: Dictionary = {}
	for r: int in rows:
		var p0: Vector2 = _board.grid_to_global(Vector2i(1, r))
		var p1: Vector2 = _board.grid_to_global(Vector2i(_board.grid.size.x - 2, r))
		_laser_lanes.append({"from": p0, "to": p1})
		for x: int in range(1, _board.grid.size.x - 1):
			var c := Vector2i(x, r)
			if not is_boss_cell(c) and not seen.has(c):
				seen[c] = true
				_laser_cells.append(c)
	for col: int in cols:
		var p0: Vector2 = _board.grid_to_global(Vector2i(col, 1))
		var p1: Vector2 = _board.grid_to_global(Vector2i(col, _board.grid.size.y - 2))
		_laser_lanes.append({"from": p0, "to": p1})
		for y: int in range(1, _board.grid.size.y - 1):
			var c := Vector2i(col, y)
			if not is_boss_cell(c) and not seen.has(c):
				seen[c] = true
				_laser_cells.append(c)


func _build_meteor_targets() -> void:
	_meteor_cells.clear()
	if _board == null or _board.grid == null:
		return
	var target_count: int = 7 if phase == 1 else (11 if phase == 2 else 16)
	var chosen: Dictionary = {}
	var dirs: Array[Vector2i] = [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
	# 锁定所有存活英雄脚下格 + 预判邻格，迫使大范围拉扯或冲刺！
	for actor: Player in _get_living_heroes():
		var gc: Vector2i = actor.grid_position
		if _board.grid.is_walkable(gc) and not is_boss_cell(gc) and not chosen.has(gc):
			chosen[gc] = true
			_meteor_cells.append(gc)
		var lead_cell: Vector2i = gc + actor.facing_direction
		if not _board.grid.is_walkable(lead_cell) or is_boss_cell(lead_cell) or chosen.has(lead_cell):
			lead_cell = gc + dirs[_rng.randi_range(0, dirs.size() - 1)]
		if _board.grid.is_walkable(lead_cell) and not is_boss_cell(lead_cell) and not chosen.has(lead_cell):
			chosen[lead_cell] = true
			_meteor_cells.append(lead_cell)
		if _meteor_cells.size() >= target_count:
			return
	var candidates: Array[Vector2i] = []
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var c := Vector2i(x, y)
			if _board.grid.is_walkable(c) and not is_boss_cell(c) and not chosen.has(c):
				candidates.append(c)
	for _k: int in range(target_count - _meteor_cells.size()):
		if candidates.is_empty():
			break
		var pick_i: int = _rng.randi_range(0, candidates.size() - 1)
		_meteor_cells.append(candidates[pick_i])
		candidates.remove_at(pick_i)


func _build_snipe_lines() -> void:
	_snipe_lines.clear()
	var origin: Vector2 = get_boss_world_center()
	for actor: Player in _get_living_heroes():
		var delta_v: Vector2 = actor.global_position - origin
		var dir: Vector2 = delta_v.normalized() if delta_v.length_squared() > 1.0 else Vector2.RIGHT
		_snipe_lines.append({"from": origin + dir * 42.0, "to": origin + dir * 340.0})


func _build_corner_hazard_meteors() -> void:
	_meteor_cells.clear()
	if _board == null or _board.grid == null:
		return
	for actor: Player in _get_living_heroes():
		if _board.grid.is_walkable(actor.grid_position) and not is_boss_cell(actor.grid_position):
			if not _meteor_cells.has(actor.grid_position):
				_meteor_cells.append(actor.grid_position)


func _spawn_snipe_fan(wave_idx: int = 0) -> void:
	var origin: Vector2 = get_boss_world_center()
	var living: Array[Player] = _get_living_heroes()
	if living.is_empty():
		return
	var fan_count: int = 5 if phase <= 2 else 7
	var half_spread: float = deg_to_rad(32.0 if phase <= 2 else 40.0)
	var spd: float = (246.0 if phase <= 2 else 274.0) + float(wave_idx) * 14.0
	for actor: Player in living:
		var base_dir: Vector2 = actor.global_position - origin
		var base_ang: float = base_dir.angle() if base_dir.length_squared() > 1.0 else 0.0
		for i: int in range(fan_count):
			var u: float = (float(i) / float(maxi(fan_count - 1, 1))) * 2.0 - 1.0
			var ang: float = base_ang + u * half_spread
			var dir := Vector2(cos(ang), sin(ang))
			_barrage_orbs.append({
				"pos": origin + dir * 48.0,
				"vel": dir * spd,
				"life": 0.0,
				"max_life": 3.2,
				"color": Color(1.0, 0.26, 0.34) if (i % 2 == 0) else Color(1.0, 0.78, 0.24),
			})


func _get_living_heroes() -> Array[Player]:
	var out: Array[Player] = []
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and not _downed_heroes.has(actor):
			out.append(actor)
	return out


func _spawn_barrage_wave(
	wave_idx: int = 0,
	custom_count: int = -1,
	custom_speed: float = -1.0,
	include_aimed: bool = true
) -> void:
	var origin: Vector2 = get_boss_world_center()
	var orb_count: int = custom_count if custom_count > 0 else (10 if phase == 1 else (12 if phase == 2 else 14))
	var spin_sign: float = -1.0 if (phase >= 3 and wave_idx % 2 == 1) else 1.0
	var base_angle: float = float(_pattern_cursor) * 0.36 + spin_sign * float(wave_idx) * 0.28
	var spd: float = custom_speed if custom_speed > 0.0 else (208.0 if phase == 1 else (232.0 if phase == 2 else 256.0))
	for i: int in range(orb_count):
		var ang: float = base_angle + TAU * float(i) / float(orb_count)
		var dir := Vector2(cos(ang), sin(ang))
		_barrage_orbs.append({
			"pos": origin + dir * 48.0,
			"vel": dir * spd,
			"life": 0.0,
			"max_life": 3.5,
			"color": _primary_color if ((i + wave_idx) % 2 == 0) else _secondary_color,
		})
	# 二/三阶段追加追踪狙击弹，瞄准存活英雄直飞！
	if include_aimed and phase >= 2:
		for actor: Player in _get_living_heroes():
			var dvec: Vector2 = actor.global_position - origin
			var dir: Vector2 = dvec.normalized() if dvec.length_squared() > 1.0 else Vector2.RIGHT
			_barrage_orbs.append({
				"pos": origin + dir * 48.0,
				"vel": dir * (spd + 28.0),
				"life": 0.0,
				"max_life": 3.4,
				"color": Color(1.0, 0.86, 0.24),
			})


func _update_barrage_orbs(delta: float) -> void:
	if _board == null or _board.grid == null:
		return
	var min_p: Vector2 = _board.grid_to_global(Vector2i(1, 1)) - Vector2(18.0, 18.0)
	var max_p: Vector2 = _board.grid_to_global(Vector2i(_board.grid.size.x - 2, _board.grid.size.y - 2)) + Vector2(18.0, 18.0)
	for idx: int in range(_barrage_orbs.size() - 1, -1, -1):
		var orb: Dictionary = _barrage_orbs[idx]
		var pos: Vector2 = (orb["pos"] as Vector2) + (orb["vel"] as Vector2) * delta
		var life: float = float(orb["life"]) + delta
		orb["pos"] = pos
		orb["life"] = life
		if life >= float(orb["max_life"]) or pos.x < min_p.x or pos.x > max_p.x or pos.y < min_p.y or pos.y > max_p.y:
			_barrage_orbs.remove_at(idx)
			continue
		var hit_any: bool = false
		for actor: Player in _actors:
			if not is_instance_valid(actor) or not actor.alive or _downed_heroes.has(actor):
				continue
			if actor.global_position.distance_to(pos) <= 19.0:
				actor.set_pending_attacker(self, false)
				actor.take_damage()
				_spawn_burst(pos, orb["color"] as Color, 18.0)
				hit_any = true
				break
		if hit_any:
			_barrage_orbs.remove_at(idx)


func _damage_heroes_in_cells(cells: Array[Vector2i]) -> void:
	if cells.is_empty():
		return
	for actor: Player in _actors:
		if not is_instance_valid(actor) or not actor.alive or _downed_heroes.has(actor):
			continue
		if cells.has(actor.grid_position):
			actor.set_pending_attacker(self, false)
			actor.take_damage()


func _update_downed_heroes(delta: float) -> void:
	if _downed_heroes.is_empty():
		return
	var living_count: int = get_living_hero_count()
	if living_count <= 0:
		if not _all_down_emitted:
			_all_down_emitted = true
			all_heroes_down.emit()
		return

	var to_revive: Array[Dictionary] = []
	for key: Variant in _downed_heroes.keys():
		var downed: Player = key as Player
		if downed == null or not is_instance_valid(downed):
			continue
		var rec: Dictionary = _downed_heroes[downed] as Dictionary
		var dpos: Vector2 = rec["pos"] as Vector2
		# 1) 存活队友靠近 56px 立即瞬救（2 HP + 救援者大招+20%）！
		var rescuer: Player = null
		for ally: Player in _actors:
			if ally == downed or not is_instance_valid(ally) or not ally.alive or _downed_heroes.has(ally):
				continue
			if ally.global_position.distance_to(dpos) <= 56.0:
				rescuer = ally
				break
		if rescuer != null:
			to_revive.append({"hero": downed, "rescuer": rescuer, "cell": _board.global_to_grid(dpos) if _board != null else downed.spawn_cell})
			continue
		# 2) 12s 倒计时归零自动回到出生地残血（1 HP）复活
		var rem: float = float(rec["timer"]) - delta
		rec["timer"] = rem
		if rem <= 0.0:
			to_revive.append({"hero": downed, "rescuer": null, "cell": downed.spawn_cell})

	for item: Dictionary in to_revive:
		var hero: Player = item["hero"] as Player
		var rescuer: Player = item["rescuer"] as Player
		var rev_cell: Vector2i = item["cell"] as Vector2i
		_downed_heroes.erase(hero)
		if _board != null and _board.grid != null and not _board.grid.is_walkable(rev_cell):
			rev_cell = hero.spawn_cell
		var revive_hp: int = 2 if rescuer != null else 1
		hero.revive_at(rev_cell, revive_hp, Constants.BOSS_RAID_REVIVE_INVINCIBILITY_SECONDS)
		if rescuer != null:
			rescues_by_actor[rescuer] = int(rescues_by_actor.get(rescuer, 0)) + 1
			total_rescues += 1
			rescuer.add_ultimate_charge(20.0)
			Audio.play_sfx(&"ghost_revive")
			Events.floating_text_requested.emit(
				hero.global_position + Vector2(0.0, -28.0),
				"★ 队友救援成功 (2HP)!",
				Color(0.36, 0.96, 0.64)
			)
		else:
			Audio.play_sfx(&"ghost_revive")
			Events.floating_text_requested.emit(
				hero.global_position + Vector2(0.0, -28.0),
				"✦ 残血重返战线 (1HP)!",
				Color(0.56, 0.92, 1.0)
			)


func _update_supply_drops(delta: float) -> void:
	if _pickups == null or _board == null or _board.grid == null:
		return
	_supply_timer -= delta
	if _supply_timer > 0.0:
		return
	_supply_timer = Constants.BOSS_RAID_SUPPLY_INTERVAL_SECONDS
	if _pickups.get_pickup_cells().size() >= 6:
		return
	_pickups.spawn_random_pickup()


func _spawn_burst(world_pos: Vector2, col: Color, max_r: float) -> void:
	if _impact_bursts.size() >= 18:
		_impact_bursts.pop_front()
	_impact_bursts.append({
		"pos": world_pos,
		"color": col,
		"max_r": max_r,
		"life": 0.0,
		"max_life": 0.42,
	})


func _update_impact_bursts(delta: float) -> void:
	for idx: int in range(_impact_bursts.size() - 1, -1, -1):
		var b: Dictionary = _impact_bursts[idx]
		b["life"] = float(b["life"]) + delta
		if float(b["life"]) >= float(b["max_life"]):
			_impact_bursts.remove_at(idx)


func _draw() -> void:
	if not _active or _board == null:
		return
	var center: Vector2 = to_local(get_boss_world_center())
	var tile: float = float(Constants.TILE_SIZE)

	# 1. 中央 Boss 祭坛底座与阶段气场光环
	var aura_col: Color = _primary_color if phase == 1 else (Color(1.0, 0.56, 0.16) if phase == 2 else Color(1.0, 0.22, 0.28))
	var pulse: float = 0.5 + 0.5 * sin(_elapsed * (3.6 if phase == 1 else (6.0 if phase == 2 else 9.0)))
	draw_circle(center + Vector2(0.0, 8.0), tile * 1.56, Color(0.18, 0.12, 0.10, 0.22))
	draw_circle(center, tile * (1.42 + 0.08 * pulse), Color(aura_col.r, aura_col.g, aura_col.b, 0.16 + 0.09 * pulse))
	draw_arc(center, tile * 1.46, 0.0, TAU, 36, Color(aura_col.r, aura_col.g, aura_col.b, 0.65), 3.0, true)
	draw_arc(center, tile * 1.24, _elapsed * 1.4, _elapsed * 1.4 + PI * 1.3, 28, Color(_secondary_color.r, _secondary_color.g, _secondary_color.b, 0.72), 2.4, true)

	# 2. 地面预警格（激光 / 落雷 / 震荡环）
	if boss_state == BossState.TELEGRAPH or boss_state == BossState.EXECUTING:
		var is_fire: bool = boss_state == BossState.EXECUTING
		var blink: float = 0.55 + 0.45 * sin(_elapsed * 16.0)
		for mc: Vector2i in _meteor_cells:
			var mp: Vector2 = to_local(_board.grid_to_global(mc))
			if is_fire:
				draw_circle(mp, tile * 0.56, Color(1.0, 0.48, 0.18, 0.72))
				draw_circle(mp, tile * 0.34, Color(1.0, 0.96, 0.72, 0.90))
			else:
				draw_circle(mp, tile * 0.44, Color(1.0, 0.24, 0.20, 0.22 + 0.18 * blink))
				draw_arc(mp, tile * (0.44 - 0.08 * blink), 0.0, TAU, 24, Color(1.0, 0.30, 0.22, 0.92), 2.6, true)
				draw_line(mp + Vector2(-9.0, 0.0), mp + Vector2(9.0, 0.0), Color(1.0, 0.92, 0.46, 0.85), 2.0, true)
				draw_line(mp + Vector2(0.0, -9.0), mp + Vector2(0.0, 9.0), Color(1.0, 0.92, 0.46, 0.85), 2.0, true)
		for nc: Vector2i in _nova_cells:
			var np: Vector2 = to_local(_board.grid_to_global(nc))
			var nr := Rect2(np - Vector2(tile * 0.46, tile * 0.46), Vector2(tile * 0.92, tile * 0.92))
			draw_rect(nr, Color(_secondary_color.r, _secondary_color.g, _secondary_color.b, 0.44 if (is_fire and not _nova_outer_fired) else (0.18 + 0.16 * blink)), true)
			draw_rect(nr, Color(1.0, 0.88, 0.36, 0.88), false, 2.0)
		for onc: Vector2i in _nova_outer_cells:
			var onp: Vector2 = to_local(_board.grid_to_global(onc))
			var onr := Rect2(onp - Vector2(tile * 0.46, tile * 0.46), Vector2(tile * 0.92, tile * 0.92))
			var outer_alpha: float = 0.50 if _nova_outer_fired else (0.12 + 0.14 * blink)
			draw_rect(onr, Color(_primary_color.r, _primary_color.g, _primary_color.b, outer_alpha), true)
			draw_rect(onr, Color(1.0, 0.48, 0.24, 0.85), false, 2.0)

	# 3. 倒地队友的救援光圈与倒计时提示
	for key: Variant in _downed_heroes.keys():
		var hero: Player = key as Player
		if hero == null or not is_instance_valid(hero):
			continue
		var rec: Dictionary = _downed_heroes[hero] as Dictionary
		var dpos: Vector2 = to_local(rec["pos"] as Vector2)
		var rem: float = maxf(float(rec["timer"]), 0.0)
		var rp: float = 0.5 + 0.5 * sin(_elapsed * 7.5)
		draw_circle(dpos, 26.0 + 4.0 * rp, Color(0.32, 0.92, 0.62, 0.24))
		draw_arc(dpos, 24.0 + 3.0 * rp, 0.0, TAU, 26, Color(0.38, 1.0, 0.70, 0.92), 2.8, true)
		var pill := Rect2(dpos + Vector2(-34.0, -34.0), Vector2(68.0, 18.0))
		draw_rect(pill, Color(0.10, 0.36, 0.24, 0.92), true)
		draw_rect(pill, Color(0.64, 1.0, 0.78, 0.95), false, 1.4)
		draw_string(FONT_BOLD, Vector2(pill.position.x, pill.position.y + 13.0), "救 %.1fs" % rem, HORIZONTAL_ALIGNMENT_CENTER, pill.size.x, 11, Color(1.0, 0.99, 0.92))

	# 4. 巨型 Boss 立绘本体（含呼吸、蓄力抖动、受击白闪、霜冻蓝染、眩晕摇摆、击败退场）
	if _boss_texture != null:
		var sprite_sz: float = tile * 3.12
		var bob_y: float = sin(_elapsed * 3.2) * 4.5
		var shake := Vector2.ZERO
		if boss_state == BossState.TELEGRAPH:
			shake = Vector2(sin(_elapsed * 42.0) * 3.2, cos(_elapsed * 36.0) * 2.0)
		elif boss_state == BossState.STAGGERED:
			shake = Vector2(sin(_elapsed * 22.0) * 4.5, 0.0)
		var sc: Vector2 = Vector2(1.0 + 0.03 * sin(_elapsed * 3.2), 1.0 - 0.03 * sin(_elapsed * 3.2))
		var tint: Color = Color.WHITE
		if _hit_flash_remaining > 0.0:
			tint = Color(1.45, 1.35, 1.25, 1.0)
		elif _freeze_slow_remaining > 0.0:
			tint = Color(0.76, 0.92, 1.15, 1.0)
		elif phase == 3:
			tint = Color(1.12, 0.88, 0.88, 1.0)
		if boss_state == BossState.DEFEATED:
			var dt: float = clampf(_defeat_anim_elapsed / 1.1, 0.0, 1.0)
			sc = Vector2.ONE * lerpf(1.0, 0.15, dt)
			tint.a = 1.0 - dt
		var draw_pos: Vector2 = center + Vector2(0.0, -10.0 + bob_y) + shake
		var rect := Rect2(draw_pos - Vector2(sprite_sz * 0.5 * sc.x, sprite_sz * 0.5 * sc.y), Vector2(sprite_sz * sc.x, sprite_sz * sc.y))
		draw_texture_rect(_boss_texture, rect, false, tint)

	# 5. 阶段环绕能量浮游晶核（阶段越高越密集狂暴！）
	if boss_state != BossState.DEFEATED:
		var shard_count: int = 2 if phase == 1 else (4 if phase == 2 else 6)
		var orbit_speed: float = 1.8 if phase == 1 else (2.9 if phase == 2 else 4.2)
		var shard_col: Color = _secondary_color if phase == 1 else (Color(1.0, 0.64, 0.20) if phase == 2 else Color(1.0, 0.24, 0.30))
		for k: int in range(shard_count):
			var ang: float = _elapsed * orbit_speed + TAU * float(k) / float(shard_count)
			var sp: Vector2 = center + Vector2(cos(ang) * tile * 1.48, sin(ang) * tile * 1.26)
			draw_circle(sp, 9.0, Color(shard_col.r, shard_col.g, shard_col.b, 0.28))
			draw_circle(sp, 5.4, shard_col)
			draw_circle(sp, 2.5, Color(1.0, 0.98, 0.90, 0.95))
		if _phase_armor_remaining > 0.0:
			draw_arc(center, tile * 1.62, 0.0, TAU, 36, Color(1.0, 0.88, 0.34, 0.92), 4.2, true)


func _draw_overlay_fx() -> void:
	if _overlay_fx == null or not _active or _board == null:
		return
	var center: Vector2 = _overlay_fx.to_local(get_boss_world_center())
	var tile: float = float(Constants.TILE_SIZE)

	# 1. 激光扫射预警轨 & 强光激光束
	if not _laser_lanes.is_empty() and (boss_state == BossState.TELEGRAPH or boss_state == BossState.EXECUTING):
		var is_fire: bool = boss_state == BossState.EXECUTING
		var blink: float = 0.5 + 0.5 * sin(_elapsed * 22.0)
		for lane: Dictionary in _laser_lanes:
			var p0: Vector2 = _overlay_fx.to_local(lane["from"] as Vector2)
			var p1: Vector2 = _overlay_fx.to_local(lane["to"] as Vector2)
			if is_fire:
				_overlay_fx.draw_line(p0, p1, Color(_primary_color.r, _primary_color.g, _primary_color.b, 0.45), tile * 0.72, true)
				_overlay_fx.draw_line(p0, p1, Color(1.0, 0.54, 0.24, 0.92), tile * 0.40, true)
				_overlay_fx.draw_line(p0, p1, Color(1.0, 0.99, 0.90, 0.98), tile * 0.18, true)
			else:
				_overlay_fx.draw_line(p0, p1, Color(1.0, 0.26, 0.22, 0.18 + 0.16 * blink), tile * 0.62, true)
				_overlay_fx.draw_line(p0, p1, Color(1.0, 0.86, 0.34, 0.72 + 0.24 * blink), 3.0, true)

	# 1.5 狙击扇形齐射激光准线
	if not _snipe_lines.is_empty() and boss_state == BossState.TELEGRAPH:
		var sblink: float = 0.5 + 0.5 * sin(_elapsed * 28.0)
		for line: Dictionary in _snipe_lines:
			var sp0: Vector2 = _overlay_fx.to_local(line["from"] as Vector2)
			var sp1: Vector2 = _overlay_fx.to_local(line["to"] as Vector2)
			_overlay_fx.draw_line(sp0, sp1, Color(1.0, 0.24, 0.30, 0.35 + 0.35 * sblink), 5.0, true)
			_overlay_fx.draw_line(sp0, sp1, Color(1.0, 0.92, 0.46, 0.82), 2.0, true)

	# 2. 全屏星弹幕发光球体
	for orb: Dictionary in _barrage_orbs:
		var op: Vector2 = _overlay_fx.to_local(orb["pos"] as Vector2)
		var oc: Color = orb["color"] as Color
		_overlay_fx.draw_circle(op, 15.0, Color(oc.r, oc.g, oc.b, 0.34))
		_overlay_fx.draw_circle(op, 10.0, oc)
		_overlay_fx.draw_circle(op, 5.2, Color(1.0, 0.99, 0.92, 0.98))
		_overlay_fx.draw_arc(op, 10.5, 0.0, TAU, 16, Color(0.24, 0.12, 0.08, 0.75), 1.6, true)

	# 3. 眩晕星星环（巨弹破甲触发）
	if boss_state == BossState.STAGGERED:
		var crown_center: Vector2 = center + Vector2(0.0, -tile * 1.48)
		for k: int in range(4):
			var ang: float = _elapsed * 5.2 + float(k) * (PI * 0.5)
			var sp: Vector2 = crown_center + Vector2(cos(ang) * 34.0, sin(ang) * 11.0)
			_overlay_fx.draw_circle(sp, 6.2, Color(1.0, 0.88, 0.24, 0.98))
			_overlay_fx.draw_arc(sp, 6.2, 0.0, TAU, 12, Color(0.54, 0.28, 0.04, 0.92), 1.6, true)

	# 4. 爆炸/阶段波扩散环
	for b: Dictionary in _impact_bursts:
		var t: float = clampf(float(b["life"]) / maxf(float(b["max_life"]), 0.01), 0.0, 1.0)
		var bp: Vector2 = _overlay_fx.to_local(b["pos"] as Vector2)
		var bc: Color = b["color"] as Color
		var r: float = lerpf(10.0, float(b["max_r"]), 1.0 - pow(1.0 - t, 2.0))
		_overlay_fx.draw_arc(bp, r, 0.0, TAU, 28, Color(bc.r, bc.g, bc.b, (1.0 - t) * 0.90), 3.6 * (1.0 - t * 0.5), true)
