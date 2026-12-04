class_name MatchController extends Control

@onready var board: Board = $Board
@onready var player: Player = $Player
@onready var bot_gpt: Bot = $BotGPT
@onready var bot_grok: Bot = $BotGrok
@onready var bot_deepseek: Bot = $BotDeepSeek
@onready var token_system: TokenSystem = $TokenSystem
@onready var gimmick_system: GimmickSystem = $GimmickSystem
@onready var pickup_system: PickupSystem = $PickupSystem
@onready var match_hud: MatchHud = $HudLayer/MatchHud

const FALLBACK_CHARACTER_ID: StringName = &"claude"
const BOT_SCENE: PackedScene = preload("res://scenes/match/bot.tscn")
static var _lineup_last_benched: Array[StringName] = []
const MAP_SELECT_SCENE: String = "res://scenes/screens/map_select_screen.tscn"
const TITLE_SCENE: String = "res://scenes/screens/title_screen.tscn"
const LEFT_HUD_RESERVED_WIDTH: float = 236.0
const CAMERA_EDGE_PAD_PX: float = 36.0
const CAMERA_MIN_ZOOM: float = 0.75
const CAMERA_MAX_ZOOM: float = 2.20
const CAMERA_FIXED_GLOBAL: bool = true

var time_limit_enabled: bool = false
var elapsed_time: float = 0.0
var _remaining_time: float = Constants.MATCH_DURATION_SECONDS
var remaining_time: float = Constants.MATCH_DURATION_SECONDS:
	get:
		return _remaining_time
	set(value):
		_remaining_time = value
		time_limit_enabled = true
var match_over: bool = false
var countdown_active: bool = false
var countdown_remaining: float = 0.0
var actors: Array[Player] = []
var sudden_death_system: SuddenDeathSystem = null
var ghost_revenge_system: GhostRevengeSystem = null
var garden_event_system: GardenEventSystem = null
var center_landmark_system: CenterLandmarkSystem = null
var market_stall_system: MarketStallSystem = null
var newyear_firecracker_system: NewYearFirecrackerSystem = null
var christmas_town_system: ChristmasTownSystem = null
var gold_rush_system: GoldRushSystem = null
var king_of_garden_system: KingOfGardenSystem = null
var sky_drop_system: SkyDropSystem = null
var boss_raid_system: BossRaidSystem = null
var player2: Player = null
var two_player_mode: bool = false
var gold_rush_mode: bool = false
var king_of_garden_mode: bool = false
var sky_drop_mode: bool = false
var boss_raid_mode: bool = false
var player_faction_id: StringName = FALLBACK_CHARACTER_ID
var player2_faction_id: StringName = &""
var faction_order: Array[StringName] = []
var sky_drop_takeover_count: int = 0
var _announced_eliminated_factions: Dictionary = {}
var _takeover_rng := RandomNumberGenerator.new()
var ghost_revenge_enabled: bool = true
var round_player_eliminations: int = 0
var _final_30_audio_started: bool = false
var _last_countdown_step: int = -1
var _returning: bool = false
var _camera: Camera2D = null
var _backdrop_rect: ColorRect = null
var _camera_focus: Vector2 = Vector2.ZERO
var _camera_initialized: bool = false
var _shake_remaining: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0
var _shake_rng := RandomNumberGenerator.new()
var _hit_stop_remaining: float = 0.0


func _ready() -> void:
	_takeover_rng.randomize()
	two_player_mode = Session.two_player_enabled
	gold_rush_mode = Session.is_gold_rush_mode()
	king_of_garden_mode = Session.is_king_of_garden_mode()
	sky_drop_mode = Session.is_sky_drop_mode()
	boss_raid_mode = Session.is_boss_raid_mode()
	_apply_lineup()
	token_system.setup(board)
	if sky_drop_mode:
		_spawn_sky_drop_squad_clones()
	for actor: Player in actors:
		actor.setup(board, token_system)
	token_system.set_actors(actors)
	gimmick_system.setup(board, token_system, actors)
	token_system.set_gimmick_system(gimmick_system)
	pickup_system.setup(board, player, actors, token_system)
	token_system.set_pickup_system(pickup_system)
	sudden_death_system = SuddenDeathSystem.new()
	sudden_death_system.name = "SuddenDeathSystem"
	add_child(sudden_death_system)
	sudden_death_system.setup(board, token_system, pickup_system, actors, gimmick_system)
	sudden_death_system.stone_landed.connect(_on_sudden_death_stone_landed)
	token_system.set_extra_danger_provider(_get_extra_danger_cells)
	ghost_revenge_system = GhostRevengeSystem.new()
	ghost_revenge_system.name = "GhostRevengeSystem"
	add_child(ghost_revenge_system)
	ghost_revenge_system.setup(board, token_system, actors, player)
	ghost_revenge_system.banner_requested.connect(_on_ghost_banner_requested)
	garden_event_system = GardenEventSystem.new()
	garden_event_system.name = "GardenEventSystem"
	add_child(garden_event_system)
	garden_event_system.setup(board, token_system, pickup_system, actors)
	garden_event_system.event_started.connect(_on_garden_event_started)
	center_landmark_system = CenterLandmarkSystem.new()
	center_landmark_system.name = "CenterLandmarkSystem"
	add_child(center_landmark_system)
	center_landmark_system.setup(board, pickup_system, token_system, actors)
	market_stall_system = MarketStallSystem.new()
	market_stall_system.name = "MarketStallSystem"
	add_child(market_stall_system)
	market_stall_system.setup(board, actors)
	if sky_drop_mode:
		time_limit_enabled = false
		ghost_revenge_enabled = false
		board.apply_sky_drop_open_arena()
		pickup_system.set_physics_process(false)
		for pc: Vector2i in pickup_system.get_pickup_cells():
			pickup_system.remove_pickup_at(pc)
		gimmick_system.set_physics_process(false)
		sudden_death_system.stop()
		ghost_revenge_system.stop()
		garden_event_system.stop()
		center_landmark_system.stop()
		market_stall_system.stop()
		sky_drop_system = SkyDropSystem.new()
		sky_drop_system.name = "SkyDropSystem"
		add_child(sky_drop_system)
		sky_drop_system.setup(board, actors)
		sky_drop_system.tiles_collapsed.connect(_on_sky_drop_collapsed)
		sky_drop_system.actor_fell.connect(_on_sky_drop_actor_fell)
	elif boss_raid_mode:
		_remaining_time = Constants.BOSS_RAID_DURATION_SECONDS
		time_limit_enabled = true
		ghost_revenge_enabled = false
		sudden_death_system.stop()
		ghost_revenge_system.stop()
		garden_event_system.stop()
		center_landmark_system.stop()
		center_landmark_system.visible = false
		market_stall_system.stop()
		boss_raid_system = BossRaidSystem.new()
		boss_raid_system.name = "BossRaidSystem"
		add_child(boss_raid_system)
		boss_raid_system.setup(board, token_system, pickup_system, actors)
		boss_raid_system.boss_defeated.connect(_on_boss_defeated)
		boss_raid_system.all_heroes_down.connect(_on_boss_all_heroes_down)
		boss_raid_system.boss_phase_changed.connect(_on_boss_phase_changed)
		boss_raid_system.boss_damaged.connect(_on_boss_damaged)
		token_system.set_boss_raid_system(boss_raid_system)
		gimmick_system.set_boss_raid_system(boss_raid_system)
	elif gold_rush_mode:
		_remaining_time = Constants.GOLD_RUSH_DURATION_SECONDS
		time_limit_enabled = true
		ghost_revenge_enabled = false
		gold_rush_system = GoldRushSystem.new()
		gold_rush_system.name = "GoldRushSystem"
		add_child(gold_rush_system)
		gold_rush_system.setup(board, token_system, actors)
	elif king_of_garden_mode:
		_remaining_time = Constants.KING_DURATION_SECONDS
		time_limit_enabled = true
		ghost_revenge_enabled = false
		king_of_garden_system = KingOfGardenSystem.new()
		king_of_garden_system.name = "KingOfGardenSystem"
		add_child(king_of_garden_system)
		king_of_garden_system.setup(board, token_system, actors)
	newyear_firecracker_system = NewYearFirecrackerSystem.new()
	newyear_firecracker_system.name = "NewYearFirecrackerSystem"
	add_child(newyear_firecracker_system)
	christmas_town_system = ChristmasTownSystem.new()
	christmas_town_system.name = "ChristmasTownSystem"
	add_child(christmas_town_system)
	if not sky_drop_mode and not boss_raid_mode:
		newyear_firecracker_system.setup(board, token_system, pickup_system, actors, gold_rush_system, king_of_garden_system)
		newyear_firecracker_system.salvo_started.connect(_on_newyear_salvo_started)
		newyear_firecracker_system.salvo_wave_detonated.connect(_on_newyear_salvo_wave)
		christmas_town_system.setup(board, token_system, pickup_system, actors, gold_rush_system, king_of_garden_system)
		christmas_town_system.sleigh_flyover_started.connect(_on_christmas_sleigh_started)
		christmas_town_system.snowball_avalanche_started.connect(_on_christmas_snowball_avalanche)
		for actor: Player in actors:
			actor.set_christmas_town_system_ref(christmas_town_system)
	if sky_drop_mode and board.grid != null:
		_place_sky_drop_squads()
	elif board.grid == null or board.grid.spawn_points.size() < 4:
		push_error("MatchController requires at least four spawn points.")
	else:
		var chosen_spawns: Array[Vector2i] = []
		if actors.size() == 2:
			# 2 人对局（双人1v1或1P+1AI）对角出生更公平！
			chosen_spawns = [board.grid.spawn_points[0], board.grid.spawn_points[3]]
		else:
			for sp_i: int in range(mini(actors.size(), board.grid.spawn_points.size())):
				chosen_spawns.append(board.grid.spawn_points[sp_i])
		for index: int in range(mini(actors.size(), chosen_spawns.size())):
			actors[index].spawn_cell = chosen_spawns[index]
			actors[index].teleport_to(chosen_spawns[index])
	if sky_drop_mode:
		for actor: Player in actors:
			actor.set_sky_drop_mode(true)
			actor.set_sky_drop_system_ref(sky_drop_system)
			actor.configure_max_health(Constants.SKY_DROP_HEALTH)
	elif boss_raid_mode:
		for actor: Player in actors:
			actor.co_op_ally_team = true
			actor.configure_max_health(Constants.BOSS_RAID_HERO_HEALTH)
	elif gold_rush_mode:
		for actor: Player in actors:
			actor.configure_max_health(Constants.GOLD_RUSH_HEALTH)
	elif king_of_garden_mode:
		for actor: Player in actors:
			actor.configure_max_health(Constants.KING_HEALTH)
	var seed_rng := RandomNumberGenerator.new()
	seed_rng.randomize()
	for actor: Player in actors:
		if not (actor is Bot) or actor.is_human_controlled:
			continue
		var bot_unit: Bot = actor as Bot
		bot_unit.configure_ai(actors, pickup_system, seed_rng.randi())
		bot_unit.set_market_stall_system(market_stall_system)
		bot_unit.set_newyear_firecracker_system(newyear_firecracker_system)
		bot_unit.set_christmas_town_system(christmas_town_system)
		if gold_rush_system != null:
			bot_unit.set_gold_rush_system(gold_rush_system)
		if king_of_garden_system != null:
			bot_unit.set_king_of_garden_system(king_of_garden_system)
		if sky_drop_system != null:
			bot_unit.set_sky_drop_system(sky_drop_system)
		if boss_raid_system != null:
			bot_unit.set_boss_raid_system(boss_raid_system)
		bot_unit.apply_difficulty(Session.bot_difficulty)
	match_hud.setup(player, actors)
	match_hud.set_player2(player2)
	match_hud.set_gold_rush_system(gold_rush_system)
	if king_of_garden_system != null:
		match_hud.set_king_of_garden_system(king_of_garden_system)
	if sky_drop_system != null:
		match_hud.set_sky_drop_system(sky_drop_system, faction_order, player_faction_id)
	if boss_raid_system != null:
		match_hud.set_boss_raid_system(boss_raid_system)
	match_hud.set_map_info(board.map_info)
	for actor: Player in actors:
		actor.eliminated.connect(_on_actor_eliminated.bind(actor))
	player.damaged.connect(_on_player_damaged)
	if player2 != null:
		player2.damaged.connect(_on_player_damaged)
	token_system.laser_fired.connect(_on_laser_fired)
	token_system.token_merged.connect(_on_token_merged)
	token_system.ultimate_cast.connect(_on_ultimate_cast)
	if not Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.connect(_on_explosion_resolved)
	if not Events.floating_text_requested.is_connected(_on_floating_text_requested):
		Events.floating_text_requested.connect(_on_floating_text_requested)
	if not Events.actor_eliminated_by.is_connected(_on_actor_eliminated_by):
		Events.actor_eliminated_by.connect(_on_actor_eliminated_by)
	_setup_backdrop()
	_setup_camera()
	match_hud.restart_requested.connect(_on_restart_requested)
	match_hud.random_map_restart_requested.connect(_on_random_map_restart_requested)
	match_hud.return_to_maps_requested.connect(_on_return_to_maps_requested)
	match_hud.return_to_title_requested.connect(_on_return_to_title_requested)
	if time_limit_enabled:
		match_hud.set_remaining_time(_remaining_time)
	else:
		match_hud.set_elapsed_time(elapsed_time, false)
	Audio.reset_sfx_combos()
	Audio.play_music(Audio.resolve_match_music(board.map_id, sky_drop_mode, boss_raid_mode))
	_begin_start_countdown()


func _begin_start_countdown() -> void:
	countdown_active = true
	countdown_remaining = Constants.MATCH_START_COUNTDOWN_SECONDS
	_last_countdown_step = -1
	for actor: Player in actors:
		actor.controls_enabled = false
	token_system.set_physics_process(false)
	gimmick_system.set_physics_process(false)
	if boss_raid_system != null:
		boss_raid_system.set_physics_process(false)
	_update_countdown_display()


func skip_start_countdown() -> void:
	if not countdown_active:
		return
	countdown_active = false
	countdown_remaining = 0.0
	for actor: Player in actors:
		if actor.alive:
			actor.controls_enabled = true
	token_system.set_physics_process(true)
	gimmick_system.set_physics_process(true)
	if boss_raid_system != null:
		boss_raid_system.set_physics_process(true)
	match_hud.hide_countdown()


func _apply_lineup() -> void:
	var selected_id: StringName = Session.selected_character_id
	if not CharacterCatalog.is_valid(selected_id):
		push_error("Session 角色无效：%s，回退 Claude。" % selected_id)
		selected_id = FALLBACK_CHARACTER_ID
	if not player.apply_character(selected_id):
		push_error("无法为玩家应用角色：%s" % selected_id)

	var all_scene_bots: Array[Bot] = [bot_gpt, bot_grok, bot_deepseek]
	var active_bots: Array[Bot] = []
	if sky_drop_mode:
		active_bots.assign(all_scene_bots)
	else:
		var desired_ai_bots: int = Session.get_effective_bot_count()
		if two_player_mode:
			active_bots.append(bot_gpt)
			var ai_pool: Array[Bot] = [bot_grok, bot_deepseek]
			for i: int in range(mini(desired_ai_bots, ai_pool.size())):
				active_bots.append(ai_pool[i])
		else:
			for i: int in range(mini(desired_ai_bots, all_scene_bots.size())):
				active_bots.append(all_scene_bots[i])

	# 彻底移除未出战的占位机器人节点，避免碰撞与空循环占用
	for scene_bot: Bot in all_scene_bots:
		if not active_bots.has(scene_bot):
			scene_bot.visible = false
			scene_bot.alive = false
			scene_bot.controls_enabled = false
			scene_bot.set_physics_process(false)
			scene_bot.set_process(false)
			if scene_bot.get_parent() != null:
				scene_bot.get_parent().remove_child(scene_bot)
			scene_bot.queue_free()

	var remaining_ids: Array[StringName] = []
	if two_player_mode:
		Session.ensure_distinct_p2_character()
		var p2_id: StringName = Session.selected_p2_character_id
		if p2_id == selected_id or not CharacterCatalog.is_valid(p2_id):
			for cid: StringName in CharacterCatalog.get_ids():
				if cid != selected_id:
					p2_id = cid
					break
		remaining_ids.append(p2_id)
		for character_id: StringName in CharacterCatalog.get_ids():
			if character_id != selected_id and character_id != p2_id:
				remaining_ids.append(character_id)
	else:
		for character_id: StringName in CharacterCatalog.get_ids():
			if character_id != selected_id:
				remaining_ids.append(character_id)
	# 6 角色公平防冷板凳轮换：
	# 1) 配置了真实大模型 API 的未选角色始终最优先出场；
	# 2) 上一局轮休坐冷板凳的角色本局优先补位，其余候选随机洗牌，确保六位伙伴（含豆包、千夏）全员高频活跃登场！
	var ai_start_idx: int = 1 if two_player_mode else 0
	var ai_slots_needed: int = maxi(active_bots.size() - ai_start_idx, 0)
	if remaining_ids.size() > ai_start_idx + 1:
		var prioritized: Array[StringName] = []
		var returning_bench: Array[StringName] = []
		var fresh_pool: Array[StringName] = []
		for idx_r: int in range(ai_start_idx, remaining_ids.size()):
			var cid_r: StringName = remaining_ids[idx_r]
			if LlmBrain.is_slot_api_ready(cid_r):
				prioritized.append(cid_r)
			elif _lineup_last_benched.has(cid_r):
				returning_bench.append(cid_r)
			else:
				fresh_pool.append(cid_r)
		var lineup_rng := RandomNumberGenerator.new()
		lineup_rng.randomize()
		for arr_to_shuffle: Array[StringName] in [returning_bench, fresh_pool]:
			for si: int in range(arr_to_shuffle.size() - 1, 0, -1):
				var sj: int = lineup_rng.randi_range(0, si)
				var tmp_id: StringName = arr_to_shuffle[si]
				arr_to_shuffle[si] = arr_to_shuffle[sj]
				arr_to_shuffle[sj] = tmp_id
		var rebuilt: Array[StringName] = []
		for pre_i: int in range(ai_start_idx):
			rebuilt.append(remaining_ids[pre_i])
		rebuilt.append_array(prioritized)
		rebuilt.append_array(returning_bench)
		rebuilt.append_array(fresh_pool)
		remaining_ids = rebuilt
		_lineup_last_benched.clear()
		for b_idx: int in range(ai_start_idx + ai_slots_needed, remaining_ids.size()):
			_lineup_last_benched.append(remaining_ids[b_idx])
	if remaining_ids.size() < active_bots.size():
		push_error(
			"角色目录不足以组成出战阵容：需 %d 个角色，仅有 %d 个。"
			% [active_bots.size(), remaining_ids.size()]
		)
	for index: int in range(mini(remaining_ids.size(), active_bots.size())):
		if not active_bots[index].apply_character(remaining_ids[index]):
			push_error("无法为机器人应用角色：%s" % remaining_ids[index])

	actors.clear()
	actors.append(player)
	for ab: Bot in active_bots:
		actors.append(ab)

	player_faction_id = player.character_id
	player2 = bot_gpt if (two_player_mode and active_bots.has(bot_gpt)) else null
	player2_faction_id = player2.character_id if player2 != null else &""
	faction_order.clear()
	for actor: Player in actors:
		faction_order.append(actor.character_id)
	player.squad_index = 1
	player.is_allied_to_player = true
	player.configure_player_slot(1, two_player_mode)
	player.set_human_controlled(true, false)
	for b_unit: Bot in active_bots:
		b_unit.squad_index = 1
		b_unit.is_allied_to_player = (b_unit.character_id == player_faction_id)
		if two_player_mode and b_unit == player2:
			b_unit.configure_player_slot(2, true)
			b_unit.set_human_controlled(true, false)
		else:
			b_unit.configure_player_slot(0, two_player_mode)
			b_unit.set_human_controlled(false, false)


func _spawn_sky_drop_squad_clones() -> void:
	# 落板求生 16 人阵营战：4 大 AI 形象各自扩编至 4 人（1 名领队 + 3 名同形象分身 = 16 人）
	var squad_size: int = Constants.SKY_DROP_SQUAD_SIZE
	for faction_id: StringName in faction_order:
		for member_idx: int in range(2, squad_size + 1):
			var clone: Bot = BOT_SCENE.instantiate() as Bot
			clone.name = "Squad_%s_%d" % [String(faction_id), member_idx]
			clone.character_id = faction_id
			add_child(clone)
			clone.apply_character(faction_id)
			clone.squad_index = member_idx
			clone.is_allied_to_player = (faction_id == player_faction_id)
			clone.set_human_controlled(false, false)
			actors.append(clone)


func _place_sky_drop_squads() -> void:
	var w: int = board.grid.size.x
	var h: int = board.grid.size.y
	# 四大阵营对称分布于四象限 2×2 间隔方阵，每名成员间隔 2 格不拥挤
	var quad_slots: Array[Array] = [
		[Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)],
		[Vector2i(w - 3, 2), Vector2i(w - 5, 2), Vector2i(w - 3, 4), Vector2i(w - 5, 4)],
		[Vector2i(2, h - 3), Vector2i(4, h - 3), Vector2i(2, h - 5), Vector2i(4, h - 5)],
		[Vector2i(w - 3, h - 3), Vector2i(w - 5, h - 3), Vector2i(w - 3, h - 5), Vector2i(w - 5, h - 5)],
	]
	var faction_slot_cursor: Dictionary = {}
	for f_idx: int in range(faction_order.size()):
		faction_slot_cursor[faction_order[f_idx]] = 0
	for actor: Player in actors:
		var f_idx: int = faction_order.find(actor.character_id)
		if f_idx < 0:
			f_idx = 0
		var used: int = int(faction_slot_cursor.get(actor.character_id, 0))
		var slots: Array = quad_slots[f_idx % quad_slots.size()]
		var cell: Vector2i = slots[used % slots.size()] as Vector2i
		faction_slot_cursor[actor.character_id] = used + 1
		actor.spawn_cell = cell
		actor.teleport_to(cell)


func _process(delta: float) -> void:
	if _hit_stop_remaining > 0.0:
		var real_dt: float = delta / maxf(Engine.time_scale, 0.05)
		_hit_stop_remaining = maxf(_hit_stop_remaining - real_dt, 0.0)
		if _hit_stop_remaining <= 0.0:
			Engine.time_scale = 1.0
	if _camera == null:
		return
	if _shake_remaining <= 0.0:
		_camera.offset = Vector2.ZERO
		return
	_shake_remaining = maxf(_shake_remaining - delta, 0.0)
	var ratio: float = _shake_remaining / maxf(_shake_duration, 0.001)
	var amplitude: float = _shake_strength * ratio
	_camera.offset = Vector2(
		_shake_rng.randf_range(-amplitude, amplitude),
		_shake_rng.randf_range(-amplitude, amplitude)
	)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.disconnect(_on_explosion_resolved)
	if Events.floating_text_requested.is_connected(_on_floating_text_requested):
		Events.floating_text_requested.disconnect(_on_floating_text_requested)
	if Events.actor_eliminated_by.is_connected(_on_actor_eliminated_by):
		Events.actor_eliminated_by.disconnect(_on_actor_eliminated_by)


func _on_floating_text_requested(world_position: Vector2, text: String, color: Color) -> void:
	var popup := FloatingText.new()
	add_child(popup)
	popup.setup(text, color, world_position)


func _setup_backdrop() -> void:
	var bg_layer := CanvasLayer.new()
	bg_layer.name = "BackdropLayer"
	bg_layer.layer = -10
	add_child(bg_layer)

	_backdrop_rect = ColorRect.new()
	_backdrop_rect.name = "BackdropFill"
	_backdrop_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_col: Color = Color(0.875, 0.945, 0.930)
	if sky_drop_mode:
		bg_col = Color(0.845, 0.920, 0.985)
	elif board != null and board.map_info.has("backdrop_color") and board.map_info["backdrop_color"] is Color:
		bg_col = board.map_info["backdrop_color"] as Color
	_backdrop_rect.color = bg_col
	bg_layer.add_child(_backdrop_rect)
	_backdrop_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _setup_camera() -> void:
	_shake_rng.randomize()
	_camera = Camera2D.new()
	_camera.name = "MatchCamera"
	_camera.anchor_mode = Camera2D.ANCHOR_MODE_DRAG_CENTER
	_camera.enabled = true
	add_child(_camera)
	_camera_initialized = false
	_update_camera(0.0)


func _get_camera_target_world() -> Vector2:
	if board == null or board.grid == null:
		return Vector2(640.0, 400.0)
	if player != null and is_instance_valid(player):
		if player.alive:
			return player.global_position
		if ghost_revenge_system != null and ghost_revenge_system.has_player_ghost():
			return player.global_position
	var board_size: Vector2 = Vector2(board.grid.size) * float(Constants.TILE_SIZE)
	return board.global_position + board_size * 0.5


func _compute_responsive_zoom(vp_size: Vector2) -> float:
	if board == null or board.grid == null:
		return 1.0
	var board_px: Vector2 = Vector2(board.grid.size) * float(Constants.TILE_SIZE)
	var play_w: float = maxf(vp_size.x - LEFT_HUD_RESERVED_WIDTH - CAMERA_EDGE_PAD_PX, 320.0)
	var play_h: float = maxf(vp_size.y - CAMERA_EDGE_PAD_PX, 320.0)
	var zoom_x: float = play_w / maxf(board_px.x, 1.0)
	var zoom_y: float = play_h / maxf(board_px.y, 1.0)
	return clampf(minf(zoom_x, zoom_y), CAMERA_MIN_ZOOM, CAMERA_MAX_ZOOM)


func _update_camera(_delta: float) -> void:
	if _camera == null or board == null or board.grid == null:
		return
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 800.0)
	if vp_size.x < 100.0 or vp_size.y < 100.0:
		vp_size = Vector2(1280.0, 800.0)

	# 固定全局视角：始终完整呈现 17×15 全盘战局，绝不随角色移动偏移缩放；自适应任意窗口/全屏比例。
	var zoom_val: float = _compute_responsive_zoom(vp_size)
	_camera.zoom = Vector2(zoom_val, zoom_val)

	var board_origin: Vector2 = board.global_position
	var board_px: Vector2 = Vector2(board.grid.size) * float(Constants.TILE_SIZE)
	var board_center: Vector2 = board_origin + board_px * 0.5
	var hud_shift_world: float = (LEFT_HUD_RESERVED_WIDTH * 0.5) / zoom_val
	_camera_focus = board_center
	_camera_initialized = true
	_camera.position = Vector2(board_center.x - hud_shift_world, board_center.y)


func _trigger_shake(strength: float, duration: float) -> void:
	if match_over or _camera == null:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_remaining = maxf(_shake_remaining, duration)


func _trigger_hit_stop(duration: float = Constants.HIT_STOP_SECONDS) -> void:
	if match_over or DisplayServer.get_name() == "headless":
		return
	_hit_stop_remaining = maxf(_hit_stop_remaining, duration)
	Engine.time_scale = 0.08


func _on_explosion_resolved(_cells: Array[Vector2i]) -> void:
	_trigger_shake(2.5, 0.14)


func _on_player_damaged() -> void:
	_trigger_shake(5.2, 0.22)
	if match_hud != null:
		match_hud.flash_damage_vignette()


func _on_laser_fired(_cells: Array[Vector2i]) -> void:
	_trigger_shake(3.5, 0.16)


func _on_token_merged(_cell: Vector2i) -> void:
	_trigger_shake(4.2, 0.20)
	_trigger_hit_stop(Constants.HIT_STOP_SECONDS * 0.85)


func _on_ultimate_cast(_actor: Node2D) -> void:
	_trigger_shake(4.8, 0.22)
	_trigger_hit_stop(Constants.HIT_STOP_SECONDS)


func _on_ghost_banner_requested(text: String, color: Color) -> void:
	if not match_over and match_hud != null:
		match_hud.show_event_banner(text, color)


func _on_garden_event_started(event_type: int, banner_text: String, banner_color: Color) -> void:
	if match_over:
		return
	if match_hud != null:
		match_hud.show_event_banner(banner_text, banner_color)
	if event_type == GardenEventSystem.EventType.GOLDEN_AIRDROP or event_type == GardenEventSystem.EventType.COMPUTE_OVERLOAD:
		_trigger_shake(3.4, 0.18)


func _on_actor_eliminated_by(victim: Node2D, attacker: Node2D, _via_ghost: bool) -> void:
	if match_over:
		return
	if attacker == player and victim != player:
		round_player_eliminations += 1
	if attacker is Player and attacker != victim and is_instance_valid(attacker):
		(attacker as Player).add_ultimate_charge(Constants.ULTIMATE_HIT_CHARGE)
	if not sky_drop_mode:
		_trigger_hit_stop(Constants.HIT_STOP_SECONDS)
	if gold_rush_mode and gold_rush_system != null and victim is Player:
		gold_rush_system.on_actor_eliminated(victim as Player, attacker)
		return
	if king_of_garden_mode and king_of_garden_system != null and victim is Player:
		king_of_garden_system.on_actor_eliminated(victim as Player, attacker)
		return
	if (
		ghost_revenge_enabled
		and ghost_revenge_system != null
		and attacker is Player
		and attacker != victim
		and ghost_revenge_system.has_ghost(attacker as Player)
	):
		var victim_cell: Vector2i = (victim as Player).grid_position if victim is Player else Vector2i(-1, -1)
		ghost_revenge_system.revive_ghost(attacker as Player, victim_cell)


func _on_sudden_death_stone_landed(_cell: Vector2i) -> void:
	_trigger_shake(2.2, 0.12)


func _get_extra_danger_cells() -> Dictionary:
	var combined: Dictionary = {}
	if sudden_death_system != null:
		for k: Variant in sudden_death_system.get_warning_cells().keys():
			combined[k] = sudden_death_system.get_warning_cells()[k]
	if newyear_firecracker_system != null and newyear_firecracker_system.is_active():
		var ny_warn: Dictionary = newyear_firecracker_system.get_warning_cells()
		for k: Variant in ny_warn.keys():
			var t: float = float(ny_warn[k])
			if not combined.has(k) or t < float(combined[k]):
				combined[k] = t
	if christmas_town_system != null and christmas_town_system.is_active():
		var cm_warn: Dictionary = christmas_town_system.get_warning_cells()
		for k: Variant in cm_warn.keys():
			var t: float = float(cm_warn[k])
			if not combined.has(k) or t < float(combined[k]):
				combined[k] = t
	if sky_drop_system != null and sky_drop_system.is_active():
		var sd_warn: Dictionary = sky_drop_system.get_warning_cells()
		for k: Variant in sd_warn.keys():
			var t: float = float(sd_warn[k])
			if not combined.has(k) or t < float(combined[k]):
				combined[k] = t
	if boss_raid_system != null and boss_raid_system.is_active():
		var br_warn: Dictionary = boss_raid_system.get_danger_cells()
		for k: Variant in br_warn.keys():
			var t: float = float(br_warn[k])
			if not combined.has(k) or t < float(combined[k]):
				combined[k] = t
	return combined


func _on_boss_defeated(_mvp_actor: Player) -> void:
	if match_over:
		return
	_trigger_shake(6.0, 0.35)
	_trigger_hit_stop(0.06)
	end_match(MatchHud.Result.VICTORY)


func _on_boss_all_heroes_down() -> void:
	if match_over:
		return
	end_match(MatchHud.Result.DEFEAT)


func _on_boss_phase_changed(_new_phase: int, banner_text: String) -> void:
	if match_over:
		return
	_trigger_shake(5.0, 0.25)
	if match_hud != null:
		match_hud.show_event_banner(banner_text, Color(0.84, 0.22, 0.22, 0.96))


func _on_boss_damaged(amount: int, _current_hp: int, _max_hp: int) -> void:
	if not match_over:
		_trigger_shake(4.2 if amount >= 180 else 2.2, 0.16 if amount >= 180 else 0.10)


func _on_sky_drop_collapsed(_cells: Array[Vector2i]) -> void:
	if not match_over:
		_trigger_shake(2.4, 0.12)


func _on_sky_drop_actor_fell(_actor: Player, _cell: Vector2i) -> void:
	if not match_over:
		_trigger_shake(3.6, 0.18)


func _on_newyear_salvo_started(_igniter: Player, _total_cells: int) -> void:
	if match_over:
		return
	if match_hud != null:
		match_hud.show_event_banner("新春鞭炮大齐鸣！注意躲避随后抢红包雨！", Color(0.88, 0.22, 0.18, 0.96))
	_trigger_shake(4.0, 0.22)


func _on_newyear_salvo_wave(_cells: Array[Vector2i]) -> void:
	if not match_over:
		_trigger_shake(3.0, 0.14)


func _on_christmas_sleigh_started(_gift_count: int) -> void:
	if match_over:
		return
	if match_hud != null:
		match_hud.show_event_banner("圣诞老人雪橇飞过！抢先站位空中接礼盒！", Color(0.20, 0.56, 0.86, 0.96))


func _on_christmas_snowball_avalanche(_caster: Player, _snowball_count: int) -> void:
	if match_over:
		return
	if match_hud != null:
		match_hud.show_event_banner("星愿圣诞树点亮！四向巨型滚雪球出击！", Color(0.18, 0.52, 0.84, 0.96))
	_trigger_shake(4.0, 0.22)


func _physics_process(delta: float) -> void:
	# 与角色 60Hz 物理步进严格同频更新跟随相机，彻底消除角色移动微抖动。
	_update_camera(delta)
	if match_over:
		return
	if countdown_active:
		countdown_remaining = maxf(0.0, countdown_remaining - delta)
		if countdown_remaining <= 0.0:
			countdown_active = false
			for actor: Player in actors:
				if actor.alive:
					actor.controls_enabled = true
			token_system.set_physics_process(true)
			gimmick_system.set_physics_process(true)
			if boss_raid_system != null:
				boss_raid_system.set_physics_process(true)
			Audio.play_sfx(&"round_start")
			match_hud.show_countdown_go()
		else:
			_update_countdown_display()
		return
	elapsed_time += delta
	if time_limit_enabled:
		_remaining_time = maxf(0.0, _remaining_time - delta)
		match_hud.set_remaining_time(_remaining_time)
		var sd_threshold: float = (
			Constants.GOLD_RUSH_DOUBLE_TIME_SECONDS
			if (gold_rush_mode or king_of_garden_mode)
			else Constants.SUDDEN_DEATH_START_SECONDS
		)
		if not _final_30_audio_started and _remaining_time <= sd_threshold:
			_start_sudden_death()
		if _remaining_time == 0.0:
			if boss_raid_mode:
				end_match(MatchHud.Result.DEFEAT)
			elif gold_rush_mode and gold_rush_system != null:
				var gr_res: int = gold_rush_system.evaluate_player_result(player)
				if two_player_mode and player2 != null and gr_res != MatchHud.Result.VICTORY:
					gr_res = gold_rush_system.evaluate_player_result(player2)
				end_match(gr_res)
			elif king_of_garden_mode and king_of_garden_system != null:
				var kg_res: int = king_of_garden_system.evaluate_player_result(player)
				if two_player_mode and player2 != null and kg_res != MatchHud.Result.VICTORY:
					kg_res = king_of_garden_system.evaluate_player_result(player2)
				end_match(kg_res)
			else:
				var player_is_last_survivor: bool = (player.alive or (two_player_mode and player2 != null and player2.alive)) and _living_actor_count() == 1
				end_match(MatchHud.Result.VICTORY if player_is_last_survivor else MatchHud.Result.DRAW)
	else:
		if not sky_drop_mode and not _final_30_audio_started and elapsed_time >= Constants.SUDDEN_DEATH_ELAPSED_SECONDS:
			_start_sudden_death()
		match_hud.set_elapsed_time(elapsed_time, _final_30_audio_started)
	if garden_event_system != null and match_hud != null:
		match_hud.set_garden_event_status(
			garden_event_system.get_hud_status_text(),
			garden_event_system.get_hud_status_color()
		)


func _update_countdown_display() -> void:
	var step_duration: float = Constants.MATCH_START_COUNTDOWN_SECONDS / 3.0
	var step_number: int = clampi(ceili(countdown_remaining / step_duration), 1, 3)
	if step_number != _last_countdown_step:
		_last_countdown_step = step_number
		match_hud.show_countdown_step(str(step_number))
		Audio.play_sfx(&"ui_hover")


func _start_sudden_death() -> void:
	if _final_30_audio_started:
		return
	_final_30_audio_started = true
	Audio.play_music(&"final_30")
	Audio.play_sfx(&"last_30_warning")
	if gold_rush_mode and gold_rush_system != null:
		# 淘金战不落石缩圈，最后 20 秒纯粹开启双倍积分狂欢冲刺！
		gold_rush_system.activate_double_points()
		match_hud.show_event_banner(
			"最后 20 秒！双倍积分 ×2 狂欢冲刺！",
			Color(0.92, 0.62, 0.18, 0.96)
		)
	elif king_of_garden_mode and king_of_garden_system != null:
		king_of_garden_system.activate_double_points()
		match_hud.show_event_banner(
			"最后 20 秒！双倍王座积分 ×2 决胜时刻！",
			Color(0.68, 0.36, 0.86, 0.96)
		)
	elif boss_raid_mode:
		# Boss 合作突袭最后 30 秒不落石，提醒小队全力收尾！
		match_hud.show_event_banner(
			"最后 30 秒！全队全力输出击倒 Boss！",
			Color(0.88, 0.24, 0.22, 0.96)
		)
	else:
		if sudden_death_system != null:
			sudden_death_system.start()
		match_hud.show_sudden_death_banner()


func end_match(result: int) -> void:
	if result != MatchHud.Result.VICTORY and result != MatchHud.Result.DEFEAT and result != MatchHud.Result.DRAW:
		push_error("MatchController received an invalid match result.")
		return
	if match_over:
		return
	match_over = true
	_shake_remaining = 0.0
	if _camera != null:
		_camera.offset = Vector2.ZERO
	for actor: Player in actors:
		actor.controls_enabled = false
	token_system.set_physics_process(false)
	gimmick_system.set_physics_process(false)
	pickup_system.set_physics_process(false)
	if sudden_death_system != null:
		sudden_death_system.stop()
	if ghost_revenge_system != null:
		ghost_revenge_system.stop()
	if garden_event_system != null:
		garden_event_system.stop()
	if center_landmark_system != null:
		center_landmark_system.stop()
	if market_stall_system != null:
		market_stall_system.stop()
	if newyear_firecracker_system != null:
		newyear_firecracker_system.stop()
	if christmas_town_system != null:
		christmas_town_system.stop()
	if gold_rush_system != null:
		gold_rush_system.stop()
	if king_of_garden_system != null:
		king_of_garden_system.stop()
	if sky_drop_system != null:
		sky_drop_system.stop()
	if boss_raid_system != null:
		boss_raid_system.set_physics_process(false)
	LlmBrain.cancel_all_match_requests()
	Engine.time_scale = 1.0
	_hit_stop_remaining = 0.0
	set_physics_process(false)
	Session.record_match_result(result == MatchHud.Result.VICTORY, round_player_eliminations)
	var stats_line: String = "本局淘汰 %d  ·  总胜场 %d / %d  ·  连胜 %d（最高 %d）" % [
		round_player_eliminations,
		Session.wins,
		Session.matches_played,
		Session.win_streak,
		Session.best_win_streak,
	]
	var custom_message: String = ""
	if boss_raid_mode and boss_raid_system != null:
		custom_message = _build_boss_raid_summary(result)
	elif gold_rush_mode and gold_rush_system != null:
		custom_message = gold_rush_system.build_leaderboard_summary()
	elif king_of_garden_mode and king_of_garden_system != null:
		custom_message = king_of_garden_system.build_leaderboard_summary()
	elif sky_drop_mode:
		custom_message = _build_sky_drop_summary(result)
	elif two_player_mode and result == MatchHud.Result.VICTORY:
		if player.alive and (player2 == null or not player2.alive):
			custom_message = "1P（%s）夺得本局胜利！" % _get_faction_display_name(player.character_id)
		elif player2 != null and player2.alive:
			custom_message = "2P（%s）夺得本局胜利！" % _get_faction_display_name(player2.character_id)
	match_hud.show_result(result, stats_line, custom_message)
	if result == MatchHud.Result.VICTORY:
		Audio.play_music(&"victory")
	else:
		Audio.play_music(&"draw")


func get_faction_alive_actors(faction_id: StringName) -> Array[Player]:
	var out: Array[Player] = []
	for actor: Player in actors:
		if actor != null and is_instance_valid(actor) and actor.alive and actor.character_id == faction_id:
			out.append(actor)
	return out


func get_faction_alive_count(faction_id: StringName) -> int:
	return get_faction_alive_actors(faction_id).size()


func get_alive_faction_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for fid: StringName in faction_order:
		if get_faction_alive_count(fid) > 0:
			out.append(fid)
	return out


func _get_faction_display_name(faction_id: StringName) -> String:
	var info: Dictionary = CharacterCatalog.get_info(faction_id)
	return String(info.get("display_name", String(faction_id)))


func _build_sky_drop_summary(result: int) -> String:
	var p_name: String = _get_faction_display_name(player_faction_id)
	var p_alive: int = get_faction_alive_count(player_faction_id)
	if result == MatchHud.Result.VICTORY:
		return "%s 阵营笑傲云海（存活 %d / %d 人）！本局触发 %d 次阵亡随机接管。" % [
			p_name, p_alive, Constants.SKY_DROP_SQUAD_SIZE, sky_drop_takeover_count
		]
	if result == MatchHud.Result.DRAW:
		return "四大阵营同归于尽！共触发 %d 次阵亡接管。" % sky_drop_takeover_count
	var alive_names: Array[String] = []
	for fid: StringName in get_alive_faction_ids():
		alive_names.append("%s(%d人)" % [_get_faction_display_name(fid), get_faction_alive_count(fid)])
	return "%s 阵营全员阵亡（共接管 %d 次）。剩余存活阵营：%s" % [
		p_name, sky_drop_takeover_count, "、".join(alive_names) if not alive_names.is_empty() else "无"
	]


func _attempt_sky_drop_takeover(fallen_player: Player) -> bool:
	var old_pos: Vector2 = fallen_player.global_position
	if fallen_player.damaged.is_connected(_on_player_damaged):
		fallen_player.damaged.disconnect(_on_player_damaged)
	fallen_player.set_human_controlled(false, false)

	var survivors: Array[Player] = get_faction_alive_actors(player_faction_id)
	if survivors.is_empty():
		return false

	var next_host: Player = survivors[_takeover_rng.randi_range(0, survivors.size() - 1)]
	player = next_host
	player.configure_player_slot(1, two_player_mode)
	player.set_human_controlled(true, true)
	if player is Bot:
		(player as Bot)._path.clear()
		(player as Bot)._decision_remaining = 0.0
	if not player.damaged.is_connected(_on_player_damaged):
		player.damaged.connect(_on_player_damaged)
	sky_drop_takeover_count += 1
	if match_hud != null:
		match_hud.rebind_active_player(player)
		match_hud.show_event_banner(
			"本体阵亡！随机接管 %s #%d（阵营剩余 %d / %d）" % [
				_get_faction_display_name(player_faction_id),
				player.squad_index,
				survivors.size(),
				Constants.SKY_DROP_SQUAD_SIZE,
			],
			Color(0.18, 0.56, 0.86, 0.96)
		)
	if sky_drop_system != null:
		sky_drop_system.spawn_takeover_beam(old_pos, player.global_position, player._accent_color)
	Audio.play_sfx(&"portal")
	Events.floating_text_requested.emit(
		player.global_position + Vector2(0.0, -34.0),
		"★ 接管 #%d (剩 %d人)" % [player.squad_index, survivors.size()],
		Color(1.0, 0.88, 0.24)
	)
	return true


func _build_boss_raid_summary(result: int) -> String:
	if boss_raid_system == null:
		return ""
	var b_name: String = boss_raid_system.boss_name
	var ranked: Array[Player] = boss_raid_system.get_ranked_heroes()
	var mvp_name: String = _get_faction_display_name(ranked[0].character_id) if not ranked.is_empty() else "小队"
	var mvp_dmg: int = boss_raid_system.get_damage_for(ranked[0]) if not ranked.is_empty() else 0
	if result == MatchHud.Result.VICTORY:
		return "★ 成功讨伐「%s」！输出 MVP：%s（%d 伤害），全队救援 %d 次！" % [b_name, mvp_name, mvp_dmg, boss_raid_system.total_rescues]
	return "未能击倒「%s」（剩余 %d / %d HP），本局最高输出：%s（%d 伤害）。" % [
		b_name, boss_raid_system.current_hp, boss_raid_system.max_hp, mvp_name, mvp_dmg
	]


func _attempt_sky_drop_takeover_for_p2(fallen_p2: Player) -> bool:
	var old_pos: Vector2 = fallen_p2.global_position
	if fallen_p2.damaged.is_connected(_on_player_damaged):
		fallen_p2.damaged.disconnect(_on_player_damaged)
	fallen_p2.set_human_controlled(false, false)
	var survivors: Array[Player] = get_faction_alive_actors(player2_faction_id)
	if survivors.is_empty():
		return false
	var next_host: Player = survivors[_takeover_rng.randi_range(0, survivors.size() - 1)]
	player2 = next_host
	player2.configure_player_slot(2, true)
	player2.set_human_controlled(true, true)
	if player2 is Bot:
		(player2 as Bot)._path.clear()
		(player2 as Bot)._decision_remaining = 0.0
	if not player2.damaged.is_connected(_on_player_damaged):
		player2.damaged.connect(_on_player_damaged)
	if match_hud != null:
		match_hud.set_player2(player2)
		match_hud.show_event_banner(
			"2P 阵亡！随机接管 %s #%d（阵营剩余 %d / %d）" % [
				_get_faction_display_name(player2_faction_id),
				player2.squad_index,
				survivors.size(),
				Constants.SKY_DROP_SQUAD_SIZE,
			],
			Color(0.20, 0.56, 0.88, 0.96)
		)
	if sky_drop_system != null:
		sky_drop_system.spawn_takeover_beam(old_pos, player2.global_position, Color(0.32, 0.82, 1.0))
	Audio.play_sfx(&"portal")
	return true


func _on_actor_eliminated(actor: Player) -> void:
	if boss_raid_mode and not match_over and boss_raid_system != null:
		boss_raid_system.handle_hero_downed(actor)
		return
	if sky_drop_mode and not match_over:
		if actor == player:
			_attempt_sky_drop_takeover(actor)
		elif two_player_mode and actor == player2:
			_attempt_sky_drop_takeover_for_p2(actor)
		var fid: StringName = actor.character_id
		if get_faction_alive_count(fid) == 0 and not _announced_eliminated_factions.has(fid):
			_announced_eliminated_factions[fid] = true
			if fid != player_faction_id and (not two_player_mode or fid != player2_faction_id):
				round_player_eliminations += 1
				var rem_factions: int = get_alive_faction_ids().size()
				if match_hud != null and rem_factions > 1:
					match_hud.show_event_banner(
						"⚡ %s 阵营全员阵亡！（场上剩余 %d 阵营）" % [_get_faction_display_name(fid), rem_factions],
						Color(0.86, 0.34, 0.24, 0.95)
					)
	call_deferred("_evaluate_eliminations", actor)


func _evaluate_eliminations(eliminated_actor: Player = null) -> void:
	if match_over or gold_rush_mode or king_of_garden_mode or boss_raid_mode:
		return
	if sky_drop_mode:
		var alive_factions: Array[StringName] = get_alive_faction_ids()
		var p1_alive: bool = get_faction_alive_count(player_faction_id) > 0
		var p2_alive: bool = two_player_mode and player2_faction_id != &"" and get_faction_alive_count(player2_faction_id) > 0
		if not p1_alive and not p2_alive:
			end_match(MatchHud.Result.DRAW if alive_factions.is_empty() else MatchHud.Result.DEFEAT)
		elif alive_factions.size() == 1 and (alive_factions[0] == player_faction_id or (two_player_mode and alive_factions[0] == player2_faction_id)):
			end_match(MatchHud.Result.VICTORY)
		return
	var living_count: int = _living_actor_count()
	var any_human_alive: bool = player.alive or (two_player_mode and player2 != null and player2.alive)
	if not any_human_alive:
		# 只要场上仍有 2 名及以上存活对手，玩家就一直保持复仇幽灵状态直至淘汰对手复活或决出胜者。
		if ghost_revenge_enabled and ghost_revenge_system != null and living_count >= 2:
			if not player.alive and not ghost_revenge_system.has_player_ghost():
				ghost_revenge_system.spawn_ghost(player)
			if (
				eliminated_actor != null
				and eliminated_actor != player
				and not eliminated_actor.alive
			):
				ghost_revenge_system.spawn_ghost(eliminated_actor)
			return
		end_match(MatchHud.Result.DRAW if living_count == 0 else MatchHud.Result.DEFEAT)
	elif living_count == 1:
		end_match(MatchHud.Result.VICTORY)
	elif (
		ghost_revenge_enabled
		and ghost_revenge_system != null
		and eliminated_actor != null
		and not eliminated_actor.alive
		and living_count >= 2
	):
		ghost_revenge_system.spawn_ghost(eliminated_actor)


func _living_actor_count() -> int:
	var count: int = 0
	for actor: Player in actors:
		if actor.alive:
			count += 1
	return count


func pick_random_other_map(current_id: StringName) -> StringName:
	var candidates: Array[StringName] = []
	for map_id: StringName in Session.VALID_MAP_IDS:
		if map_id != current_id:
			candidates.append(map_id)
	if candidates.is_empty():
		return current_id
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _on_restart_requested() -> void:
	get_tree().call_deferred("reload_current_scene")


func _on_random_map_restart_requested() -> void:
	var current_id: StringName = board.map_id if board != null else Session.selected_map_id
	var next_map_id: StringName = pick_random_other_map(current_id)
	Session.set_selected_map(next_map_id)
	get_tree().paused = false
	get_tree().call_deferred("reload_current_scene")


func _on_return_to_maps_requested() -> void:
	_change_scene(MAP_SELECT_SCENE)


func _on_return_to_title_requested() -> void:
	_change_scene(TITLE_SCENE)


func _change_scene(scene_path: String) -> void:
	if _returning:
		return
	_returning = true
	get_tree().paused = false
	get_tree().call_deferred("change_scene_to_file", scene_path)