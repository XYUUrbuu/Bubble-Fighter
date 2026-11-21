extends Node

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const CHAR_SELECT_SCENE: PackedScene = preload("res://scenes/screens/character_select_screen.tscn")
const MAP_SELECT_SCENE: PackedScene = preload("res://scenes/screens/map_select_screen.tscn")

var failures: Array[String] = []
var finished: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Engine.max_fps = 60
	call_deferred("_run")


func _check(condition: bool, name_id: String, detail: String = "") -> void:
	if condition:
		print("TEST %s: PASS" % name_id)
	else:
		failures.append(name_id)
		printerr("TEST %s: FAIL %s" % [name_id, detail])


func _wait_physics(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame


func _release_inputs() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"place_token", &"pause"]:
		Input.action_release(action)


func _open_main(map_id: StringName, freeze_ai: bool = true, skip_countdown: bool = true) -> MatchController:
	_release_inputs()
	Session.selected_character_id = &"claude"
	Session.selected_map_id = map_id
	var main: MatchController = MAIN_SCENE.instantiate() as MatchController
	get_tree().root.add_child(main)
	get_tree().current_scene = main
	await _wait_physics(3)
	if skip_countdown:
		main.skip_start_countdown()
	if freeze_ai:
		main.set_physics_process(false)
		main.gimmick_system.set_physics_process(false)
		main.pickup_system.set_physics_process(false)
		for actor: Player in main.actors:
			actor.invincible_remaining = 999.0
			if actor != main.player:
				actor.set_physics_process(false)
	return main


func _close_main(main: MatchController) -> void:
	_release_inputs()
	if is_instance_valid(main):
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


func _run() -> void:
	await _test_bnb_corner_assist_and_two_key_turn()
	await _test_bnb_rapid_placement_and_push_cooldown()
	await _test_token_non_owner_passage_and_urgent_visual()
	await _test_stone_cannot_bury_pickup_and_random_spawn_legality()
	await _test_conveyor_blocked_token_settles()
	await _test_bot_maxed_pickup_and_danger_simulation()
	await _test_elimination_hide_idle_zorder_and_hud()
	await _test_character_select_terminology()
	await _test_map_select_spacing_and_zero_shift()
	await _test_sudden_death_falling_stones()
	await _test_no_time_limit_and_pickup_auto_despawn()
	await _test_bot_difficulty_selection()
	await _test_bot_walks_on_conveyor_and_kick_slide()
	await _test_off_axis_kick_shield_countdown_and_floating_text()
	await _test_shield_bubble_and_laser_gun()
	await _test_talents_heal_nectar_and_bot_laser_kick()
	await _test_gpt_up_walk_sprites_clean()
	await _test_live_four_maps_no_errors()
	_finish()


func _test_bnb_corner_assist_and_two_key_turn() -> void:
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	var board: Board = main.board

	# 1) Corner assist Sub-case 1: start in (1, 1) with +14px X offset (clips (2, 2) pillar corner!) and hold DOWN.
	player.teleport_to(Vector2i(1, 1))
	player.global_position.x += 14.0
	player.sync_grid_position()
	Input.action_press(&"move_down")
	await _wait_physics(35)
	Input.action_release(&"move_down")
	_check(player.grid_position.y >= 2, "bnb-corner-assist-clears-pillar-clip",
		"pos=%s cell=%s" % [str(player.global_position), str(player.grid_position)])

	# 2) Corner assist Sub-case 2: player is in (2, 1) (above pillar (2, 2)) but offset -14px toward open lane (1, 2).
	# Holding DOWN should smoothly slide left into (1, 1) and enter (1, 2)!
	player.teleport_to(Vector2i(2, 1))
	player.global_position.x -= 14.0
	player.sync_grid_position()
	Input.action_press(&"move_down")
	await _wait_physics(40)
	Input.action_release(&"move_down")
	_check(player.grid_position == Vector2i(1, 2) or player.grid_position.y >= 2, "bnb-corner-assist-adjacent-open-lane",
		"pos=%s cell=%s" % [str(player.global_position), str(player.grid_position)])

	# 3) Center deadzone: player dead-center at (2, 1) above pillar (2, 2), holding DOWN must NOT drift sideways!
	player.teleport_to(Vector2i(2, 1))
	var center_x: float = player.global_position.x
	Input.action_press(&"move_down")
	await _wait_physics(25)
	Input.action_release(&"move_down")
	_check(player.grid_position == Vector2i(2, 1) and absf(player.global_position.x - center_x) < 0.5,
		"bnb-center-deadzone-no-sideways-drift",
		"cell=%s dx=%.2f" % [str(player.grid_position), player.global_position.x - center_x])

	# 4) 2-Key Turn Priority (Anti-Wall-Drag): ensure (3, 2) is blocked and test holding LEFT + DOWN from (3, 1)
	board.grid.set_cell(Vector2i(3, 2), Grid.CellType.CRATE)
	board.sync_grid()
	player.teleport_to(Vector2i(3, 1))
	var start_x: float = player.global_position.x
	Input.action_press(&"move_left")
	await _wait_physics(2)
	Input.action_press(&"move_down")
	await _wait_physics(16)
	var mid_dx: float = start_x - player.global_position.x
	await _wait_physics(50)
	_release_inputs()
	_check(mid_dx >= 34.0, "bnb-two-key-full-speed-no-wall-drag", "mid_dx=%.2f" % mid_dx)
	_check(player.grid_position.x == 1 and player.grid_position.y >= 2, "bnb-two-key-whips-into-opening",
		"cell=%s pos=%s" % [str(player.grid_position), str(player.global_position)])

	await _close_main(main)


func _test_bnb_rapid_placement_and_push_cooldown() -> void:
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	var tokens: TokenSystem = main.token_system
	player.token_capacity = 3
	player.teleport_to(Vector2i(1, 1))
	player.facing_direction = Vector2i.RIGHT

	# Place bomb #1 at (1, 1) -> should NOT set push_cooldown_remaining!
	Input.action_press(&"place_token")
	await _wait_physics(1)
	Input.action_release(&"place_token")
	await _wait_physics(1)
	_check(tokens.has_token(Vector2i(1, 1)) and player.push_cooldown_remaining == 0.0,
		"bnb-place-no-push-cooldown", "cd=%.3f" % player.push_cooldown_remaining)

	# Immediately move to (2, 1) and place bomb #2 within 2 frames (zero 0.2s lockout!)
	player.teleport_to(Vector2i(2, 1))
	Input.action_press(&"place_token")
	await _wait_physics(1)
	Input.action_release(&"place_token")
	await _wait_physics(1)
	_check(tokens.has_token(Vector2i(2, 1)), "bnb-rapid-second-bomb-placed")

	# Walk-to-push stone at (6, 5) from (5, 5) by holding RIGHT for ~0.15s -> pushes stone & triggers cooldown!
	main.board.grid.set_cell(Vector2i(5, 5), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(6, 5), Grid.CellType.STONE_BLOCK)
	main.board.grid.set_cell(Vector2i(7, 5), Grid.CellType.FLOOR)
	main.board.sync_grid()
	player.teleport_to(Vector2i(5, 5))
	player.facing_direction = Vector2i.RIGHT
	Input.action_press(&"move_right")
	await _wait_physics(16)
	Input.action_release(&"move_right")
	_check(main.board.grid.get_cell(Vector2i(7, 5)) == Grid.CellType.STONE_BLOCK and player.push_cooldown_remaining > 0.0,
		"push-still-triggers-cooldown", "cd=%.3f" % player.push_cooldown_remaining)

	await _close_main(main)


func _test_token_non_owner_passage_and_urgent_visual() -> void:
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	var bot: Bot = main.bot_gpt
	var tokens: TokenSystem = main.token_system
	var cell: Vector2i = Vector2i(2, 1)
	player.teleport_to(cell)
	bot.teleport_to(cell)
	var placed: bool = tokens.try_place_token(cell, player, 3, 1)
	var token: Token = tokens.get_token_at(cell)
	_check(placed and token != null, "non-owner-token-placed")

	# Owner leaves while bot stays on the token cell!
	player.teleport_to(Vector2i(3, 1))
	await _wait_physics(3)
	_check(token.collision_layer == 4, "token-collision-enabled-after-owner-leaves")
	_check(not token.blocks_actor(bot), "token-grants-passage-exception-to-overlapping-bot")
	_check(token.blocks_actor(player), "token-blocks-owner-after-leaving")

	# Once bot leaves, exception is revoked!
	bot.teleport_to(Vector2i(1, 1))
	await _wait_physics(2)
	_check(token.blocks_actor(bot), "token-revokes-exception-after-bot-leaves")

	# Urgent fuse warning animation
	token.fuse_remaining = 0.4
	await get_tree().process_frame
	await get_tree().process_frame
	var sprite: AnimatedSprite2D = token.get_node("Sprite") as AnimatedSprite2D
	_check(sprite.animation == &"urgent", "token-switches-to-urgent-orange-animation",
		"anim=%s" % String(sprite.animation))

	await _close_main(main)


func _test_stone_cannot_bury_pickup_and_random_spawn_legality() -> void:
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	var tokens: TokenSystem = main.token_system
	var pickups: PickupSystem = main.pickup_system

	# Set up stone at (6, 5), spawn pickup at (7, 5), try pushing stone from (5, 5) -> RIGHT into (7, 5)
	main.board.grid.set_cell(Vector2i(5, 5), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(6, 5), Grid.CellType.STONE_BLOCK)
	main.board.grid.set_cell(Vector2i(7, 5), Grid.CellType.FLOOR)
	main.board.sync_grid()
	var spawned: bool = pickups.spawn_pickup(Vector2i(7, 5), Pickup.Type.RANGE)
	var pushed: bool = tokens.try_push_from(player, Vector2i(5, 5), Vector2i.RIGHT)
	_check(spawned and not pushed and main.board.grid.get_cell(Vector2i(6, 5)) == Grid.CellType.STONE_BLOCK,
		"stone-push-blocked-by-pickup", "spawned=%s pushed=%s" % [str(spawned), str(pushed)])

	# Random pickup legality: never spawns on active token; dead actor cell IS available
	var token_cell: Vector2i = Vector2i(2, 1)
	tokens.try_place_token(token_cell, player, 3, 1)
	_check(not pickups._is_spawn_cell_available(token_cell), "random-pickup-excludes-active-token")

	var dead_bot: Bot = main.bot_gpt
	pickups.remove_pickup_at(Vector2i(3, 1))
	dead_bot.teleport_to(Vector2i(3, 1))
	dead_bot.alive = false
	_check(pickups._is_spawn_cell_available(Vector2i(3, 1)), "random-pickup-allows-dead-actor-cell")

	await _close_main(main)


func _test_conveyor_blocked_token_settles() -> void:
	var main: MatchController = await _open_main(&"terraced_nursery", true)
	var tokens: TokenSystem = main.token_system
	var gimmicks: GimmickSystem = main.gimmick_system
	var board: Board = main.board
	# (4, 3) is '>' conveyor, (5, 3) is '>' conveyor
	var start_cell: Vector2i = Vector2i(4, 3)
	var next_cell: Vector2i = Vector2i(5, 3)
	main.player.teleport_to(Vector2i(1, 1))
	tokens.try_place_token(start_cell, main.player, 3, 1)
	var token: Token = tokens.get_token_at(start_cell)
	token.fuse_remaining = 999.0
	gimmicks.set_physics_process(true)
	await _wait_physics(15)
	var mid_dist: float = token.global_position.distance_to(board.grid_to_global(start_cell))
	# Now block next_cell with a stone block (so blocker doesn't ride the conveyor away)!
	board.grid.set_cell(next_cell, Grid.CellType.STONE_BLOCK)
	board.sync_grid()
	await _wait_physics(30)
	var settled_dist: float = token.global_position.distance_to(board.grid_to_global(start_cell))
	_check(mid_dist > 10.0 and settled_dist < 0.5 and token.cell == start_cell,
		"conveyor-blocked-token-settles-to-cell-center",
		"mid=%.2f settled=%.2f cell=%s" % [mid_dist, settled_dist, str(token.cell)])
	await _close_main(main)


func _test_bot_maxed_pickup_and_danger_simulation() -> void:
	var main: MatchController = await _open_main(&"rose_corridor", true)
	var bot: Bot = main.bot_gpt
	var pickups: PickupSystem = main.pickup_system
	var tokens: TokenSystem = main.token_system
	var board: Board = main.board

	# 1) Maxed stat pickup must NOT freeze bot in COLLECT state!
	for existing_cell: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(existing_cell)
	bot.blast_range = Constants.MAX_BLAST_RANGE
	bot.teleport_to(Vector2i(1, 2))
	pickups.spawn_pickup(Vector2i(1, 2), Pickup.Type.RANGE)
	_check(not pickups.can_actor_collect_cell(bot, Vector2i(1, 2)), "pickup-recognizes-maxed-actor")
	bot._decide({})
	_check(bot.state != Bot.State.COLLECT, "bot-does-not-softlock-on-maxed-pickup",
		"state=%d" % bot.state)

	# 2) _danger_with_candidate must NOT overwrite a shorter fuse time (0.2s) with 2.0s!
	for clear_c: Vector2i in [Vector2i(4, 3), Vector2i(5, 3), Vector2i(6, 3), Vector2i(7, 3)]:
		board.grid.set_cell(clear_c, Grid.CellType.FLOOR)
	board.sync_grid()
	bot.blast_range = 5
	bot.teleport_to(Vector2i(5, 3))
	var existing_danger: Dictionary = {Vector2i(4, 3): 0.20}
	var sim: Dictionary = bot._danger_with_candidate(existing_danger)
	_check(is_equal_approx(float(sim.get(Vector2i(4, 3), 99.0)), 0.20),
		"bot-danger-preserves-shorter-fuse", "val=%s" % str(sim.get(Vector2i(4, 3))))

	# 3) _danger_with_candidate must respect closed gate at (6, 3)!
	board.grid.set_gate_state(Vector2i(6, 3), Grid.GateState.CLOSED)
	var sim_gate: Dictionary = bot._danger_with_candidate({})
	_check(not sim_gate.has(Vector2i(6, 3)) and not sim_gate.has(Vector2i(7, 3)),
		"bot-danger-respects-closed-gate")

	# 4) _danger_with_candidate accounts for chain reaction with expiring token!
	board.grid.set_gate_state(Vector2i(6, 3), Grid.GateState.OPEN)
	tokens.try_place_token(Vector2i(6, 3), main.player, 3, 1)
	var expiring: Token = tokens.get_token_at(Vector2i(6, 3))
	expiring.fuse_remaining = 0.25
	var sim_chain: Dictionary = bot._danger_with_candidate({})
	_check(float(sim_chain.get(Vector2i(5, 3), 99.0)) <= 0.26,
		"bot-danger-propagates-chain-fuse", "val=%s" % str(sim_chain.get(Vector2i(5, 3))))

	await _close_main(main)


func _test_elimination_hide_idle_zorder_and_hud() -> void:
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	var bot: Bot = main.bot_gpt
	var hud: MatchHud = main.match_hud

	# Z-order hierarchy
	main.pickup_system.spawn_pickup(Vector2i(2, 1), Pickup.Type.SPEED)
	main.token_system.try_place_token(Vector2i(3, 1), player, 3, 1)
	var pickup: Pickup = main.pickup_system.get_children()[0] as Pickup
	var token: Token = main.token_system.get_token_at(Vector2i(3, 1))
	_check(main.board.z_index < pickup.z_index and pickup.z_index < token.z_index
		and token.z_index < player.z_index and player.z_index < hud.z_index,
		"z-order-hierarchy",
		"board=%d pickup=%d token=%d player=%d hud=%d" % [main.board.z_index, pickup.z_index, token.z_index, player.z_index, hud.z_index])

	# Pause action works
	var pause_event: InputEventAction = InputEventAction.new()
	pause_event.action = &"pause"
	pause_event.pressed = true
	hud._unhandled_input(pause_event)
	_check(hud.pause_visible and get_tree().paused, "pause-action-opens-pause")
	hud._unhandled_input(pause_event)
	_check(not hud.pause_visible and not get_tree().paused, "pause-action-closes-pause")

	# Eliminated bot fades out and hides
	bot.health = 1
	bot.invincible_remaining = 0.0
	bot.controls_enabled = true
	bot.take_damage()
	await _wait_physics(30)
	_check(not bot.alive and not bot.visible, "eliminated-bot-hides-after-fade",
		"alive=%s visible=%s" % [str(bot.alive), str(bot.visible)])

	# Result modal delays focus to prevent Space-skip
	main.end_match(MatchHud.Result.VICTORY)
	_check(hud.result_visible and hud._result_focus_delay > 0.0, "result-modal-delays-focus")
	await _wait_physics(2)
	var player_sprite: AnimatedSprite2D = player.get_node("Sprite") as AnimatedSprite2D
	_check(String(player_sprite.animation).begins_with("idle"), "player-switches-to-idle-on-match-end",
		"anim=%s" % String(player_sprite.animation))

	await _close_main(main)


func _test_character_select_terminology() -> void:
	var screen: Control = CHAR_SELECT_SCENE.instantiate() as Control
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var detail: Label = screen.get_node("%DetailLabel") as Label
	_check(detail.text.contains("爆炸范围") and not detail.text.contains("十字总长"),
		"character-select-uses-range-terminology", detail.text)
	screen.queue_free()
	await get_tree().process_frame


func _test_map_select_spacing_and_zero_shift() -> void:
	var screen: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var ids: Array[StringName] = [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]
	var cards: Array[Control] = []
	var baseline_rects: Dictionary = {}
	for id: StringName in ids:
		var card: Control = screen.get_node("%MapCard_" + String(id)) as Control
		cards.append(card)
		var desc: Control = card.get_node("Margin/Body/Column/Description") as Control
		var title: Control = card.get_node("Margin/Body/Column/Name") as Control
		baseline_rects[id] = {
			"card": card.get_global_rect(),
			"desc": desc.get_global_rect(),
			"title": title.get_global_rect(),
		}

	var h_gap: float = cards[1].get_global_rect().position.x - cards[0].get_global_rect().end.x
	var v_gap: float = cards[2].get_global_rect().position.y - cards[0].get_global_rect().end.y
	_check(h_gap >= 36.0 and v_gap >= 28.0, "map-select-cards-well-separated",
		"h_gap=%.1f v_gap=%.1f" % [h_gap, v_gap])

	var max_shift: float = 0.0
	for target_id: StringName in ids:
		screen._select_map(target_id)
		await get_tree().process_frame
		await get_tree().process_frame
		for id: StringName in ids:
			var card: Control = screen.get_node("%MapCard_" + String(id)) as Control
			var desc: Control = card.get_node("Margin/Body/Column/Description") as Control
			var title: Control = card.get_node("Margin/Body/Column/Name") as Control
			var base: Dictionary = baseline_rects[id]
			for pair: Array in [
				[card.get_global_rect(), base["card"]],
				[desc.get_global_rect(), base["desc"]],
				[title.get_global_rect(), base["title"]],
			]:
				var cur: Rect2 = pair[0]
				var orig: Rect2 = pair[1]
				max_shift = maxf(max_shift, cur.position.distance_to(orig.position))
				max_shift = maxf(max_shift, cur.size.distance_to(orig.size))
	_check(max_shift <= 0.1, "map-select-zero-layout-shift-on-change", "max_shift=%.3f" % max_shift)
	screen.queue_free()
	await get_tree().process_frame


func _test_sudden_death_falling_stones() -> void:
	var main: MatchController = await _open_main(&"garden_arena", false)
	main.remaining_time = Constants.SUDDEN_DEATH_START_SECONDS + 0.05
	await _wait_physics(10)
	var sd: SuddenDeathSystem = main.sudden_death_system
	_check(sd != null and sd.is_active(), "sudden-death-activates-at-30s")

	# Advance past grace period so warnings appear
	await _wait_physics(int((Constants.SUDDEN_DEATH_GRACE_SECONDS + 0.3) * 60.0))
	var warnings: Dictionary = sd.get_warning_cells()
	_check(not warnings.is_empty(), "sudden-death-schedules-warning")

	# Verify warnings are propagated into TokenSystem danger cells for AI avoidance
	var danger: Dictionary = main.token_system.get_danger_cells()
	var danger_matched: bool = false
	for warned_cell: Variant in warnings.keys():
		if danger.has(Vector2i(warned_cell)):
			danger_matched = true
			break
	_check(danger_matched, "sudden-death-warnings-visible-to-ai")

	# Test stone landing on an actor + pickup: damages actor, ejects to walkable cell, clears pickup
	var target_cell: Vector2i = Vector2i(1, 2)
	main.pickup_system.spawn_pickup(target_cell, Pickup.Type.SPEED)
	main.player.health = Constants.INITIAL_HEALTH
	main.player.has_shield = false
	main.player.invincible_remaining = 0.0
	main.player.controls_enabled = true
	main.player.teleport_to(target_cell)
	sd._land_stone(target_cell)
	_check(main.board.grid.get_cell(target_cell) == Grid.CellType.HARD_WALL and main.board.grid.is_falling_stone(target_cell),
		"sudden-death-landed-cell-becomes-falling-stone")
	_check(not main.pickup_system.has_pickup(target_cell), "sudden-death-clears-pickup-on-impact")
	_check(main.player.health == Constants.INITIAL_HEALTH - 1 and main.player.grid_position != target_cell
		and main.board.grid.is_walkable(main.player.grid_position),
		"sudden-death-damages-and-ejects-actor-safely",
		"hp=%d cell=%s" % [main.player.health, str(main.player.grid_position)])

	# Verify safe center 3x3 around (8, 7) is never in spiral cells
	var center_x: int = main.board.grid.size.x / 2
	var center_y: int = main.board.grid.size.y / 2
	var center_protected: bool = true
	for cell: Vector2i in sd._spiral_cells:
		if absi(cell.x - center_x) <= 1 and absi(cell.y - center_y) <= 1:
			center_protected = false
			break
	_check(center_protected, "sudden-death-preserves-center-3x3")
	await _close_main(main)


func _test_no_time_limit_and_pickup_auto_despawn() -> void:
	var main: MatchController = await _open_main(&"garden_arena", false)
	for actor: Player in main.actors:
		actor.invincible_remaining = 9999.0
		if actor != main.player:
			actor.set_physics_process(false)

	# 0) Verify larger 17x15 map and organic random obstacle generation
	_check(main.board.grid.size == Vector2i(17, 15), "map-size-is-17x15", str(main.board.grid.size))
	var first_cells: Array[int] = main.board.grid.cells.duplicate()
	var crates_count: int = 0
	var inner_pillars: int = 0
	for y: int in range(1, main.board.grid.size.y - 1):
		for x: int in range(1, main.board.grid.size.x - 1):
			var t: int = main.board.grid.get_cell(Vector2i(x, y))
			if t == Grid.CellType.CRATE:
				crates_count += 1
			elif t == Grid.CellType.HARD_WALL:
				inner_pillars += 1
	_check(crates_count >= 40 and inner_pillars >= 18, "random-obstacles-are-dense",
		"crates=%d pillars=%d" % [crates_count, inner_pillars])
	main.board.load_map(&"garden_arena", true)
	var varied: bool = main.board.grid.cells != first_cells
	_check(varied, "random-obstacles-vary-across-matches")

	# 1) Default match has time_limit_enabled == false and never ends by timeout; Sudden Death starts at 60s
	_check(not main.time_limit_enabled, "no-time-limit-default-disabled")
	main.elapsed_time = Constants.SUDDEN_DEATH_ELAPSED_SECONDS + 0.1
	await _wait_physics(10)
	_check(not main.match_over and main.elapsed_time >= 60.0,
		"no-time-limit-never-times-out", "elapsed=%.2f over=%s" % [main.elapsed_time, str(main.match_over)])
	_check(main.sudden_death_system.is_active(), "no-time-limit-triggers-sudden-death-at-60s")

	# 2) Uncollected pickup automatically despawns when lifetime_remaining expires
	main.sudden_death_system.stop()
	var test_cell: Vector2i = Vector2i(5, 5)
	main.board.grid.set_cell(test_cell, Grid.CellType.FLOOR)
	main.pickup_system.remove_pickup_at(test_cell)
	while main.pickup_system.get_pickup_count() >= Constants.PICKUP_MAX_ON_MAP:
		var cells: Array[Vector2i] = main.pickup_system.get_pickup_cells()
		main.pickup_system.remove_pickup_at(cells[0])
	main.player.teleport_to(Vector2i(1, 1))
	var spawned: bool = main.pickup_system.spawn_pickup(test_cell, Pickup.Type.RANGE)
	var pickup: Pickup = main.pickup_system._pickups.get(test_cell) as Pickup
	_check(spawned and pickup != null and is_equal_approx(pickup.lifetime_remaining, Constants.PICKUP_LIFETIME_SECONDS),
		"pickup-has-initial-lifetime")
	if pickup != null:
		pickup.lifetime_remaining = 0.05
		await _wait_physics(6)
		_check(not main.pickup_system.has_pickup(test_cell), "pickup-auto-despawns-when-uncollected")

	await _close_main(main)


func _test_bot_difficulty_selection() -> void:
	# 1) Session validation and UI selector on MapSelectScreen
	Session.set_bot_difficulty(&"normal")
	var screen: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var hard_btn: Button = screen.get_node_or_null("Margin/Layout/Header/HeaderRow/DifficultySelector/DifficultyButton_hard") as Button
	var easy_btn: Button = screen.get_node_or_null("Margin/Layout/Header/HeaderRow/DifficultySelector/DifficultyButton_easy") as Button
	_check(hard_btn != null and easy_btn != null, "map-select-has-difficulty-buttons")
	if hard_btn != null:
		hard_btn.pressed.emit()
		_check(Session.bot_difficulty == &"hard", "difficulty-button-updates-session-hard")
	screen.queue_free()
	await get_tree().process_frame

	# 2) Match applies difficulty to bots (speed scale, ranged targeting, HUD status)
	var main: MatchController = await _open_main(&"garden_arena", true)
	var bot: Bot = main.bot_gpt
	_check(bot.difficulty == &"hard" and bot.get_current_speed() > Constants.INITIAL_MOVE_SPEED,
		"hard-bot-applies-speed-and-difficulty",
		"diff=%s speed=%.1f" % [String(bot.difficulty), bot.get_current_speed()])
	_check(main.match_hud.actor_statuses[1].text.contains("困难"),
		"hud-shows-bot-difficulty", main.match_hud.actor_statuses[1].text)

	bot.blast_range = 5
	var hard_goals: Dictionary = bot._make_crate_goals({})
	bot.apply_difficulty(&"easy")
	var easy_goals: Dictionary = bot._make_crate_goals({})
	_check(hard_goals.size() > easy_goals.size() and bot.get_current_speed() < Constants.INITIAL_MOVE_SPEED,
		"difficulty-scales-speed-and-ranged-goals",
		"hard_goals=%d easy_goals=%d easy_speed=%.1f" % [hard_goals.size(), easy_goals.size(), bot.get_current_speed()])

	Session.set_bot_difficulty(&"normal")
	await _close_main(main)


func _test_bot_walks_on_conveyor_and_kick_slide() -> void:
	# 1) Bot must NOT treat conveyor belts as obstacles on terraced_nursery!
	var main: MatchController = await _open_main(&"terraced_nursery", true)
	var bot: Bot = main.bot_gpt
	var conveyor_cell: Vector2i = Vector2i(4, 3)
	_check(main.board.grid.get_gimmick_type(conveyor_cell) == Grid.GimmickType.CONVEYOR,
		"terraced-has-conveyor-cell")
	_check(bot._can_occupy(conveyor_cell), "bot-can-walk-on-conveyor-belt")

	# 2) Kick pickup has longer lifetime (26s) and prevents duplicate spawn on map
	var pickups: PickupSystem = main.pickup_system
	for c: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(c)
	var kick_cell: Vector2i = Vector2i(2, 1)
	main.board.grid.set_cell(kick_cell, Grid.CellType.FLOOR)
	main.board.sync_grid()
	var spawned: bool = pickups.spawn_pickup(kick_cell, Pickup.Type.KICK)
	var kick_pickup: Pickup = pickups._pickups.get(kick_cell) as Pickup
	_check(spawned and kick_pickup != null
		and is_equal_approx(kick_pickup.lifetime_remaining, Constants.PICKUP_KICK_LIFETIME_SECONDS)
		and kick_pickup.lifetime_remaining > Constants.PICKUP_LIFETIME_SECONDS,
		"kick-pickup-has-longer-lifetime")
	_check(not pickups._can_spawn_kick_pickup(), "kick-pickup-no-duplicate-on-map")

	# 3) Walk-to-kick requires picking up the Kick Glove first
	var player: Player = main.player
	var tokens: TokenSystem = main.token_system
	for x: int in range(3, 9):
		main.board.grid.set_cell(Vector2i(x, 1), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(9, 1), Grid.CellType.HARD_WALL)
	main.board.sync_grid()
	player.teleport_to(Vector2i(3, 1))
	tokens.try_place_token(Vector2i(4, 1), bot, 3, 2)
	var bomb: Token = tokens.get_token_at(Vector2i(4, 1))
	bomb.fuse_remaining = 99.0
	bomb.collision_layer = 4
	Input.action_press(&"move_right")
	await _wait_physics(18)
	Input.action_release(&"move_right")
	_check(not player.can_kick and bomb.cell == Vector2i(4, 1) and not bomb.is_sliding(),
		"cannot-kick-before-picking-up-glove", "cell=%s" % str(bomb.cell))

	# 4) Collect Kick Glove -> unlocks can_kick -> walk-into bomb kicks it across lane to wall at (8, 1)!
	pickups.set_physics_process(true)
	player.teleport_to(kick_cell)
	await _wait_physics(3)
	_check(player.can_kick, "collecting-kick-glove-unlocks-kick")
	player.teleport_to(Vector2i(3, 1))
	Input.action_press(&"move_right")
	await _wait_physics(16)
	Input.action_release(&"move_right")
	await _wait_physics(40)
	_check(bomb.cell == Vector2i(8, 1) and not bomb.is_sliding(),
		"kicked-bomb-slides-high-speed-and-stops-at-wall", "cell=%s sliding=%s" % [str(bomb.cell), str(bomb.is_sliding())])

	await _close_main(main)


func _test_off_axis_kick_shield_countdown_and_floating_text() -> void:
	# 1) 1.5s "3-2-1-开战！" start countdown locks controls then unlocks automatically
	var cd_main: MatchController = await _open_main(&"garden_arena", false, false)
	_check(cd_main.countdown_active and not cd_main.player.controls_enabled,
		"start-countdown-locks-controls")
	await _wait_physics(98)
	_check(not cd_main.countdown_active and cd_main.player.controls_enabled,
		"start-countdown-unlocks-after-1-5s",
		"active=%s ctrl=%s" % [str(cd_main.countdown_active), str(cd_main.player.controls_enabled)])
	await _close_main(cd_main)

	# 2) Off-axis kick tolerance: misaligned +16px vertically still kicks the bomb instead of sliding around it!
	var main: MatchController = await _open_main(&"garden_arena", true, true)
	var player: Player = main.player
	var tokens: TokenSystem = main.token_system
	var pickups: PickupSystem = main.pickup_system
	for x: int in range(3, 9):
		main.board.grid.set_cell(Vector2i(x, 1), Grid.CellType.FLOOR)
		main.board.grid.set_cell(Vector2i(x, 2), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(9, 1), Grid.CellType.HARD_WALL)
	main.board.sync_grid()

	player.can_kick = true
	player.teleport_to(Vector2i(3, 1))
	player.global_position.y += 16.0
	player.sync_grid_position()
	tokens.try_place_token(Vector2i(4, 1), main.bot_gpt, 3, 2)
	var off_bomb: Token = tokens.get_token_at(Vector2i(4, 1))
	off_bomb.fuse_remaining = 99.0
	off_bomb.collision_layer = 4
	Input.action_press(&"move_right")
	await _wait_physics(16)
	Input.action_release(&"move_right")
	await _wait_physics(40)
	_check(off_bomb.cell == Vector2i(8, 1), "off-axis-kick-succeeds-within-tolerance",
		"cell=%s" % str(off_bomb.cell))

	# 3) Shield Petal pickup + floating text + damage absorption!
	var floating_texts: Array[String] = []
	var on_ft: Callable = func(_pos: Vector2, txt: String, _col: Color) -> void:
		floating_texts.append(txt)
	Events.floating_text_requested.connect(on_ft)

	for c: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(c)
	var shield_cell: Vector2i = Vector2i(2, 1)
	var spawned: bool = pickups.spawn_pickup(shield_cell, Pickup.Type.SHIELD)
	var shield_pickup: Pickup = pickups._pickups.get(shield_cell) as Pickup
	_check(spawned and shield_pickup != null and is_equal_approx(shield_pickup.lifetime_remaining, Constants.PICKUP_SHIELD_LIFETIME_SECONDS),
		"shield-pickup-spawns-with-22s-lifetime")

	pickups.set_physics_process(true)
	player.has_shield = false
	player.teleport_to(shield_cell)
	await _wait_physics(3)
	_check(player.has_shield and floating_texts.has("护盾!"), "shield-pickup-grants-shield-and-floating-text",
		str(floating_texts))

	# Taking damage with shield blocks HP loss and spawns "护盾抵挡!"
	player.health = Constants.INITIAL_HEALTH
	player.invincible_remaining = 0.0
	player.controls_enabled = true
	var hp_lost: bool = player.take_damage()
	_check(not hp_lost and not player.has_shield and player.health == Constants.INITIAL_HEALTH
		and floating_texts.has("护盾抵挡!"),
		"shield-blocks-explosion-damage", "hp=%d shield=%s texts=%s" % [player.health, str(player.has_shield), str(floating_texts)])

	# Next damage after invincibility deducts 1 HP and spawns "-1 生命"
	player.invincible_remaining = 0.0
	var real_hit: bool = player.take_damage()
	_check(real_hit and player.health == Constants.INITIAL_HEALTH - 1 and floating_texts.has("-1 生命"),
		"damage-spawns-floating-text", "hp=%d texts=%s" % [player.health, str(floating_texts)])

	# Verify FloatingText node was actually added as a child of MatchController
	var has_ft_node: bool = false
	for child: Node in main.get_children():
		if child is FloatingText:
			has_ft_node = true
			break
	_check(has_ft_node, "floating-text-node-spawned-in-match")

	Events.floating_text_requested.disconnect(on_ft)
	await _close_main(main)


func _test_shield_bubble_and_laser_gun() -> void:
	var main: MatchController = await _open_main(&"garden_arena", true)
	var board: Board = main.board
	var player: Player = main.player
	var tokens: TokenSystem = main.token_system
	var pickups: PickupSystem = main.pickup_system
	var bot1: Bot = main.actors[1] as Bot
	var bot2: Bot = main.actors[2] as Bot

	# Clear straight horizontal test lane (1,1)..(9,1), place crate at (8,1)
	for x: int in range(1, 10):
		board.grid.set_cell(Vector2i(x, 1), Grid.CellType.FLOOR)
	board.grid.set_cell(Vector2i(8, 1), Grid.CellType.CRATE)
	board.sync_grid()
	for c: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(c)

	# 1) Foreground ShieldBubble visibility check on Bot2
	bot2.health = Constants.INITIAL_HEALTH
	bot2.invincible_remaining = 0.0
	bot2.controls_enabled = true
	bot2.has_shield = true
	bot2._sync_shield_visual()
	_check(bot2._shield_bubble != null and bot2._shield_bubble.z_index > 0 and bot2._shield_bubble.visible,
		"shield-bubble-foreground-visible-when-shielded")

	# 2) Spawn & collect Laser Gun pickup
	var floating_texts: Array[String] = []
	var on_ft: Callable = func(_pos: Vector2, txt: String, _col: Color) -> void:
		floating_texts.append(txt)
	Events.floating_text_requested.connect(on_ft)

	var laser_cell: Vector2i = Vector2i(2, 1)
	var spawned: bool = pickups.spawn_pickup(laser_cell, Pickup.Type.LASER)
	var laser_pickup: Pickup = pickups._pickups.get(laser_cell) as Pickup
	_check(spawned and laser_pickup != null and is_equal_approx(laser_pickup.lifetime_remaining, Constants.PICKUP_LASER_LIFETIME_SECONDS),
		"laser-pickup-spawns-with-24s-lifetime")

	pickups.set_physics_process(true)
	player.teleport_to(laser_cell)
	await _wait_physics(3)
	_check(player.laser_charges == Constants.LASER_MAX_CHARGES
		and floating_texts.has("激光枪 ×%d!" % Constants.LASER_MAX_CHARGES),
		"laser-pickup-grants-charges-and-floating-text",
		"charges=%d texts=%s" % [player.laser_charges, str(floating_texts)])

	# 3) Place Bot1 (unshielded) at (4,1) and Bot2 (shielded) at (6,1), aim right and press Space
	bot1.health = Constants.INITIAL_HEALTH
	bot1.invincible_remaining = 0.0
	bot1.controls_enabled = true
	bot1.has_shield = false
	bot1.teleport_to(Vector2i(4, 1))
	bot2.teleport_to(Vector2i(6, 1))

	player.facing_direction = Vector2i.RIGHT
	player.controls_enabled = true
	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	await _wait_physics(2)

	var has_laser_beam: bool = false
	for child: Node in tokens.get_children():
		if child is LaserBeam:
			has_laser_beam = true
			break

	_check(not tokens.has_token(laser_cell) and player.laser_charges == Constants.LASER_MAX_CHARGES - 1 and has_laser_beam,
		"laser-space-fires-beam-instead-of-bomb",
		"has_token=%s charges=%d beam=%s" % [str(tokens.has_token(laser_cell)), player.laser_charges, str(has_laser_beam)])
	_check(bot1.health == Constants.INITIAL_HEALTH - 1,
		"laser-damages-unshielded-enemy-in-line", "bot1_hp=%d" % bot1.health)
	_check(bot2.health == Constants.INITIAL_HEALTH and not bot2.has_shield and not bot2._shield_bubble.visible,
		"laser-breaks-enemy-shield-without-hp-loss",
		"bot2_hp=%d shield=%s bubble=%s" % [bot2.health, str(bot2.has_shield), str(bot2._shield_bubble.visible)])
	_check(board.grid.get_cell(Vector2i(8, 1)) == Grid.CellType.FLOOR,
		"laser-destroys-crate-in-path", "tile=%d" % board.grid.get_cell(Vector2i(8, 1)))

	# 4) Spend remaining charges, then Space reverts to normal Token placement
	player.laser_charges = 1
	player._laser_cooldown_remaining = 0.0
	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	await _wait_physics(2)
	_check(player.laser_charges == 0 and not tokens.has_token(laser_cell),
		"laser-last-charge-consumed-cleanly")

	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	await _wait_physics(2)
	_check(tokens.has_token(laser_cell),
		"space-reverts-to-token-bomb-after-laser-empty")

	Events.floating_text_requested.disconnect(on_ft)
	await _close_main(main)


func _test_talents_heal_nectar_and_bot_laser_kick() -> void:
	# 1) Character Select Screen shows TalentBadge on all 4 cards
	var select_screen: CharacterSelectScreen = CHAR_SELECT_SCENE.instantiate() as CharacterSelectScreen
	get_tree().root.add_child(select_screen)
	await get_tree().process_frame
	var badges_ok: bool = true
	for cid: StringName in CharacterCatalog.get_ids():
		var card: Control = select_screen.get_node("%CharacterCard_" + String(cid)) as Control
		var badge: Node = card.get_node_or_null("Margin/Column/TalentBadge")
		if badge == null:
			badges_ok = false
	_check(badges_ok, "character-select-displays-all-talent-badges")
	select_screen.queue_free()
	await get_tree().process_frame

	# 2) All 4 starting talents applied accurately on match start
	var main: MatchController = await _open_main(&"garden_arena", true)
	var board: Board = main.board
	var player: Player = main.player
	var tokens: TokenSystem = main.token_system
	var pickups: PickupSystem = main.pickup_system

	var by_id: Dictionary = {}
	for actor: Player in main.actors:
		by_id[actor.character_id] = actor

	var actor_claude: Player = by_id.get(&"claude") as Player
	var actor_gpt: Player = by_id.get(&"gpt") as Player
	var actor_grok: Player = by_id.get(&"grok") as Player
	var actor_deepseek: Player = by_id.get(&"deepseek") as Player
	_check(actor_claude != null and actor_claude.has_shield, "talent-claude-starts-with-shield")
	_check(actor_gpt != null and actor_gpt.blast_range == Constants.INITIAL_BLAST_RANGE + Constants.TALENT_GPT_RANGE_BONUS,
		"talent-gpt-starts-with-bonus-range",
		"range=%d" % (actor_gpt.blast_range if actor_gpt != null else -1))
	_check(actor_grok != null and actor_grok.can_kick, "talent-grok-starts-with-kick")
	_check(actor_deepseek != null and is_equal_approx(actor_deepseek.move_speed, Constants.INITIAL_MOVE_SPEED + Constants.TALENT_DEEPSEEK_SPEED_BONUS),
		"talent-deepseek-starts-with-bonus-speed",
		"speed=%.1f" % (actor_deepseek.move_speed if actor_deepseek != null else -1.0))

	# 3) Healing Nectar pickup: only spawns when wounded, full HP cannot collect, wounded heals +1 HP
	for c: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(c)
	for actor: Player in main.actors:
		actor.health = Constants.INITIAL_HEALTH
	_check(not pickups._can_spawn_heal_pickup(), "heal-nectar-does-not-spawn-when-all-full-hp")

	player.health = Constants.INITIAL_HEALTH - 1
	_check(pickups._can_spawn_heal_pickup(), "heal-nectar-can-spawn-when-actor-wounded")

	var floating_texts: Array[String] = []
	var on_ft: Callable = func(_pos: Vector2, txt: String, _col: Color) -> void:
		floating_texts.append(txt)
	Events.floating_text_requested.connect(on_ft)

	for x: int in range(1, 10):
		board.grid.set_cell(Vector2i(x, 1), Grid.CellType.FLOOR)
	board.sync_grid()

	var heal_cell: Vector2i = Vector2i(2, 1)
	var heal_spawned: bool = pickups.spawn_pickup(heal_cell, Pickup.Type.HEAL)
	var heal_pickup: Pickup = pickups._pickups.get(heal_cell) as Pickup
	_check(heal_spawned and heal_pickup != null and is_equal_approx(heal_pickup.lifetime_remaining, Constants.PICKUP_HEAL_LIFETIME_SECONDS),
		"heal-nectar-spawns-with-24s-lifetime")

	# Full-HP bot cannot collect Heal Nectar
	var full_bot: Bot = main.actors[1] as Bot
	full_bot.health = Constants.INITIAL_HEALTH
	_check(not pickups.can_actor_collect_cell(full_bot, heal_cell), "heal-nectar-uncollectable-at-full-hp")

	# Wounded player collects Heal Nectar -> +1 HP and "+1 生命!" floating text
	pickups.set_physics_process(true)
	player.teleport_to(heal_cell)
	await _wait_physics(3)
	_check(player.health == Constants.INITIAL_HEALTH and floating_texts.has("+1 生命!"),
		"heal-nectar-restores-hp-and-floating-text",
		"hp=%d texts=%s" % [player.health, str(floating_texts)])

	# 4) Bot actively fires Laser Gun when lined up with enemy
	var bot_shooter: Bot = main.actors[1] as Bot
	bot_shooter.apply_difficulty(&"normal")
	bot_shooter.set_physics_process(true)
	bot_shooter.controls_enabled = true
	bot_shooter.laser_charges = 2
	bot_shooter._laser_cooldown_remaining = 0.0
	bot_shooter.teleport_to(Vector2i(2, 1))

	player.has_shield = false
	player.health = Constants.INITIAL_HEALTH
	player.invincible_remaining = 0.0
	player.controls_enabled = true
	player.teleport_to(Vector2i(6, 1))

	await _wait_physics(4)
	_check(bot_shooter.laser_charges == 1 and player.health == Constants.INITIAL_HEALTH - 1,
		"bot-actively-fires-laser-at-lined-up-enemy",
		"charges=%d player_hp=%d" % [bot_shooter.laser_charges, player.health])

	# 5) Bot with kick talent actively kicks adjacent bomb toward enemy
	bot_shooter.laser_charges = 0
	bot_shooter.can_kick = true
	bot_shooter._bot_kick_cooldown = 0.0
	bot_shooter._decision_remaining = 0.0
	bot_shooter.teleport_to(Vector2i(2, 1))
	player.teleport_to(Vector2i(7, 1))
	tokens.try_place_token(Vector2i(3, 1), main.actors[2], 3, 2)
	var kicked_token: Token = tokens.get_token_at(Vector2i(3, 1))
	kicked_token.fuse_remaining = 99.0
	kicked_token.collision_layer = 4

	await _wait_physics(8)
	_check(kicked_token.is_sliding() or kicked_token.cell.x > 3,
		"bot-actively-kicks-bomb-toward-enemy",
		"sliding=%s cell=%s" % [str(kicked_token.is_sliding()), str(kicked_token.cell)])

	Events.floating_text_requested.disconnect(on_ft)
	await _close_main(main)


func _test_gpt_up_walk_sprites_clean() -> void:
	var frames: SpriteFrames = CharacterCatalog.build_sprite_frames(&"gpt")
	_check(frames.get_frame_count(&"walk_up") == 3, "gpt-walk-up-three-frames")
	var all_clean: bool = true
	var detail: String = ""
	for i: int in range(3):
		var tex: Texture2D = frames.get_frame_texture(&"walk_up", i)
		if tex == null:
			all_clean = false
			continue
		var img: Image = tex.get_image()
		var rect: Rect2i = img.get_used_rect()
		var cx: float = float(rect.position.x) + float(rect.size.x) * 0.5
		if rect.size.y < 70 or absf(cx - 40.0) > 6.0:
			all_clean = false
			detail += "f%d=%s(cx=%.1f) " % [i + 1, str(rect), cx]
	_check(all_clean, "gpt-walk-up-consistent-size-and-centered", detail)


func _test_live_four_maps_no_errors() -> void:
	for map_id: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]:
		var main: MatchController = await _open_main(map_id, false)
		await _wait_physics(120)
		var bots_active: bool = true
		for index: int in range(1, main.actors.size()):
			var bot: Bot = main.actors[index] as Bot
			if bot.total_distance <= 0.0:
				bots_active = false
		_check(bots_active, "live-map-bots-active-" + String(map_id))
		await _close_main(main)


func _finish() -> void:
	if finished:
		return
	finished = true
	_release_inputs()
	get_tree().paused = false
	if failures.is_empty():
		print("ALL TESTS: SUCCESS")
	else:
		printerr("ALL TESTS: FAILURE count=%d (%s)" % [failures.size(), ", ".join(failures)])
	Audio.stop_all_and_quit()
