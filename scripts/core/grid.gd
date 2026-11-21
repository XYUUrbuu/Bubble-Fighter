class_name Grid
extends RefCounted

enum CellType { FLOOR, HARD_WALL, CRATE, STONE_BLOCK }
enum GimmickType { PORTAL, GATE, CONVEYOR, BOOST_PAD }
enum GateState { OPEN, WARNING, CLOSED }

var size: Vector2i
var cells: Array[int] = []
var spawn_points: Array[Vector2i] = []
var gimmicks: Dictionary = {}
var gate_states: Dictionary = {}
var falling_stones: Dictionary = {}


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


func clear_gimmick(cell: Vector2i) -> void:
	if gimmicks.has(cell):
		var gimmick: Dictionary = gimmicks[cell]
		if int(gimmick.get("type", -1)) == GimmickType.PORTAL and gimmick.has("pair"):
			var pair_cell: Vector2i = gimmick["pair"]
			if gimmicks.has(pair_cell):
				gimmicks[pair_cell].erase("pair")
		gimmicks.erase(cell)
	gate_states.erase(cell)