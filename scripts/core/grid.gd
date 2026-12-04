class_name Grid
extends RefCounted

enum CellType { FLOOR, HARD_WALL, CRATE, STONE_BLOCK }
enum GimmickType {
	PORTAL,
	GATE,
	CONVEYOR,
	BOOST_PAD,
	SPRING_PAD,
	CHARGE_SHRINE,
	BOMB_TURRET,
	WIND_MILL,
	FORTUNE_GONG,
	FROST_TOTEM,
}
enum GateState { OPEN, WARNING, CLOSED }

var size: Vector2i
var cells: Array[int] = []
var spawn_points: Array[Vector2i] = []
var gimmicks: Dictionary = {}
var gimmick_states: Dictionary = {}
var gate_states: Dictionary = {}
var falling_stones: Dictionary = {}
var landmark_cell: Vector2i = Vector2i(-1, -1)
var landmark_cells: Dictionary = {}
var side_buildings: Array[Dictionary] = []
var side_building_cells: Dictionary = {}


func _init(grid_size: Vector2i = Constants.GRID_SIZE) -> void:
	size = grid_size
	cells.resize(size.x * size.y)
	cells.fill(CellType.FLOOR)


func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < size.x and cell.y >= 0 and cell.y < size.y


func get_cell(cell: Vector2i) -> int:
	if not is_inside(cell):
		return CellType.HARD_WALL
	return cells[cell.y * size.x + cell.x]


func set_cell(cell: Vector2i, cell_type: int) -> void:
	if not is_inside(cell):
		push_error("Cannot set out-of-bounds cell %s for grid size %s." % [cell, size])
		return
	if cell_type != CellType.FLOOR and cell_type != CellType.HARD_WALL and cell_type != CellType.CRATE and cell_type != CellType.STONE_BLOCK:
		push_error("Invalid cell type %d for cell %s." % [cell_type, cell])
		return
	cells[cell.y * size.x + cell.x] = cell_type


func get_gimmick(cell: Vector2i) -> Dictionary:
	return gimmicks.get(cell, {})


func get_gimmick_type(cell: Vector2i) -> int:
	return int(get_gimmick(cell).get("type", -1))


func get_gimmick_state(cell: Vector2i) -> Dictionary:
	if not gimmick_states.has(cell):
		return {}
	return gimmick_states[cell] as Dictionary


func set_gimmick_state_value(cell: Vector2i, key: String, value: Variant) -> void:
	if not gimmicks.has(cell):
		return
	if not gimmick_states.has(cell):
		gimmick_states[cell] = {}
	(gimmick_states[cell] as Dictionary)[key] = value


func is_shrine_ready(cell: Vector2i) -> bool:
	if get_gimmick_type(cell) != GimmickType.CHARGE_SHRINE:
		return false
	return float(get_gimmick_state(cell).get("cooldown", 0.0)) <= 0.0


func is_turret_ready(cell: Vector2i) -> bool:
	if get_gimmick_type(cell) != GimmickType.BOMB_TURRET:
		return false
	return float(get_gimmick_state(cell).get("cooldown", 0.0)) <= 0.0


func is_windmill_ready(cell: Vector2i) -> bool:
	if get_gimmick_type(cell) != GimmickType.WIND_MILL:
		return false
	return float(get_gimmick_state(cell).get("cooldown", 0.0)) <= 0.0


func is_gong_ready(cell: Vector2i) -> bool:
	if get_gimmick_type(cell) != GimmickType.FORTUNE_GONG:
		return false
	return float(get_gimmick_state(cell).get("cooldown", 0.0)) <= 0.0


func is_frost_totem_ready(cell: Vector2i) -> bool:
	if get_gimmick_type(cell) != GimmickType.FROST_TOTEM:
		return false
	return float(get_gimmick_state(cell).get("cooldown", 0.0)) <= 0.0


func set_gate_state(cell: Vector2i, state: int) -> void:
	if get_gimmick_type(cell) != GimmickType.GATE:
		return
	gate_states[cell] = state


func get_gate_state(cell: Vector2i) -> int:
	return int(gate_states.get(cell, GateState.OPEN))


func is_gate_closed(cell: Vector2i) -> bool:
	return get_gimmick_type(cell) == GimmickType.GATE and get_gate_state(cell) == GateState.CLOSED


func is_walkable(cell: Vector2i) -> bool:
	return get_cell(cell) == CellType.FLOOR and not is_gate_closed(cell)


func is_falling_stone(cell: Vector2i) -> bool:
	return bool(falling_stones.get(cell, false))


func is_landmark(cell: Vector2i) -> bool:
	return bool(landmark_cells.get(cell, false)) and get_cell(cell) == CellType.HARD_WALL


func is_landmark_intact() -> bool:
	return landmark_cell.x >= 0 and is_landmark(landmark_cell)


func get_landmark_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell_val: Variant in landmark_cells.keys():
		var c: Vector2i = Vector2i(cell_val)
		if is_landmark(c):
			out.append(c)
	return out


func is_side_building_cell(cell: Vector2i) -> bool:
	return bool(side_building_cells.get(cell, false)) and get_cell(cell) == CellType.HARD_WALL


func get_side_buildings() -> Array[Dictionary]:
	return side_buildings


func clear_gimmick(cell: Vector2i) -> void:
	if gimmicks.has(cell):
		var gimmick: Dictionary = gimmicks[cell]
		if int(gimmick.get("type", -1)) == GimmickType.PORTAL and gimmick.has("pair"):
			var pair_cell: Vector2i = gimmick["pair"]
			if gimmicks.has(pair_cell):
				gimmicks[pair_cell].erase("pair")
		gimmicks.erase(cell)
	gimmick_states.erase(cell)
	gate_states.erase(cell)