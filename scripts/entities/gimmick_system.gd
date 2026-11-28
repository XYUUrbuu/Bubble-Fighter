class_name GimmickSystem
extends Node2D

var _board: Board = null
var _tokens: TokenSystem = null
var _actors: Array = []
var _portal_pairs: Dictionary = {}
var _portal_cooldowns: Dictionary = {}
var _gate_remaining: Dictionary = {}
var _gimmick_contacts: Dictionary = {}


func _ready() -> void:
	set_physics_process(false)


func setup(board: Board, tokens: TokenSystem, actors: Array) -> void:
	set_physics_process(false)
	_board = board
	_tokens = tokens
	_actors = actors
	_portal_pairs.clear()
	_portal_cooldowns.clear()
	_gate_remaining.clear()
	_gimmick_contacts.clear()
	if _board == null or _board.grid == null or _tokens == null:
		return

	_configure_gimmicks()
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	if _board == null or _board.grid == null or _tokens == null:
		return

	_update_portal_cooldowns(delta)
	_update_gates(delta)
	var current_contacts: Dictionary = {}
	for actor in _actors:
		if not is_instance_valid(actor) or not actor.alive:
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
		_move_entity(actor, contact_cell, delta)

	for token in _tokens.get_active_tokens():
		if not is_instance_valid(token) or token.exploded:
			continue
		_track_gimmick_contact(token, token.cell, current_contacts)
		_move_entity(token, token.cell, delta)
	_gimmick_contacts = current_contacts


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


func _update_portal_cooldowns(delta: float) -> void:
	for entity_id in _portal_cooldowns:
		_portal_cooldowns[entity_id] = maxf(float(_portal_cooldowns[entity_id]) - delta, 0.0)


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