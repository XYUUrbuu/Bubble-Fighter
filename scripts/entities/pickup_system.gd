class_name PickupSystem
extends Node2D

var _board: Board = null
var _player: Player = null
var _actors: Array[Player] = []
var _tokens: TokenSystem = null
var _pickups: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _initial_spawn_pending: bool = false
var respawn_time_remaining: float = Constants.PICKUP_RESPAWN_INTERVAL_SECONDS
var pickup_decay_enabled: bool = true


func setup(
	board: Board,
	player: Player,
	actors: Array = [],
	tokens: TokenSystem = null
) -> void:
	_board = board
	_player = player
	_tokens = tokens
	_actors.clear()
	if actors.is_empty():
		_actors.append(player)
	else:
		for actor: Variant in actors:
			var typed_actor: Player = actor as Player
			if typed_actor != null:
				_actors.append(typed_actor)
	_rng.randomize()
	# 初始道具延迟到首个物理帧生成，此时角色已完成出生点传送。
	_initial_spawn_pending = true
	respawn_time_remaining = Constants.PICKUP_RESPAWN_INTERVAL_SECONDS
	if not Events.crate_destroyed.is_connected(_on_crate_destroyed):
		Events.crate_destroyed.connect(_on_crate_destroyed)
	set_physics_process(true)


func spawn_pickup(cell: Vector2i, pickup_type: int) -> bool:
	return _spawn_pickup_internal(cell, pickup_type, false)


func spawn_airdrop_pickup(cell: Vector2i, pickup_type: int) -> bool:
	return _spawn_pickup_internal(cell, pickup_type, true)


func _spawn_pickup_internal(cell: Vector2i, pickup_type: int, ignore_cap: bool) -> bool:
	if _board == null or _player == null or _board.grid == null:
		return false
	if not ignore_cap and _pickups.size() >= Constants.PICKUP_MAX_ON_MAP:
		return false
	if not _board.grid.is_walkable(cell):
		return false
	if pickup_type < Pickup.Type.RANGE or pickup_type > Pickup.Type.REMOTE:
		return false
	if _pickups.has(cell):
		return false

	var pickup := Pickup.new()
	pickup.setup(pickup_type)
	add_child(pickup)
	pickup.global_position = _board.grid_to_global(cell)
	_pickups[cell] = pickup
	return true


func spawn_random_pickup() -> bool:
	if _board == null or _player == null or _board.grid == null:
		return false
	if _pickups.size() >= Constants.PICKUP_MAX_ON_MAP:
		return false

	var candidates: Array[Vector2i] = []
	for y: int in range(_board.grid.size.y):
		for x: int in range(_board.grid.size.x):
			var candidate := Vector2i(x, y)
			if _is_spawn_cell_available(candidate):
				candidates.append(candidate)
	if candidates.is_empty():
		return false

	var cell: Vector2i = candidates[_rng.randi_range(0, candidates.size() - 1)]
	var pickup_type: int = _roll_random_pickup_type()
	return spawn_pickup(cell, pickup_type)


func _roll_random_pickup_type() -> int:
	var roll: float = _rng.randf()
	var threshold: float = 0.0
	if _can_spawn_kick_pickup():
		threshold += Constants.PICKUP_KICK_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.KICK
	if _can_spawn_shield_pickup():
		threshold += Constants.PICKUP_SHIELD_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.SHIELD
	if _can_spawn_laser_pickup():
		threshold += Constants.PICKUP_LASER_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.LASER
	if _can_spawn_heal_pickup():
		threshold += Constants.PICKUP_HEAL_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.HEAL
	if _can_spawn_freeze_pickup():
		threshold += Constants.PICKUP_FREEZE_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.FREEZE
	if _can_spawn_fireball_pickup():
		threshold += Constants.PICKUP_FIREBALL_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.FIREBALL
	if _can_spawn_mystery_pickup():
		threshold += Constants.PICKUP_MYSTERY_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.MYSTERY
	if _can_spawn_remote_pickup():
		threshold += Constants.PICKUP_REMOTE_SPAWN_CHANCE
		if roll < threshold:
			return Pickup.Type.REMOTE
	return _rng.randi_range(Pickup.Type.RANGE, Pickup.Type.SPEED)


func _can_spawn_kick_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.KICK:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and not actor.can_kick:
			return true
	return false


func _can_spawn_shield_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.SHIELD:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and not actor.has_shield:
			return true
	return false


func _can_spawn_laser_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.LASER:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.laser_charges < Constants.LASER_MAX_CHARGES:
			return true
	return false


func _can_spawn_heal_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.HEAL:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.health < actor.max_health:
			return true
	return false


func _can_spawn_freeze_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.FREEZE:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.freeze_charges < Constants.FREEZE_MAX_CHARGES:
			return true
	return false


func _can_spawn_fireball_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.FIREBALL:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.fireball_charges < Constants.FIREBALL_MAX_CHARGES:
			return true
	return false


func _can_spawn_mystery_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.MYSTERY:
			return false
	return true


func _can_spawn_remote_pickup() -> bool:
	for pickup_value: Variant in _pickups.values():
		var pickup: Pickup = pickup_value as Pickup
		if pickup != null and is_instance_valid(pickup) and pickup.pickup_type == Pickup.Type.REMOTE:
			return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.remote_charges < Constants.REMOTE_MAX_CHARGES:
			return true
	return false


func _is_spawn_cell_available(cell: Vector2i) -> bool:
	if not _board.grid.is_walkable(cell):
		return false
	if not _board.grid.get_gimmick(cell).is_empty():
		return false
	if _pickups.has(cell):
		return false
	if _tokens != null and _tokens.has_token(cell):
		return false
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.grid_position == cell:
			return false
	return true


func has_pickup(cell: Vector2i) -> bool:
	return _pickups.has(cell)


func remove_pickup_at(cell: Vector2i) -> void:
	var pickup: Pickup = _pickups.get(cell) as Pickup
	if pickup == null:
		return
	_pickups.erase(cell)
	if is_instance_valid(pickup):
		pickup.queue_free()


func can_actor_collect_cell(actor: Player, cell: Vector2i) -> bool:
	if actor == null or not is_instance_valid(actor) or not actor.alive:
		return false
	var pickup: Pickup = _pickups.get(cell) as Pickup
	if pickup == null:
		return false
	match pickup.pickup_type:
		Pickup.Type.RANGE:
			return actor.blast_range < Constants.MAX_BLAST_RANGE
		Pickup.Type.CAPACITY:
			return actor.token_capacity < Constants.MAX_TOKEN_CAPACITY
		Pickup.Type.SPEED:
			return actor.move_speed < Constants.MAX_MOVE_SPEED
		Pickup.Type.KICK:
			return not actor.can_kick
		Pickup.Type.SHIELD:
			return not actor.has_shield
		Pickup.Type.LASER:
			return actor.laser_charges < Constants.LASER_MAX_CHARGES
		Pickup.Type.HEAL:
			return actor.health < actor.max_health
		Pickup.Type.FREEZE:
			return actor.freeze_charges < Constants.FREEZE_MAX_CHARGES
		Pickup.Type.FIREBALL:
			return actor.fireball_charges < Constants.FIREBALL_MAX_CHARGES
		Pickup.Type.MYSTERY:
			return true
		Pickup.Type.REMOTE:
			return actor.remote_charges < Constants.REMOTE_MAX_CHARGES
		_:
			return false


func get_pickup_count() -> int:
	return _pickups.size()


func get_pickup_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _pickups:
		cells.append(cell)
	return cells


func _physics_process(delta: float) -> void:
	_pull_magnet_pickups(delta)
	_collect_pickups()
	_update_pickup_lifetimes(delta)
	_update_random_spawns(delta)


func _pull_magnet_pickups(delta: float) -> void:
	if _pickups.is_empty():
		return
	var magnet_actors: Array[Player] = []
	for actor: Player in _actors:
		if is_instance_valid(actor) and actor.alive and actor.magnet_remaining > 0.0:
			magnet_actors.append(actor)
	if magnet_actors.is_empty():
		return

	var collected_cells: Array[Vector2i] = []
	for cell_value: Variant in _pickups.keys():
		var cell: Vector2i = Vector2i(cell_value)
		var pickup: Pickup = _pickups.get(cell) as Pickup
		if pickup == null or not is_instance_valid(pickup):
			continue
		var best_actor: Player = null
		var best_dist: float = Constants.MYSTERY_MAGNET_RADIUS_PX
		for actor: Player in magnet_actors:
			if not can_actor_collect_cell(actor, cell):
				continue
			var d: float = pickup.global_position.distance_to(actor.global_position)
			if d <= best_dist:
				best_dist = d
				best_actor = actor
		if best_actor == null:
			continue
		pickup.global_position = pickup.global_position.move_toward(best_actor.global_position, 280.0 * delta)
		if pickup.global_position.distance_to(best_actor.global_position) <= 18.0:
			if _apply_pickup(best_actor, pickup.pickup_type):
				collected_cells.append(cell)
				pickup.queue_free()
				Audio.play_sfx(&"pickup")
	for c: Vector2i in collected_cells:
		_pickups.erase(c)


func _update_pickup_lifetimes(delta: float) -> void:
	if not _should_decay_pickups():
		return
	var expired_cells: Array[Vector2i] = []
	for cell_value: Variant in _pickups.keys():
		var cell: Vector2i = Vector2i(cell_value)
		var pickup: Pickup = _pickups.get(cell) as Pickup
		if pickup == null or not is_instance_valid(pickup):
			expired_cells.append(cell)
			continue
		pickup.lifetime_remaining = maxf(pickup.lifetime_remaining - delta, 0.0)
		if pickup.lifetime_remaining <= 0.0:
			expired_cells.append(cell)
	for cell: Vector2i in expired_cells:
		remove_pickup_at(cell)


func _should_decay_pickups() -> bool:
	if not pickup_decay_enabled:
		return false
	var parent_node: Node = get_parent()
	if parent_node is MatchController:
		var match_ctrl: MatchController = parent_node as MatchController
		if not match_ctrl.is_physics_processing() or match_ctrl.countdown_active:
			return false
	return true


func _collect_pickups() -> void:
	for actor: Player in _actors:
		if not actor.alive:
			continue
		var cell: Vector2i = actor.grid_position
		var pickup: Pickup = _pickups.get(cell) as Pickup
		if pickup == null or not _apply_pickup(actor, pickup.pickup_type):
			continue
		_pickups.erase(cell)
		pickup.queue_free()
		Audio.play_sfx(&"pickup")


func _update_random_spawns(delta: float) -> void:
	if _initial_spawn_pending:
		_initial_spawn_pending = false
		respawn_time_remaining = Constants.PICKUP_RESPAWN_INTERVAL_SECONDS
		for _index: int in range(Constants.PICKUP_INITIAL_SPAWN_COUNT):
			spawn_random_pickup()
		return
	var parent_node: Node = get_parent()
	if parent_node is MatchController and (parent_node as MatchController).countdown_active:
		return
	respawn_time_remaining -= delta
	if respawn_time_remaining > 0.0:
		return
	respawn_time_remaining = Constants.PICKUP_RESPAWN_INTERVAL_SECONDS
	if get_pickup_count() < Constants.PICKUP_MAX_ON_MAP:
		spawn_random_pickup()


func _apply_pickup(actor: Player, pickup_type: int) -> bool:
	match pickup_type:
		Pickup.Type.RANGE:
			if actor.blast_range >= Constants.MAX_BLAST_RANGE:
				return false
			actor.blast_range = mini(
				actor.blast_range + Constants.BLAST_RANGE_STEP,
				Constants.MAX_BLAST_RANGE
			)
			Events.floating_text_requested.emit(actor.global_position, "+范围", Color(1.0, 0.78, 0.28))
		Pickup.Type.CAPACITY:
			if actor.token_capacity >= Constants.MAX_TOKEN_CAPACITY:
				return false
			actor.token_capacity = mini(
				actor.token_capacity + Constants.TOKEN_CAPACITY_STEP,
				Constants.MAX_TOKEN_CAPACITY
			)
			Events.floating_text_requested.emit(actor.global_position, "+容量", Color(0.50, 0.76, 1.0))
		Pickup.Type.SPEED:
			if actor.move_speed >= Constants.MAX_MOVE_SPEED:
				return false
			actor.move_speed = minf(
				actor.move_speed + Constants.MOVE_SPEED_STEP,
				Constants.MAX_MOVE_SPEED
			)
			Events.floating_text_requested.emit(actor.global_position, "+移速", Color(0.52, 0.90, 0.46))
		Pickup.Type.KICK:
			if actor.can_kick:
				return false
			actor.can_kick = true
			Events.floating_text_requested.emit(actor.global_position, "踢弹!", Color(1.0, 0.56, 0.68))
		Pickup.Type.SHIELD:
			if actor.has_shield:
				return false
			actor.has_shield = true
			actor._sync_shield_visual()
			Events.floating_text_requested.emit(actor.global_position, "护盾!", Color(0.82, 0.68, 1.0))
		Pickup.Type.LASER:
			if actor.laser_charges >= Constants.LASER_MAX_CHARGES:
				return false
			actor.equip_weapon(Pickup.Type.LASER)
			Events.floating_text_requested.emit(
				actor.global_position,
				"激光枪 ×%d!" % Constants.LASER_MAX_CHARGES,
				Color(0.32, 0.92, 1.0)
			)
		Pickup.Type.HEAL:
			if actor.health >= actor.max_health:
				return false
			actor.health = mini(actor.health + 1, actor.max_health)
			Events.floating_text_requested.emit(actor.global_position, "+1 生命!", Color(1.0, 0.56, 0.68))
		Pickup.Type.FREEZE:
			if actor.freeze_charges >= Constants.FREEZE_MAX_CHARGES:
				return false
			actor.equip_weapon(Pickup.Type.FREEZE)
			Events.floating_text_requested.emit(
				actor.global_position,
				"寒冰弹 ×%d!" % Constants.FREEZE_MAX_CHARGES,
				Color(0.56, 0.90, 1.0)
			)
		Pickup.Type.FIREBALL:
			if actor.fireball_charges >= Constants.FIREBALL_MAX_CHARGES:
				return false
			actor.equip_weapon(Pickup.Type.FIREBALL)
			Events.floating_text_requested.emit(
				actor.global_position,
				"炎爆散射 ×%d!" % Constants.FIREBALL_MAX_CHARGES,
				Color(1.0, 0.54, 0.26)
			)
		Pickup.Type.MYSTERY:
			_trigger_mystery_reward(actor)
		Pickup.Type.REMOTE:
			if actor.remote_charges >= Constants.REMOTE_MAX_CHARGES:
				return false
			actor.remote_charges = Constants.REMOTE_MAX_CHARGES
			Events.floating_text_requested.emit(
				actor.global_position,
				"遥控引爆 ×%d [Q]!" % Constants.REMOTE_MAX_CHARGES,
				Color(1.0, 0.42, 0.36)
			)
		_:
			return false
	actor.add_ultimate_charge(Constants.ULTIMATE_PICKUP_CHARGE)
	return true


func _trigger_mystery_reward(actor: Player, forced_roll: int = -1) -> int:
	var roll: int = forced_roll if (forced_roll >= 0 and forced_roll <= 3) else _rng.randi_range(0, 3)
	match roll:
		0:
			actor.apply_speed_boost(Constants.MYSTERY_SUGAR_RUSH_SECONDS)
			Events.floating_text_requested.emit(actor.global_position, "盲盒: 狂欢加速!", Color(1.0, 0.86, 0.28))
		1:
			var placed: int = 0
			if _tokens != null:
				placed = _tokens.try_place_line_tokens(
					actor.grid_position,
					actor.facing_direction,
					actor,
					actor.blast_range,
					Constants.MYSTERY_LINE_BOMB_COUNT
				)
			if placed > 0:
				Events.floating_text_requested.emit(actor.global_position, "盲盒: 三连排弹!", Color(1.0, 0.58, 0.28))
			else:
				actor.apply_speed_boost(Constants.MYSTERY_SUGAR_RUSH_SECONDS)
				Events.floating_text_requested.emit(actor.global_position, "盲盒: 狂欢加速!", Color(1.0, 0.86, 0.28))
				return 0
		2:
			actor.apply_magnet(Constants.MYSTERY_MAGNET_SECONDS)
			Events.floating_text_requested.emit(actor.global_position, "盲盒: 全图磁吸!", Color(0.98, 0.84, 0.36))
		3:
			actor.has_shield = true
			actor._sync_shield_visual()
			if actor.health < actor.max_health:
				actor.health = mini(actor.health + 1, actor.max_health)
				Events.floating_text_requested.emit(actor.global_position, "盲盒: 护盾+回血!", Color(0.88, 0.72, 1.0))
			else:
				actor.blast_range = mini(actor.blast_range + Constants.BLAST_RANGE_STEP, Constants.MAX_BLAST_RANGE)
				Events.floating_text_requested.emit(actor.global_position, "盲盒: 护盾+火力!", Color(0.88, 0.72, 1.0))
	actor.trigger_action_pop(0.95)
	return roll


func _on_crate_destroyed(cell: Vector2i) -> void:
	if _board == null or _player == null:
		return
	if _rng.randf() >= Constants.PICKUP_DROP_CHANCE:
		return
	var pickup_type: int = _roll_random_pickup_type()
	spawn_pickup(cell, pickup_type)