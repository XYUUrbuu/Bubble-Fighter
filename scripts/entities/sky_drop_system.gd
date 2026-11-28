class_name SkyDropSystem
extends Node2D

signal wave_triggered(wave_index: int, pattern_name: String, tile_count: int)
signal tiles_collapsed(cells: Array[Vector2i])
signal actor_fell(actor: Player, cell: Vector2i)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const ABYSS_TEX: Texture2D = preload("res://art/ui/sky_drop_abyss.png")
const SLAB_A: Texture2D = preload("res://art/tiles/sky_slab_01.png")
const SLAB_B: Texture2D = preload("res://art/tiles/sky_slab_02.png")
const CRACK_LIGHT: Texture2D = preload("res://art/gimmicks/sky_crack_light.png")
const CRACK_HEAVY: Texture2D = preload("res://art/gimmicks/sky_crack_heavy.png")

enum TileState { SOLID, WARN, FALLING, VOID, REFORMING }

const PATTERN_NAMES: Array[String] = [
	"星落小洞",
	"断桥切口",
	"棋盘微缺",
	"孤岛蚕食",
]

var _board: Board = null
var _actors: Array[Player] = []
var _active: bool = false

var wave_number: int = 0
var current_pattern_name: String = "稳固开局"
var next_wave_in: float = Constants.SKY_DROP_FIRST_WAVE_SECONDS
var total_falls: int = 0
var total_reforms: int = 0

var _tiles: Dictionary = {}
var _visual_time: float = 0.0
var _debris: Array[Dictionary] = []
var _vanish_pops: Array[Dictionary] = []
var _splashes: Array[Dictionary] = []
var _takeover_beams: Array[Dictionary] = []
var _bump_cooldowns: Dictionary = {}
var _floor_layer: Node2D = null
var _overlay_layer: Node2D = null
var _last_pattern: int = -1
var _last_countdown_tick: int = -1
var _vanish_flash_remaining: float = 0.0
var _last_vanished_count: int = 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_physics_process(false)
	set_process(false)


func setup(board: Board, actors: Array[Player]) -> void:
	_board = board
	_actors = actors
	_rng.randomize()

	wave_number = 0
	current_pattern_name = "全板稳固 · 准备就绪"
	next_wave_in = Constants.SKY_DROP_WAVE_COUNTDOWN_SECONDS
	total_falls = 0
	total_reforms = 0
	_visual_time = 0.0
	_last_countdown_tick = -1
	_vanish_flash_remaining = 0.0
	_last_vanished_count = 0
	_tiles.clear()
	_debris.clear()
	_vanish_pops.clear()
	_splashes.clear()
	_takeover_beams.clear()
	_bump_cooldowns.clear()
	_last_pattern = -1

	if _board != null and _board.grid != null:
		for y: int in range(1, _board.grid.size.y - 1):
			for x: int in range(1, _board.grid.size.x - 1):
				var cell := Vector2i(x, y)
				_tiles[cell] = {
					"state": TileState.SOLID,
					"timer": 0.0,
					"duration": 1.0,
					"seed": _rng.randf_range(0.0, TAU),
					"rot": _rng.randf_range(-0.42, 0.42),
				}

	_ensure_layers()
	_active = true
	set_physics_process(true)
	set_process(true)
	_redraw_all()


func stop() -> void:
	_active = false
	set_physics_process(false)
	set_process(false)
	_redraw_all()


func is_active() -> bool:
	return _active


func get_tile_state(cell: Vector2i) -> int:
	if not _tiles.has(cell):
		return TileState.SOLID
	return int((_tiles[cell] as Dictionary)["state"])


func is_cell_void(cell: Vector2i) -> bool:
	var st: int = get_tile_state(cell)
	return st == TileState.VOID


func is_cell_safe(cell: Vector2i) -> bool:
	if not _tiles.has(cell):
		return false
	var st: int = int((_tiles[cell] as Dictionary)["state"])
	return st == TileState.SOLID


func get_solid_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Variant in _tiles.keys():
		var info: Dictionary = _tiles[k] as Dictionary
		if int(info["state"]) == TileState.SOLID:
			out.append(Vector2i(k))
	return out


func get_void_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for k: Variant in _tiles.keys():
		var info: Dictionary = _tiles[k] as Dictionary
		if int(info["state"]) == TileState.VOID:
			out.append(Vector2i(k))
	return out


func get_warning_cells() -> Dictionary:
	var out: Dictionary = {}
	if not _active:
		return out
	for k: Variant in _tiles.keys():
		var info: Dictionary = _tiles[k] as Dictionary
		var st: int = int(info["state"])
		if st == TileState.WARN:
			out[Vector2i(k)] = maxf(float(info["timer"]), 0.05)
		elif st == TileState.FALLING:
			out[Vector2i(k)] = 0.05
	return out


func find_jump_target(origin: Vector2i, dir: Vector2i) -> Vector2i:
	if not _active or _board == null or _board.grid == null or dir == Vector2i.ZERO:
		return Vector2i(-1, -1)
	var step1: Vector2i = origin + dir
	var step2: Vector2i = origin + dir * 2
	var step3: Vector2i = origin + dir * 3

	# 1) 紧贴悬崖/断路（前方 1 格已是虚空）：扫描前方 2~3 格，跨过 1~2 格空洞直接落在对岸稳固浮板！
	if _board.grid.is_inside(step1) and is_cell_void(step1):
		for dist: int in range(2, Constants.SKY_DROP_JUMP_MAX_SPAN + 1):
			var cand: Vector2i = origin + dir * dist
			if not _board.grid.is_inside(cand) or not _board.grid.is_walkable(cand):
				break
			if is_cell_safe(cand):
				return cand
		return Vector2i(-1, -1)

	# 2) 距断口 1 格提前起跳（前 1 格稳固、前 2 格虚空、前 3 格稳固）：顺滑一跃跨过空洞！
	if (
		_board.grid.is_inside(step1)
		and is_cell_safe(step1)
		and _board.grid.is_inside(step2)
		and is_cell_void(step2)
		and _board.grid.is_inside(step3)
		and _board.grid.is_walkable(step3)
		and is_cell_safe(step3)
	):
		return step3

	# 3) 常规稳固路段前跃：优先跳 2 格（若目标稳固），否则轻跃 1 格
	if _board.grid.is_inside(step2) and _board.grid.is_walkable(step2) and is_cell_safe(step2):
		return step2
	if _board.grid.is_inside(step1) and _board.grid.is_walkable(step1) and is_cell_safe(step1):
		return step1
	return Vector2i(-1, -1)


func has_void_gap_ahead(origin: Vector2i, dir: Vector2i) -> bool:
	if not _active or _board == null or _board.grid == null or dir == Vector2i.ZERO:
		return false
	var target: Vector2i = find_jump_target(origin, dir)
	if target == Vector2i(-1, -1):
		return false
	var dist: int = absi(target.x - origin.x) + absi(target.y - origin.y)
	for s: int in range(1, dist):
		if is_cell_void(origin + dir * s):
			return true
	return false


func on_actor_jump_landed(jumper: Player, landed_cell: Vector2i) -> void:
	if not _active or _board == null or _board.grid == null or jumper == null:
		return
	var land_pos: Vector2 = _board.grid_to_global(landed_cell)
	_spawn_cloud_splash(land_pos, Color(0.76, 0.98, 0.88))
	var dir: Vector2i = jumper.facing_direction
	if dir == Vector2i.ZERO:
		return
	for target: Player in _actors:
		if target == null or not is_instance_valid(target) or not target.alive or target == jumper:
			continue
		if target.character_id == jumper.character_id:
			continue
		if target.invincible_remaining > 0.0 or target.jump_active:
			continue
		if target.grid_position == landed_cell or target.global_position.distance_to(land_pos) <= 30.0:
			var push_dest: Vector2i = target.grid_position + dir
			if _board.grid.is_inside(push_dest) and _board.grid.is_walkable(push_dest):
				target.teleport_to(push_dest)
				target.trigger_action_pop(1.05)
				_spawn_cloud_splash(target.global_position, Color(1.0, 0.88, 0.36))
				Audio.play_sfx(&"push")
				Events.floating_text_requested.emit(
					target.global_position + Vector2(0.0, -24.0),
					"落震撞飞!",
					Color(1.0, 0.72, 0.24)
				)


func compute_wave_drop_count(remaining_solid: int = -1) -> int:
	var n: int = remaining_solid if remaining_solid >= 0 else get_solid_cells().size()
	if n <= 0:
		return 0
	return mini(n, maxi(1, roundi(float(n) * Constants.SKY_DROP_DROP_FRACTION)))


func trigger_wave_now(forced_pattern: int = -1, custom_cells: Array[Vector2i] = []) -> int:
	if not _active or _board == null or _board.grid == null:
		return 0

	var solid_now: Array[Vector2i] = get_solid_cells()
	var drop_target: int = compute_wave_drop_count(solid_now.size())
	if drop_target <= 0 and custom_cells.is_empty():
		return 0

	var pat_idx: int = forced_pattern
	if pat_idx < 0 or pat_idx >= PATTERN_NAMES.size():
		var choices: Array[int] = []
		for i: int in range(PATTERN_NAMES.size()):
			if i != _last_pattern:
				choices.append(i)
		pat_idx = choices[_rng.randi_range(0, choices.size() - 1)]
	_last_pattern = pat_idx

	var selected: Array[Vector2i] = []
	if not custom_cells.is_empty():
		for c: Vector2i in custom_cells:
			if _tiles.has(c) and int((_tiles[c] as Dictionary)["state"]) == TileState.SOLID:
				selected.append(c)
	else:
		selected = _pick_pattern_cells(pat_idx, drop_target)

	if selected.is_empty():
		return 0

	wave_number += 1
	current_pattern_name = PATTERN_NAMES[pat_idx]
	_last_vanished_count = selected.size()
	_vanish_flash_remaining = 0.55
	_last_countdown_tick = -1
	# 倒计时归零瞬间永久消失现存 1/3 地块（无反应时间，且永不重聚！）
	for c: Vector2i in selected:
		var info: Dictionary = _tiles[c] as Dictionary
		info["state"] = TileState.VOID
		info["duration"] = 0.0
		info["timer"] = -1.0
		var wpos: Vector2 = _board.grid_to_global(c)
		_spawn_instant_vanish_pop(wpos)
		_spawn_crumble_debris(wpos)

	Audio.play_sfx(&"stone_drop")
	wave_triggered.emit(wave_number, current_pattern_name, selected.size())
	tiles_collapsed.emit(selected)
	_redraw_all()
	return selected.size()


func _pick_pattern_cells(pattern_idx: int, target_count: int) -> Array[Vector2i]:
	var pool: Array[Vector2i] = []
	var w: int = _board.grid.size.x
	var h: int = _board.grid.size.y
	var solid_now: Array[Vector2i] = get_solid_cells()
	if solid_now.is_empty() or target_count <= 0:
		return pool

	var target_max: int = mini(solid_now.size(), target_count)

	match pattern_idx:
		0:
			# 星落小洞：多个紧凑 2×2 / 3×2 小板块瞬间挖空，营造丰富可跨空跳跃的浮岛群
			var clusters: int = clampi(ceili(float(target_max) / 4.5), 2, 16)
			for _i: int in range(clusters):
				var anchor: Vector2i = solid_now[_rng.randi_range(0, solid_now.size() - 1)]
				var rw: int = 2 if _rng.randf() < 0.7 else 3
				var rh: int = 2
				for dy: int in range(rh):
					for dx: int in range(rw):
						_append_if_solid(pool, Vector2i(anchor.x + dx, anchor.y + dy))
		1:
			# 断桥切口：若干条 1~2 格宽的纵横裂缝，天然造出需要按空格跨越的断桥！
			var strips: int = clampi(ceili(float(target_max) / 6.0), 2, 12)
			for _i: int in range(strips):
				var anchor: Vector2i = solid_now[_rng.randi_range(0, solid_now.size() - 1)]
				var horiz: bool = _rng.randf() < 0.5
				var length: int = _rng.randi_range(4, 7)
				for k: int in range(length):
					var c: Vector2i = anchor + (Vector2i(k, 0) if horiz else Vector2i(0, k))
					_append_if_solid(pool, c)
		2:
			# 棋盘微缺：按 2×2 或 1×1 棋盘间隔掏空，瞬间形成跳岛踏板
			var blk: int = 2 if target_max >= 20 else 1
			var parity: int = _rng.randi_range(0, 1)
			for c: Vector2i in solid_now:
				if (((c.x - 1) / blk) + ((c.y - 1) / blk)) % 2 == parity:
					_append_if_solid(pool, c)
		_:
			# 孤岛蚕食：优先挑紧邻外墙或已消失空洞的边缘稳固格，逐波蚕食缩小浮岛
			var edges: Array[Vector2i] = []
			for c: Vector2i in solid_now:
				var is_edge: bool = c.x <= 1 or c.x >= w - 2 or c.y <= 1 or c.y >= h - 2
				if not is_edge:
					for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
						if is_cell_void(c + d):
							is_edge = true
							break
				if is_edge:
					edges.append(c)
			pool = edges if not edges.is_empty() else solid_now.duplicate()

	# 保证精确命中现存浮板的 1/3（不足从剩余稳固格随机补足，超出则随机裁剪至精确 target_max）
	if pool.size() < target_max:
		var extras: Array[Vector2i] = solid_now.duplicate()
		for i: int in range(extras.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var t_c: Vector2i = extras[i]
			extras[i] = extras[j]
			extras[j] = t_c
		for c: Vector2i in extras:
			if pool.size() >= target_max:
				break
			_append_if_solid(pool, c)

	if pool.size() > target_max:
		for i: int in range(pool.size() - 1, 0, -1):
			var j: int = _rng.randi_range(0, i)
			var tmp: Vector2i = pool[i]
			pool[i] = pool[j]
			pool[j] = tmp
		pool.resize(target_max)
	return pool


func _append_if_solid(out: Array[Vector2i], cell: Vector2i) -> void:
	if not _tiles.has(cell):
		return
	if int((_tiles[cell] as Dictionary)["state"]) == TileState.SOLID and not out.has(cell):
		out.append(cell)


func _ensure_layers() -> void:
	if _floor_layer == null:
		_floor_layer = Node2D.new()
		_floor_layer.name = "SkyDropFloorLayer"
		_floor_layer.z_index = 1
		_floor_layer.draw.connect(_draw_floor_layer)
		add_child(_floor_layer)
	if _overlay_layer == null:
		_overlay_layer = Node2D.new()
		_overlay_layer.name = "SkyDropOverlayLayer"
		_overlay_layer.z_index = 26
		_overlay_layer.draw.connect(_draw_overlay_layer)
		add_child(_overlay_layer)


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	# 1) 推进每波消失前倒计时（3..2..1 提示音 -> 归零瞬间永久消失现存 1/3 地块！）
	if _vanish_flash_remaining > 0.0:
		_vanish_flash_remaining = maxf(_vanish_flash_remaining - delta, 0.0)
	if not get_solid_cells().is_empty():
		next_wave_in = maxf(next_wave_in - delta, 0.0)
		if next_wave_in > 0.0 and next_wave_in <= 3.0:
			var tick_num: int = ceili(next_wave_in)
			if tick_num != _last_countdown_tick and tick_num >= 1 and tick_num <= 3:
				_last_countdown_tick = tick_num
				Audio.play_sfx(&"ui_hover")
		if next_wave_in <= 0.0:
			trigger_wave_now()
			next_wave_in = Constants.SKY_DROP_WAVE_COUNTDOWN_SECONDS

	# 2) 检测冲刺轻推撞击（Dash 撞飞敌方阵营对手）
	_update_dash_bumps(delta)

	# 3) 检测角色踩空跌落云海！
	_check_actor_falls()


func _update_dash_bumps(delta: float) -> void:
	for k: Variant in _bump_cooldowns.keys():
		var rem: float = float(_bump_cooldowns[k]) - delta
		if rem <= 0.0:
			_bump_cooldowns.erase(k)
		else:
			_bump_cooldowns[k] = rem

	for dasher: Player in _actors:
		if dasher == null or not is_instance_valid(dasher) or not dasher.alive or dasher.dash_remaining <= 0.0:
			continue
		var dir: Vector2i = dasher.dash_direction
		if dir == Vector2i.ZERO:
			continue
		for target: Player in _actors:
			if target == null or not is_instance_valid(target) or not target.alive or target == dasher:
				continue
			# 同阵营队友免疫互相撞飞，避免误伤自己人！
			if target.character_id == dasher.character_id:
				continue
			if target.invincible_remaining > 0.0:
				continue
			var pair_key: String = "%d_%d" % [dasher.get_instance_id(), target.get_instance_id()]
			if _bump_cooldowns.has(pair_key):
				continue
			if dasher.global_position.distance_to(target.global_position) <= 34.0:
				var dest: Vector2i = target.grid_position + dir
				if _board.grid.is_inside(dest) and _board.grid.is_walkable(dest):
					_bump_cooldowns[pair_key] = 0.55
					target.teleport_to(dest)
					target.trigger_action_pop(1.1)
					_spawn_cloud_splash(target.global_position, Color(1.0, 0.88, 0.36))
					Audio.play_sfx(&"push")
					Events.floating_text_requested.emit(target.global_position + Vector2(0.0, -24.0), "撞飞!", Color(1.0, 0.72, 0.24))


func _check_actor_falls() -> void:
	for actor: Player in _actors:
		if actor == null or not is_instance_valid(actor) or not actor.alive:
			continue
		# 跨空跳跃滞空中或无敌接管保护期内免跌落！
		if actor.invincible_remaining > 0.0 or actor.dash_remaining > 0.0 or actor.jump_active:
			continue
		var foot_cell: Vector2i = _board.global_to_grid(actor.global_position)
		if not is_cell_void(foot_cell):
			continue

		total_falls += 1
		var fall_pos: Vector2 = _board.grid_to_global(foot_cell)
		_spawn_cloud_splash(fall_pos, Color(0.96, 0.98, 1.0))
		actor_fell.emit(actor, foot_cell)
		var was_human: bool = actor.is_human_controlled
		actor.set_pending_attacker(null, false)
		actor.take_damage()

		if actor.alive:
			var safe_cell: Vector2i = find_safest_solid_cell(foot_cell, actor)
			actor.teleport_to(safe_cell)
			actor.invincible_remaining = Constants.SKY_DROP_RESPAWN_INVINCIBILITY_SECONDS
			actor.trigger_action_pop(1.0)
			if actor is Bot:
				(actor as Bot)._path.clear()
				(actor as Bot)._decision_remaining = 0.0
			_spawn_cloud_splash(_board.grid_to_global(safe_cell), Color(0.68, 0.96, 0.88))
			Events.floating_text_requested.emit(
				actor.global_position + Vector2(0.0, -28.0),
				"乘云归位 · 剩 %d 命!" % actor.health,
				Color(0.36, 0.78, 0.98)
			)
		elif not was_human:
			Events.floating_text_requested.emit(
				fall_pos + Vector2(0.0, -20.0),
				"跌落!",
				Color(1.0, 0.48, 0.44)
			)


func find_safest_solid_cell(prefer_near: Vector2i, ignore_actor: Player = null) -> Vector2i:
	var best_cell: Vector2i = Vector2i(_board.grid.size.x / 2, _board.grid.size.y / 2)
	var best_score: float = -99999.0
	for k: Variant in _tiles.keys():
		var c: Vector2i = Vector2i(k)
		var st: int = int((_tiles[c] as Dictionary)["state"])
		if st != TileState.SOLID and st != TileState.REFORMING:
			continue
		var score: float = 100.0 if st == TileState.SOLID else 30.0
		# 统计四周稳固邻居数量，优先把玩家放到大浮岛中央而非悬崖孤点！
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if is_cell_safe(c + d):
				score += 22.0
		for actor: Player in _actors:
			if actor != null and is_instance_valid(actor) and actor.alive and actor != ignore_actor:
				if actor.grid_position == c:
					score -= 120.0
		var dist: float = float(absi(c.x - prefer_near.x) + absi(c.y - prefer_near.y))
		score -= dist * 1.4
		if score > best_score:
			best_score = score
			best_cell = c
	return best_cell


func _spawn_crumble_debris(world_pos: Vector2) -> void:
	var palette: Array[Color] = [
		Color(0.92, 0.86, 0.74),
		Color(0.76, 0.84, 0.68),
		Color(0.98, 0.68, 0.42),
		Color(1.0, 0.96, 0.88),
	]
	for _i: int in range(6):
		var ang: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(18.0, 68.0)
		_debris.append({
			"pos": world_pos + Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-10.0, 10.0)),
			"vel": Vector2(cos(ang) * spd, sin(ang) * spd * 0.5 - 26.0),
			"life": 0.0,
			"max_life": _rng.randf_range(0.38, 0.65),
			"size": _rng.randf_range(3.0, 6.0),
			"color": palette[_rng.randi_range(0, palette.size() - 1)],
		})


func _spawn_instant_vanish_pop(world_pos: Vector2) -> void:
	_vanish_pops.append({
		"pos": world_pos,
		"life": 0.0,
		"max_life": 0.24,
	})


func spawn_takeover_beam(from_pos: Vector2, to_pos: Vector2, accent: Color) -> void:
	_takeover_beams.append({
		"from": from_pos,
		"to": to_pos,
		"life": 0.0,
		"max_life": 0.95,
		"color": accent,
	})
	_spawn_cloud_splash(to_pos, Color(1.0, 0.90, 0.34))


func _spawn_cloud_splash(world_pos: Vector2, col: Color) -> void:
	_splashes.append({
		"pos": world_pos,
		"life": 0.0,
		"max_life": 0.55,
		"color": col,
	})


func _process(delta: float) -> void:
	_visual_time += delta
	for i: int in range(_debris.size() - 1, -1, -1):
		var p: Dictionary = _debris[i]
		p["life"] = float(p["life"]) + delta
		if float(p["life"]) >= float(p["max_life"]):
			_debris.remove_at(i)
			continue
		var vel: Vector2 = p["vel"] as Vector2
		vel.y += 180.0 * delta
		p["vel"] = vel
		p["pos"] = (p["pos"] as Vector2) + vel * delta

	for i: int in range(_vanish_pops.size() - 1, -1, -1):
		var vp: Dictionary = _vanish_pops[i]
		vp["life"] = float(vp["life"]) + delta
		if float(vp["life"]) >= float(vp["max_life"]):
			_vanish_pops.remove_at(i)

	for i: int in range(_splashes.size() - 1, -1, -1):
		var s: Dictionary = _splashes[i]
		s["life"] = float(s["life"]) + delta
		if float(s["life"]) >= float(s["max_life"]):
			_splashes.remove_at(i)

	for i: int in range(_takeover_beams.size() - 1, -1, -1):
		var tb: Dictionary = _takeover_beams[i]
		tb["life"] = float(tb["life"]) + delta
		if float(tb["life"]) >= float(tb["max_life"]):
			_takeover_beams.remove_at(i)
	_redraw_all()


func _redraw_all() -> void:
	if _floor_layer != null:
		_floor_layer.queue_redraw()
	if _overlay_layer != null:
		_overlay_layer.queue_redraw()


func _draw_floor_layer() -> void:
	if _floor_layer == null or not _active or _board == null or _board.grid == null:
		return
	var tile: float = float(Constants.TILE_SIZE)
	var board_origin: Vector2 = _floor_layer.to_local(_board.global_position)
	var inner_rect := Rect2(
		board_origin + Vector2(tile, tile),
		Vector2(float(_board.grid.size.x - 2) * tile, float(_board.grid.size.y - 2) * tile)
	)

	# 1) 晴空暖云海深渊底图（精确贴合内部 15×13 边界不遮盖外墙砖块）
	var drift_x: float = sin(_visual_time * 0.25) * 8.0
	var drift_y: float = cos(_visual_time * 0.18) * 5.0
	_floor_layer.draw_texture_rect(ABYSS_TEX, inner_rect, false)
	_floor_layer.draw_rect(inner_rect, Color(0.18, 0.30, 0.48, 0.26), false, 3.0)
	# 柔和漂浮高空薄云光影
	for c_i: int in range(4):
		var cy: float = inner_rect.position.y + inner_rect.size.y * (0.18 + 0.22 * float(c_i)) + drift_y
		var cx: float = inner_rect.position.x + fposmod(_visual_time * (14.0 + float(c_i) * 4.0) + float(c_i) * 210.0, inner_rect.size.x + 160.0) - 80.0 + drift_x
		_floor_layer.draw_circle(Vector2(cx, cy), 44.0, Color(1.0, 1.0, 1.0, 0.12))
		_floor_layer.draw_circle(Vector2(cx + 34.0, cy + 6.0), 34.0, Color(1.0, 1.0, 1.0, 0.10))
		_floor_layer.draw_circle(Vector2(cx - 32.0, cy + 8.0), 30.0, Color(1.0, 1.0, 1.0, 0.10))

	# 2) 先绘正在下坠或重聚中的地块（让它们处于稳固浮岛的视觉下层！）
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var cell := Vector2i(x, y)
			var info: Dictionary = _tiles[cell] as Dictionary
			var st: int = int(info["state"])
			var tex: Texture2D = SLAB_A if (x + y) % 2 == 0 else SLAB_B
			var base_center: Vector2 = board_origin + (Vector2(x, y) + Vector2(0.5, 0.5)) * tile

			if st == TileState.FALLING:
				var p: float = clampf(1.0 - float(info["timer"]) / maxf(float(info["duration"]), 0.01), 0.0, 1.0)
				var sc: float = lerpf(1.0, 0.34, p * p)
				var dy: float = 34.0 * p * p
				var rot: float = float(info["rot"]) * p
				var alpha: float = clampf(1.0 - p * 1.05, 0.0, 1.0)
				_floor_layer.draw_set_transform(base_center + Vector2(0.0, dy), rot, Vector2(sc, sc))
				_floor_layer.draw_texture_rect(tex, Rect2(-tile * 0.5, -tile * 0.5, tile, tile), false, Color(0.95, 0.72, 0.64, alpha))
				_floor_layer.draw_texture_rect(CRACK_HEAVY, Rect2(-tile * 0.5, -tile * 0.5, tile, tile), false, Color(1.0, 1.0, 1.0, alpha))
				_floor_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			elif st == TileState.REFORMING:
				var p: float = clampf(1.0 - float(info["timer"]) / maxf(float(info["duration"]), 0.01), 0.0, 1.0)
				# 弹性上浮归位（带云雾旋转光环）
				var ease_p: float = 1.0 - pow(1.0 - p, 3.0)
				var sc: float = lerpf(0.32, 1.0, ease_p) + sin(p * PI) * 0.09
				var dy: float = 24.0 * (1.0 - ease_p)
				_floor_layer.draw_arc(base_center, tile * (0.48 - 0.14 * ease_p), _visual_time * 6.0, _visual_time * 6.0 + PI * 1.4, 16, Color(0.76, 0.98, 0.92, 0.85 * (1.0 - p * 0.5)), 2.4, true)
				_floor_layer.draw_set_transform(base_center + Vector2(0.0, dy), 0.0, Vector2(sc, sc))
				_floor_layer.draw_texture_rect(tex, Rect2(-tile * 0.5, -tile * 0.5, tile, tile), false, Color(0.92, 1.0, 0.98, clampf(0.35 + 0.65 * ease_p, 0.0, 1.0)))
				_floor_layer.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 3) 按行从上到下绘制 3D 浮空石板厚边 + SOLID / WARN 浮板主体！
	for y: int in range(1, _board.grid.size.y - 1):
		for x: int in range(1, _board.grid.size.x - 1):
			var cell := Vector2i(x, y)
			var info: Dictionary = _tiles[cell] as Dictionary
			var st: int = int(info["state"])
			if st != TileState.SOLID and st != TileState.WARN:
				continue

			var tex: Texture2D = SLAB_A if (x + y) % 2 == 0 else SLAB_B
			var pos: Vector2 = board_origin + Vector2(x, y) * tile
			var jitter := Vector2.ZERO
			var tint: Color = Color.WHITE
			var crack_tex: Texture2D = null
			var warn_stage2: bool = false

			if st == TileState.WARN:
				var prog: float = clampf(1.0 - float(info["timer"]) / maxf(float(info["duration"]), 0.01), 0.0, 1.0)
				var seed_v: float = float(info["seed"])
				if prog < 0.55:
					var amp: float = 1.1 + prog * 1.4
					jitter = Vector2(sin(_visual_time * 32.0 + seed_v) * amp, cos(_visual_time * 28.0 + seed_v) * amp * 0.6)
					tint = Color(1.0, 0.93, 0.74, 1.0)
					crack_tex = CRACK_LIGHT
				else:
					warn_stage2 = true
					var amp: float = 2.6 + (prog - 0.55) * 2.4
					jitter = Vector2(sin(_visual_time * 54.0 + seed_v) * amp, cos(_visual_time * 48.0 + seed_v) * amp * 0.7)
					var blink: float = 0.5 + 0.5 * sin(_visual_time * 26.0)
					tint = Color(1.0, 0.68 - 0.24 * blink, 0.58 - 0.22 * blink, 1.0)
					crack_tex = CRACK_HEAVY

			var draw_rect := Rect2(pos + jitter, Vector2(tile, tile))

			# 3D 浮空悬崖石板厚边：当下方格为虚空/下坠/重聚时，自动渲染 10px 立体浮岛石底！
			var below_cell := Vector2i(x, y + 1)
			var below_is_gap: bool = _tiles.has(below_cell) and int((_tiles[below_cell] as Dictionary)["state"]) in [TileState.VOID, TileState.FALLING, TileState.REFORMING]
			if below_is_gap:
				var lip_h: float = 11.0
				var lip_rect := Rect2(draw_rect.position + Vector2(2.0, tile - 3.0), Vector2(tile - 4.0, lip_h))
				var lip_col: Color = Color(0.58, 0.48, 0.38, 0.94) if (x + y) % 2 == 0 else Color(0.46, 0.56, 0.42, 0.94)
				if warn_stage2:
					lip_col = Color(0.76, 0.34, 0.28, 0.96)
				_floor_layer.draw_rect(Rect2(lip_rect.position + Vector2(2.0, lip_h - 1.0), Vector2(lip_rect.size.x - 4.0, 5.0)), Color(0.18, 0.28, 0.44, 0.24), true)
				_floor_layer.draw_rect(lip_rect, lip_col, true)
				_floor_layer.draw_rect(lip_rect, Color(0.36, 0.28, 0.22, 0.72), false, 1.4)

			_floor_layer.draw_texture_rect(tex, draw_rect, false, tint)
			if crack_tex != null:
				_floor_layer.draw_texture_rect(crack_tex, draw_rect, false)
				var border_c: Color = Color(1.0, 0.32, 0.24, 0.92) if warn_stage2 else Color(1.0, 0.74, 0.22, 0.78)
				_floor_layer.draw_rect(draw_rect.grow(-2.0), border_c, false, 2.2 if warn_stage2 else 1.6)

	# 4) 瞬间消失白闪环与碎石尘屑
	for vp: Dictionary in _vanish_pops:
		var prog: float = clampf(float(vp["life"]) / float(vp["max_life"]), 0.0, 1.0)
		var inv: float = 1.0 - prog
		var lp: Vector2 = _floor_layer.to_local(vp["pos"] as Vector2)
		var half: float = tile * (0.48 - 0.16 * prog)
		_floor_layer.draw_rect(
			Rect2(lp - Vector2(half, half), Vector2(half * 2.0, half * 2.0)),
			Color(1.0, 0.98, 0.92, 0.72 * inv * inv),
			true
		)
		_floor_layer.draw_arc(lp, tile * (0.28 + 0.34 * prog), 0.0, TAU, 16, Color(0.86, 0.96, 1.0, 0.85 * inv), 2.4 * inv, true)

	for p: Dictionary in _debris:
		var t: float = 1.0 - float(p["life"]) / float(p["max_life"])
		var lp: Vector2 = _floor_layer.to_local(p["pos"] as Vector2)
		var c: Color = p["color"] as Color
		c.a = t
		var s: float = float(p["size"]) * (0.5 + 0.5 * t)
		_floor_layer.draw_rect(Rect2(lp - Vector2(s * 0.5, s * 0.5), Vector2(s, s)), c, true)


func _draw_overlay_layer() -> void:
	if _overlay_layer == null or not _active or _board == null or _board.grid == null:
		return

	# 0) 玩家阵亡随机接管同阵营队友的金色引导光轨与聚焦光环！
	for tb: Dictionary in _takeover_beams:
		var prog: float = clampf(float(tb["life"]) / float(tb["max_life"]), 0.0, 1.0)
		var fade: float = 1.0 - prog
		var p_from: Vector2 = _overlay_layer.to_local(tb["from"] as Vector2)
		var p_to: Vector2 = _overlay_layer.to_local(tb["to"] as Vector2)
		var mid: Vector2 = (p_from + p_to) * 0.5 + Vector2(0.0, -34.0)
		var prev_pt: Vector2 = p_from
		var segs: int = 14
		for si: int in range(1, segs + 1):
			var u: float = float(si) / float(segs)
			var q0: Vector2 = p_from.lerp(mid, u)
			var q1: Vector2 = mid.lerp(p_to, u)
			var pt: Vector2 = q0.lerp(q1, u)
			_overlay_layer.draw_line(prev_pt, pt, Color(1.0, 0.90, 0.32, 0.85 * fade), 4.2 * fade, true)
			prev_pt = pt
		var orb_u: float = clampf(prog * 2.2, 0.0, 1.0)
		var orb_pt: Vector2 = p_from.lerp(mid, orb_u).lerp(mid.lerp(p_to, orb_u), orb_u)
		_overlay_layer.draw_circle(orb_pt, 10.0 * fade + 3.0, Color(1.0, 0.96, 0.62, 0.95 * fade))
		var ring_r: float = lerpf(48.0, 18.0, clampf(prog * 1.4, 0.0, 1.0))
		_overlay_layer.draw_arc(p_to, ring_r, 0.0, TAU, 28, Color(1.0, 0.88, 0.24, 0.95 * fade), 3.6, true)

	# 0.5) 玩家面朝无路空洞且对岸存在落脚浮板时，绘制虚线跨空抛物弧与绿色落点准星提示（按 SPACE 即可跃过！）
	for a: Player in _actors:
		if a == null or not is_instance_valid(a) or not a.alive or not a.is_human_controlled:
			continue
		if a.jump_active:
			continue
		var j_dir: Vector2i = a.get_sky_jump_preview_direction()
		if has_void_gap_ahead(a.grid_position, j_dir):
			var land_cell: Vector2i = find_jump_target(a.grid_position, j_dir)
			if land_cell != Vector2i(-1, -1):
				var p0: Vector2 = _overlay_layer.to_local(a.global_position)
				var p1: Vector2 = _overlay_layer.to_local(_board.grid_to_global(land_cell))
				var ctrl_pt: Vector2 = (p0 + p1) * 0.5 + Vector2(0.0, -34.0)
				var ready_now: bool = a.jump_cooldown_remaining <= 0.05
				var arc_col: Color = Color(0.32, 0.96, 0.72, 0.90) if ready_now else Color(0.95, 0.72, 0.34, 0.58)
				for di: int in range(1, 8):
					var u: float = float(di) / 8.0
					var dot_p: Vector2 = p0.lerp(ctrl_pt, u).lerp(ctrl_pt.lerp(p1, u), u)
					_overlay_layer.draw_circle(dot_p, 3.2 if ready_now else 2.4, arc_col)
				var pulse: float = 0.5 + 0.5 * sin(_visual_time * 8.0)
				_overlay_layer.draw_arc(p1, 16.0 + pulse * 3.5, 0.0, TAU, 24, arc_col, 2.6, true)
				_overlay_layer.draw_circle(p1, 5.5, Color(arc_col.r, arc_col.g, arc_col.b, 0.45))
		break

	# 1) 云伞降落/跌落云海波纹特效
	for s: Dictionary in _splashes:
		var prog: float = clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
		var lp: Vector2 = _overlay_layer.to_local(s["pos"] as Vector2)
		var c: Color = s["color"] as Color
		var r: float = lerpf(10.0, 44.0, 1.0 - pow(1.0 - prog, 2.0))
		_overlay_layer.draw_arc(lp, r, 0.0, TAU, 24, Color(c.r, c.g, c.b, 0.92 * (1.0 - prog)), 3.2 * (1.0 - prog * 0.4), true)
		for i: int in range(6):
			var ang: float = TAU * float(i) / 6.0 + prog * 1.4
			var puff_p: Vector2 = lp + Vector2(cos(ang), sin(ang)) * (r * 0.72)
			_overlay_layer.draw_circle(puff_p, 7.5 * (1.0 - prog * 0.7), Color(1.0, 1.0, 1.0, 0.75 * (1.0 - prog)))

	# 2) 棋盘正上方偏左精致波次与倒计时胶囊（避让右上角地图胶囊与中上方事件横幅）
	var board_origin: Vector2 = _overlay_layer.to_local(_board.global_position)
	var board_w: float = float(_board.grid.size.x * Constants.TILE_SIZE)
	var pill_center := Vector2(board_origin.x + 210.0, board_origin.y + 23.0)
	var solid_cnt: int = get_solid_cells().size()
	var next_drop_cnt: int = compute_wave_drop_count(solid_cnt)
	var alive_cnt: int = 0
	for a: Player in _actors:
		if a != null and is_instance_valid(a) and a.alive:
			alive_cnt += 1
	var urgent: bool = solid_cnt > 0 and next_wave_in <= 3.0 and next_wave_in > 0.0
	var label_str: String = (
		"⚠ %.1fs 后瞬隐 -%d 格(1/3) · 剩 %d 格 · 活 %d/%d" % [next_wave_in, next_drop_cnt, solid_cnt, alive_cnt, _actors.size()]
		if urgent
		else "第 %d 波 · 下次 %.1fs(-%d格) · 剩 %d 格 · 活 %d/%d" % [wave_number, next_wave_in, next_drop_cnt, solid_cnt, alive_cnt, _actors.size()]
	)
	var bw: float = 342.0
	var bh: float = 26.0
	var rect := Rect2(pill_center - Vector2(bw * 0.5, bh * 0.5), Vector2(bw, bh))
	var border_col: Color = Color(0.92, 0.30, 0.24, 0.98) if urgent else Color(0.32, 0.68, 0.96, 0.95)
	var bg_col: Color = Color(1.0, 0.95, 0.92, 0.96) if urgent else Color(0.98, 0.99, 1.0, 0.94)
	var txt_col: Color = Color(0.76, 0.16, 0.14, 1.0) if urgent else Color(0.14, 0.28, 0.44, 1.0)
	_overlay_layer.draw_rect(rect.grow(1.5), Color(0.14, 0.24, 0.36, 0.22), true)
	_overlay_layer.draw_rect(rect, bg_col, true)
	_overlay_layer.draw_rect(rect, border_col, false, 2.0)
	_overlay_layer.draw_string(
		FONT_BOLD,
		Vector2(rect.position.x, rect.position.y + 17.8),
		label_str,
		HORIZONTAL_ALIGNMENT_CENTER,
		bw,
		12,
		txt_col
	)

	# 3) 每次消失前最后 3 秒醒目脉冲倒计时徽章（3 -> 2 -> 1 -> 瞬隐 -XX 格!）
	var cd_center := Vector2(board_origin.x + board_w * 0.5, board_origin.y + 82.0)
	if _vanish_flash_remaining > 0.0 and _last_vanished_count > 0:
		var ft: float = clampf(_vanish_flash_remaining / 0.55, 0.0, 1.0)
		var fbox := Rect2(cd_center - Vector2(96.0, 19.0), Vector2(192.0, 38.0))
		_overlay_layer.draw_rect(fbox, Color(0.94, 0.28, 0.22, 0.92 * ft), true)
		_overlay_layer.draw_rect(fbox, Color(1.0, 0.94, 0.72, 0.96 * ft), false, 2.2)
		_overlay_layer.draw_string(
			FONT_BOLD,
			Vector2(fbox.position.x, fbox.position.y + 25.0),
			"瞬间消失 -%d 格！" % _last_vanished_count,
			HORIZONTAL_ALIGNMENT_CENTER,
			fbox.size.x,
			16,
			Color(1.0, 0.99, 0.95, ft)
		)
	elif solid_cnt > 0 and next_wave_in <= 3.0 and next_wave_in > 0.0:
		var step_i: int = clampi(ceili(next_wave_in), 1, 3)
		var frac: float = fposmod(next_wave_in, 1.0)
		var pop: float = 1.0 + 0.16 * pow(frac, 2.0)
		var r_badge: float = 24.0 * pop
		# 外圈倒计时扇弧 + 暖白衬底
		_overlay_layer.draw_circle(cd_center + Vector2(0.0, 2.0), r_badge + 3.0, Color(0.14, 0.10, 0.12, 0.22))
		_overlay_layer.draw_circle(cd_center, r_badge, Color(1.0, 0.98, 0.94, 0.94))
		var ring_col: Color = Color(0.92, 0.24, 0.20, 0.96) if step_i == 1 else Color(0.96, 0.54, 0.18, 0.94)
		var sweep: float = TAU * clampf(next_wave_in / 3.0, 0.0, 1.0)
		_overlay_layer.draw_arc(cd_center, r_badge, -PI * 0.5, -PI * 0.5 + sweep, 28, ring_col, 4.0, true)
		_overlay_layer.draw_string(
			FONT_BOLD,
			Vector2(cd_center.x - 24.0, cd_center.y + 9.5),
			str(step_i),
			HORIZONTAL_ALIGNMENT_CENTER,
			48.0,
			26,
			ring_col
		)
		# 下方小胶囊标注本波即将瞬隐数量（现存 1/3）
		var sub_w: float = 152.0
		var sub_rect := Rect2(cd_center + Vector2(-sub_w * 0.5, r_badge + 5.0), Vector2(sub_w, 20.0))
		_overlay_layer.draw_rect(sub_rect, Color(0.16, 0.18, 0.26, 0.78), true)
		_overlay_layer.draw_string(
			FONT_BOLD,
			Vector2(sub_rect.position.x, sub_rect.position.y + 14.2),
			"即将瞬隐 1/3 (-%d 格)" % next_drop_cnt,
			HORIZONTAL_ALIGNMENT_CENTER,
			sub_w,
			11,
			Color(1.0, 0.96, 0.84, 0.98)
		)
