class_name MarketStallSystem
extends Node2D

signal promo_started(stall_index: int, offer_label: String)
signal promo_claimed(stall_index: int, actor: Player, offer_label: String)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

const THEME_SHOP_NAMES: Dictionary = {
	&"garden": ["鲜花茶铺", "阳光花坊"],
	&"rose": ["蔷薇甜品铺", "粉玫瑰果茶"],
	&"nursery": ["嫩芽玻璃亭", "花露育苗铺"],
	&"starleaf": ["星叶祈愿亭", "微光星茶铺"],
	&"newyear": ["冰糖葫芦铺", "年糕灯笼坊"],
	&"christmas": ["热可可小屋", "姜饼糖果铺"],
}

var _board: Board = null
var _actors: Array[Player] = []
var _active: bool = false
var _theme_id: StringName = &"garden"
var _rng := RandomNumberGenerator.new()

var next_promo_in: float = Constants.MARKET_STALL_FIRST_PROMO_SECONDS
var active_stall_index: int = -1
var active_promo_remaining: float = 0.0
var active_offer_kind: int = 0
var active_offer_label: String = ""
var active_offer_color: Color = Color(1.0, 0.84, 0.34)
var total_claimed_count: int = 0
var _visual_time: float = 0.0


func _ready() -> void:
	z_index = 26
	set_physics_process(false)
	set_process(false)


func setup(board: Board, actors: Array[Player]) -> void:
	_board = board
	_actors = actors
	_rng.randomize()
	_theme_id = StringName(_board.map_info.get("tile_theme", &"garden")) if _board != null else &"garden"
	next_promo_in = Constants.MARKET_STALL_FIRST_PROMO_SECONDS
	active_stall_index = -1
	active_promo_remaining = 0.0
	active_offer_label = ""
	total_claimed_count = 0
	_visual_time = 0.0
	_sync_board_promo()
	_active = true
	set_physics_process(true)
	set_process(true)
	queue_redraw()


func stop() -> void:
	_active = false
	active_stall_index = -1
	active_promo_remaining = 0.0
	_sync_board_promo()
	set_physics_process(false)
	set_process(false)
	queue_redraw()


func get_active_promo_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if active_stall_index < 0 or _board == null or _board.grid == null:
		return cells
	var stalls: Array[Dictionary] = _board.grid.get_side_buildings()
	if active_stall_index >= stalls.size():
		return cells
	var spec: Dictionary = stalls[active_stall_index]
	var origin: Vector2i = spec["origin"] as Vector2i
	var bsize: Vector2i = spec["size"] as Vector2i
	for dx: int in range(bsize.x):
		var front_cell: Vector2i = origin + Vector2i(dx, bsize.y)
		if _board.grid.is_walkable(front_cell):
			cells.append(front_cell)
	return cells


func trigger_promo_now(forced_stall_index: int = -1, forced_offer_kind: int = -1) -> bool:
	if _board == null or _board.grid == null:
		return false
	var stalls: Array[Dictionary] = _board.grid.get_side_buildings()
	if stalls.is_empty():
		return false

	var valid_indices: Array[int] = []
	for i: int in range(stalls.size()):
		if _is_stall_intact(stalls[i]):
			valid_indices.append(i)
	if valid_indices.is_empty():
		return false

	var chosen: int = forced_stall_index
	if chosen < 0 or not valid_indices.has(chosen):
		chosen = valid_indices[_rng.randi_range(0, valid_indices.size() - 1)]

	active_stall_index = chosen
	active_promo_remaining = Constants.MARKET_STALL_PROMO_DURATION_SECONDS
	active_offer_kind = forced_offer_kind if (forced_offer_kind >= 0 and forced_offer_kind <= 4) else _rng.randi_range(0, 4)
	match active_offer_kind:
		0:
			active_offer_label = "✦ 免费花盾"
			active_offer_color = Color(0.76, 0.62, 1.0)
		1:
			active_offer_label = "✦ 冲刺花蜜"
			active_offer_color = Color(1.0, 0.84, 0.30)
		2:
			active_offer_label = "✦ 激光特供"
			active_offer_color = Color(0.32, 0.86, 0.98)
		3:
			active_offer_label = "✦ 寒冰特饮"
			active_offer_color = Color(0.54, 0.88, 1.0)
		_:
			active_offer_label = "✦ 炎爆点心"
			active_offer_color = Color(1.0, 0.56, 0.32)

	_sync_board_promo()
	var spec: Dictionary = stalls[chosen]
	var origin: Vector2i = spec["origin"] as Vector2i
	var bsize: Vector2i = spec["size"] as Vector2i
	var shop_names: Array = THEME_SHOP_NAMES.get(_theme_id, ["市集小铺", "花园茶坊"]) as Array
	var shop_name: String = String(shop_names[chosen % shop_names.size()])
	var world_pos: Vector2 = _board.grid_to_global(origin) + Vector2(float(bsize.x - 1) * float(Constants.TILE_SIZE) * 0.5, -88.0)
	Events.floating_text_requested.emit(world_pos, "%s 开张特惠!" % shop_name, active_offer_color)
	Audio.play_sfx(&"ui_confirm")
	promo_started.emit(chosen, active_offer_label)
	queue_redraw()
	return true


func _is_stall_intact(spec: Dictionary) -> bool:
	if _board == null or _board.grid == null:
		return false
	var origin: Vector2i = spec["origin"] as Vector2i
	var bsize: Vector2i = spec["size"] as Vector2i
	for dy: int in range(bsize.y):
		for dx: int in range(bsize.x):
			var c: Vector2i = origin + Vector2i(dx, dy)
			if not _board.grid.is_side_building_cell(c) or _board.grid.is_falling_stone(c):
				return false
	return true


func _physics_process(delta: float) -> void:
	if not _active or _board == null or _board.grid == null:
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var ctrl: MatchController = parent_node as MatchController
		if ctrl.match_over or ctrl.countdown_active:
			return

	if active_stall_index >= 0:
		var stalls: Array[Dictionary] = _board.grid.get_side_buildings()
		if active_stall_index >= stalls.size() or not _is_stall_intact(stalls[active_stall_index]):
			_end_promo()
			return
		var counter_cells: Array[Vector2i] = get_active_promo_cells()
		for actor: Player in _actors:
			if is_instance_valid(actor) and actor.alive and counter_cells.has(actor.grid_position):
				_claim_promo(actor)
				return
		active_promo_remaining = maxf(active_promo_remaining - delta, 0.0)
		if active_promo_remaining <= 0.0:
			_end_promo()
	else:
		next_promo_in = maxf(next_promo_in - delta, 0.0)
		if next_promo_in <= 0.0:
			if not trigger_promo_now():
				next_promo_in = Constants.MARKET_STALL_PROMO_INTERVAL_SECONDS


func _process(delta: float) -> void:
	_visual_time += delta
	if active_stall_index >= 0:
		queue_redraw()


func _claim_promo(actor: Player) -> void:
	var claimed_index: int = active_stall_index
	var label: String = active_offer_label
	var reward_text: String = ""
	var reward_color: Color = active_offer_color

	# 受伤优先回血，让摊位互动既暖心又极具策略抢点价值
	if actor.health < actor.max_health:
		actor.health = mini(actor.health + 1, actor.max_health)
		reward_text = "摊位热茶 +1 生命!"
		reward_color = Color(1.0, 0.56, 0.68)
	else:
		match active_offer_kind:
			0:
				actor.has_shield = true
				actor._sync_shield_visual()
				reward_text = "摊位赠礼: 护盾!"
			1:
				actor.apply_speed_boost(4.5)
				actor.dash_cooldown_remaining = 0.0
				reward_text = "摊位花蜜: 疾速+冲刺刷新!"
			2:
				actor.equip_weapon(Pickup.Type.LASER)
				reward_text = "摊位特供: 激光枪!"
			3:
				actor.equip_weapon(Pickup.Type.FREEZE)
				reward_text = "摊位特饮: 寒冰弹!"
			_:
				actor.equip_weapon(Pickup.Type.FIREBALL)
				reward_text = "摊位点心: 炎爆散射!"

	total_claimed_count += 1
	actor.trigger_action_pop(1.0)
	_board.trigger_stall_hop(claimed_index)
	Events.floating_text_requested.emit(actor.global_position + Vector2(0.0, -18.0), reward_text, reward_color)
	Audio.play_sfx(&"pickup")
	_end_promo()
	promo_claimed.emit(claimed_index, actor, label)


func _end_promo() -> void:
	active_stall_index = -1
	active_promo_remaining = 0.0
	next_promo_in = Constants.MARKET_STALL_PROMO_INTERVAL_SECONDS
	_sync_board_promo()
	queue_redraw()


func _sync_board_promo() -> void:
	if _board == null:
		return
	_board.active_stall_promo_index = active_stall_index
	_board.active_stall_promo_label = active_offer_label
	_board.active_stall_promo_color = active_offer_color


func _draw() -> void:
	if active_stall_index < 0 or _board == null or _board.grid == null:
		return
	var stalls: Array[Dictionary] = _board.grid.get_side_buildings()
	if active_stall_index >= stalls.size():
		return
	var spec: Dictionary = stalls[active_stall_index]
	var origin: Vector2i = spec["origin"] as Vector2i
	var bsize: Vector2i = spec["size"] as Vector2i
	var tile: float = float(Constants.TILE_SIZE)
	var world_center: Vector2 = _board.grid_to_global(origin) + Vector2(float(bsize.x - 1) * tile * 0.5, -tile * 1.48)
	var pos: Vector2 = to_local(world_center) + Vector2(0.0, sin(_visual_time * 5.2) * 3.5)

	# 摊位招牌上方可爱暖白绘本特惠气球牌
	var badge_w: float = 96.0
	var badge_h: float = 24.0
	var rect := Rect2(pos - Vector2(badge_w * 0.5, badge_h * 0.5), Vector2(badge_w, badge_h))
	draw_rect(rect.grow(1.5), Color(0.28, 0.18, 0.12, 0.22), true)
	draw_rect(rect, Color(1.0, 0.99, 0.94, 0.96), true)
	draw_rect(rect, active_offer_color.darkened(0.10), false, 2.0)
	draw_string(
		FONT_BOLD,
		Vector2(rect.position.x, rect.position.y + 16.5),
		active_offer_label,
		HORIZONTAL_ALIGNMENT_CENTER,
		badge_w,
		11,
		Color(0.26, 0.18, 0.12, 1.0)
	)
