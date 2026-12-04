class_name MapLoader
extends RefCounted


static func load_map(path: String) -> Grid:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open map '%s': %s." % [path, error_string(FileAccess.get_open_error())])
		return null
	var text := file.get_as_text()
	file.close()
	return parse_map(text)


static func parse_map(text: String) -> Grid:
	var normalized_text := text.replace("\r\n", "\n").replace("\r", "\n")
	var data_lines: Array[String] = []
	for line in normalized_text.split("\n"):
		if line.is_empty() or line.begins_with(";"):
			continue
		data_lines.append(line)

	if data_lines.size() != Constants.GRID_SIZE.y:
		push_error("Map must contain %d data rows; found %d." % [Constants.GRID_SIZE.y, data_lines.size()])
		return null

	for row in range(data_lines.size()):
		if data_lines[row].length() != Constants.GRID_SIZE.x:
			push_error("Map row %d must contain %d characters; found %d." % [row + 1, Constants.GRID_SIZE.x, data_lines[row].length()])
			return null

	var grid := Grid.new(Constants.GRID_SIZE)
	var portal_cells: Array[Vector2i] = []
	for y in range(Constants.GRID_SIZE.y):
		for x in range(Constants.GRID_SIZE.x):
			var symbol := data_lines[y].substr(x, 1)
			var cell := Vector2i(x, y)
			var cell_type := Grid.CellType.FLOOR
			match symbol:
				".":
					cell_type = Grid.CellType.FLOOR
				"#":
					cell_type = Grid.CellType.HARD_WALL
				"C":
					cell_type = Grid.CellType.CRATE
				"B":
					# 可推动石块已按用户需求移除，历史地图中的 B 符号兼容降级为空地。
					cell_type = Grid.CellType.FLOOR
				"S":
					grid.spawn_points.append(cell)
				"P":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.PORTAL,
						"direction": Vector2i.ZERO,
					}
					portal_cells.append(cell)
				"G":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.GATE,
						"direction": Vector2i.ZERO,
					}
					grid.gate_states[cell] = Grid.GateState.OPEN
				"<", ">", "^", "v":
					var direction := Vector2i.ZERO
					match symbol:
						"<":
							direction = Vector2i.LEFT
						">":
							direction = Vector2i.RIGHT
						"^":
							direction = Vector2i.UP
						"v":
							direction = Vector2i.DOWN
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.CONVEYOR,
						"direction": direction,
					}
				"+":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.BOOST_PAD,
						"direction": Vector2i.ZERO,
					}
				"J":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.SPRING_PAD,
						"direction": Vector2i.ZERO,
					}
					grid.gimmick_states[cell] = {"bounce_timer": 0.0}
				"E":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.CHARGE_SHRINE,
						"direction": Vector2i.ZERO,
					}
					grid.gimmick_states[cell] = {
						"cooldown": 0.0,
						"max_cooldown": Constants.CHARGE_SHRINE_RECHARGE_SECONDS,
					}
				"T":
					var default_aim: Vector2i = Vector2i.RIGHT
					if x > Constants.GRID_SIZE.x / 2:
						default_aim = Vector2i.LEFT
					elif x == Constants.GRID_SIZE.x / 2:
						default_aim = Vector2i.DOWN if y < Constants.GRID_SIZE.y / 2 else Vector2i.UP
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.BOMB_TURRET,
						"direction": default_aim,
					}
					grid.gimmick_states[cell] = {
						"cooldown": 0.0,
						"max_cooldown": Constants.TURRET_COOLDOWN_SECONDS,
						"fire_flash": 0.0,
						"aim_dir": default_aim,
					}
				"W":
					var wind_inward: Vector2i = Vector2i.LEFT if x > Constants.GRID_SIZE.x / 2 else Vector2i.RIGHT
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.WIND_MILL,
						"direction": wind_inward,
					}
					grid.gimmick_states[cell] = {
						"cooldown": 0.0,
						"max_cooldown": Constants.WIND_MILL_COOLDOWN_SECONDS,
						"burst_timer": 0.0,
						"wind_dir": wind_inward,
					}
				"F":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.FORTUNE_GONG,
						"direction": Vector2i.ZERO,
					}
					grid.gimmick_states[cell] = {
						"cooldown": 0.0,
						"max_cooldown": Constants.FORTUNE_GONG_COOLDOWN_SECONDS,
						"ring_timer": 0.0,
					}
				"I":
					grid.gimmicks[cell] = {
						"type": Grid.GimmickType.FROST_TOTEM,
						"direction": Vector2i.ZERO,
					}
					grid.gimmick_states[cell] = {
						"cooldown": 0.0,
						"max_cooldown": Constants.FROST_TOTEM_COOLDOWN_SECONDS,
						"pulse_timer": 0.0,
					}
				_:
					push_error("Unknown map character '%s' at row %d, column %d." % [symbol, y + 1, x + 1])
					return null

			var is_boundary := x == 0 or x == Constants.GRID_SIZE.x - 1 or y == 0 or y == Constants.GRID_SIZE.y - 1
			if is_boundary and symbol != "#":
				push_error("Map boundary at row %d, column %d must be a hard wall." % [y + 1, x + 1])
				return null
			grid.set_cell(cell, cell_type)

	if portal_cells.size() != 0 and portal_cells.size() != 2:
		push_error("Map must contain either zero or exactly 2 portals; found %d." % portal_cells.size())
		return null
	if portal_cells.size() == 2:
		var first_portal := portal_cells[0]
		var second_portal := portal_cells[1]
		grid.gimmicks[first_portal]["pair"] = second_portal
		grid.gimmicks[second_portal]["pair"] = first_portal

	if grid.spawn_points.size() != 4:
		push_error("Map must contain exactly 4 spawn points; found %d." % grid.spawn_points.size())
		return null
	return grid