extends Node

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const TITLE_SCENE: PackedScene = preload("res://scenes/screens/title_screen.tscn")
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
	await _test_oversight_fixes_mega_merge_and_ghost_revenge()
	await _test_themed_tiles_and_stone_push_boost_pad_guard()
	await _test_persistent_player_ghost_and_garden_events()
	await _test_gold_rush_mode()
	await _test_revive_scale_and_new_offensive_weapons()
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


func _test_oversight_fixes_mega_merge_and_ghost_revenge() -> void:
	# 1) Character select dynamic talent stats + no duplicate difficulty selector
	var char_screen: CharacterSelectScreen = CHAR_SELECT_SCENE.instantiate() as CharacterSelectScreen
	get_tree().root.add_child(char_screen)
	await get_tree().process_frame
	char_screen._select_character(&"gpt")
	var detail_label: Label = char_screen.get_node("%DetailLabel") as Label
	var dup_diff: Node = char_screen.get_node_or_null("Margin/Layout/InfoBar/InfoMargin/InfoRow/DifficultySelector")
	_check(detail_label.text.contains("爆炸范围 5 格") and dup_diff == null,
		"character-select-dynamic-talent-stats-and-no-dup-difficulty",
		"text=%s dup=%s" % [detail_label.text, str(dup_diff != null)])
	char_screen.queue_free()
	await get_tree().process_frame

	# 2) Dedicated new SFX cues registered in Audio
	var sfx_ok: bool = (
		Audio.SFX_CUES.has(&"laser")
		and Audio.SFX_CUES.has(&"shield_block")
		and Audio.SFX_CUES.has(&"stone_drop")
		and Audio.SFX_CUES.has(&"fuse_merge")
		and Audio.SFX_CUES.has(&"ghost_revive")
		and Audio.SFX_CUES.has(&"freeze")
		and Audio.SFX_CUES.has(&"fireball")
	)
	_check(sfx_ok, "dedicated-sfx-cues-registered")

	# 3) Countdown pauses initial pickup lifetime decay
	var cd_main: MatchController = await _open_main(&"garden_arena", false, false)
	await _wait_physics(20)
	var all_pickups_full_life: bool = true
	for cell: Vector2i in cd_main.pickup_system.get_pickup_cells():
		var pk: Pickup = cd_main.pickup_system._pickups.get(cell) as Pickup
		if pk != null:
			var expected: float = Constants.PICKUP_LIFETIME_SECONDS
			match pk.pickup_type:
				Pickup.Type.KICK: expected = Constants.PICKUP_KICK_LIFETIME_SECONDS
				Pickup.Type.SHIELD: expected = Constants.PICKUP_SHIELD_LIFETIME_SECONDS
				Pickup.Type.LASER: expected = Constants.PICKUP_LASER_LIFETIME_SECONDS
				Pickup.Type.HEAL: expected = Constants.PICKUP_HEAL_LIFETIME_SECONDS
				Pickup.Type.FREEZE: expected = Constants.PICKUP_FREEZE_LIFETIME_SECONDS
				Pickup.Type.FIREBALL: expected = Constants.PICKUP_FIREBALL_LIFETIME_SECONDS
			if not is_equal_approx(pk.lifetime_remaining, expected):
				all_pickups_full_life = false
	_check(cd_main.countdown_active and all_pickups_full_life, "pickup-lifetime-paused-during-countdown")
	await _close_main(cd_main)

	# 4) Sudden Death landing on one Portal clears its partner Portal too (rose_corridor)
	var rose_main: MatchController = await _open_main(&"rose_corridor", true, true)
	var portal_cells: Array[Vector2i] = []
	for g_val: Variant in rose_main.board.grid.gimmicks.keys():
		var c: Vector2i = Vector2i(g_val)
		if rose_main.board.grid.get_gimmick_type(c) == Grid.GimmickType.PORTAL:
			portal_cells.append(c)
	_check(portal_cells.size() == 2, "rose-corridor-has-two-portals")
	if portal_cells.size() == 2:
		rose_main.sudden_death_system._land_stone(portal_cells[0])
		_check(
			rose_main.board.grid.get_gimmick_type(portal_cells[1]) != Grid.GimmickType.PORTAL
			and not rose_main.gimmick_system._portal_pairs.has(portal_cells[1]),
			"sudden-death-clears-paired-portal"
		)
	await _close_main(rose_main)

	# 5) Stone-block randomization preserves connectivity (starleaf_plaza)
	var star_main: MatchController = await _open_main(&"starleaf_plaza", true, true)
	var connected_all: bool = true
	for _trial: int in range(5):
		star_main.board.load_map(&"starleaf_plaza", true)
		if not star_main.board._spawns_connected():
			connected_all = false
	_check(connected_all, "stone-block-randomization-preserves-connectivity")
	await _close_main(star_main)

	# 6) Kick-Merge Giant Golden Token + sliding danger prediction + crate piercing!
	var main: MatchController = await _open_main(&"garden_arena", true, true)
	var board: Board = main.board
	var tokens: TokenSystem = main.token_system
	var player: Player = main.player
	for x: int in range(1, 12):
		board.grid.set_cell(Vector2i(x, 1), Grid.CellType.FLOOR)
	board.grid.set_cell(Vector2i(8, 1), Grid.CellType.CRATE)
	board.grid.set_cell(Vector2i(9, 1), Grid.CellType.CRATE)
	board.sync_grid()

	player.teleport_to(Vector2i(1, 1))
	tokens.try_place_token(Vector2i(3, 1), player, 3, 5)
	tokens.try_place_token(Vector2i(6, 1), main.bot_gpt, 3, 5)
	var bomb_a: Token = tokens.get_token_at(Vector2i(3, 1))
	var bomb_b: Token = tokens.get_token_at(Vector2i(6, 1))
	bomb_a.fuse_remaining = 99.0
	bomb_b.fuse_remaining = 99.0
	bomb_a.collision_layer = 4
	bomb_b.collision_layer = 4

	var kicked: bool = tokens.try_kick_token(player, Vector2i(2, 1), Vector2i.RIGHT)
	# Immediately verify sliding danger prediction covers path ahead (4,1) and (5,1)
	var slide_danger: Dictionary = tokens.get_danger_cells()
	_check(kicked and slide_danger.has(Vector2i(4, 1)) and slide_danger.has(Vector2i(5, 1)),
		"sliding-token-danger-predicted-ahead")

	# Advance physics until bomb_a slams into bomb_b and merges into Giant Golden Token!
	await _wait_physics(30)
	var mega: Token = tokens.get_token_at(Vector2i(6, 1))
	_check(
		mega != null and mega.is_mega
		and mega.blast_range == 3 + Constants.MEGA_TOKEN_RANGE_BONUS
		and mega.fuse_remaining <= Constants.MEGA_TOKEN_FUSE_SECONDS,
		"kick-merge-creates-giant-golden-token",
		"mega=%s range=%d fuse=%.2f" % [str(mega != null and mega.is_mega), mega.blast_range if mega != null else -1, mega.fuse_remaining if mega != null else -1.0]
	)
	if mega != null:
		# Detonate Mega Token (range 5 -> arm 2 -> hits (7,1), (8,1) crate, wait: let's bump range to 7 so arm 3 hits both (8,1) and (9,1) crates!)
		mega.blast_range = 7
		mega.fuse_remaining = 0.02
		await _wait_physics(4)
		_check(
			board.grid.get_cell(Vector2i(8, 1)) == Grid.CellType.FLOOR
			and board.grid.get_cell(Vector2i(9, 1)) == Grid.CellType.FLOOR,
			"mega-token-pierces-multiple-crates",
			"c8=%d c9=%d" % [board.grid.get_cell(Vector2i(8, 1)), board.grid.get_cell(Vector2i(9, 1))]
		)

	# 7) Ghost Revenge: eliminated bot becomes ghost, throws ghost bomb, eliminates enemy -> REVIVES!
	var ghost_sys: GhostRevengeSystem = main.ghost_revenge_system
	var bot1: Bot = main.bot_gpt
	var bot2: Bot = main.bot_grok
	bot1.has_shield = false
	bot1.health = 1
	bot1.invincible_remaining = 0.0
	bot1.controls_enabled = true
	bot1.take_damage()
	await _wait_physics(4)
	_check(not bot1.alive and ghost_sys.has_ghost(bot1) and bot1.is_ghost,
		"eliminated-bot-spawns-revenge-ghost")

	# Ghost bomb kills bot2 -> bot1 immediately revives!
	bot2.has_shield = false
	bot2.health = 1
	bot2.invincible_remaining = 0.0
	bot2.controls_enabled = true
	bot2.teleport_to(Vector2i(5, 1))
	var gbomb: Token = tokens.try_place_ghost_token(Vector2i(5, 1), bot1)
	_check(gbomb != null and gbomb.is_ghost_bomb, "ghost-can-throw-spectral-bomb")
	if gbomb != null:
		gbomb.fuse_remaining = 0.02
		await _wait_physics(5)
		_check(
			not bot2.alive and bot1.alive and bot1.visible and bot1.health == 1 and not ghost_sys.has_ghost(bot1),
			"ghost-revives-after-eliminating-opponent",
			"bot2_alive=%s bot1_alive=%s bot1_vis=%s bot1_hp=%d" % [str(bot2.alive), str(bot1.alive), str(bot1.visible), bot1.health]
		)

	# 8) Session career stats recording
	var prev_matches: int = Session.matches_played
	var prev_wins: int = Session.wins
	Session.record_match_result(true, 2)
	_check(Session.matches_played == prev_matches + 1 and Session.wins == prev_wins + 1 and Session.win_streak >= 1,
		"session-career-stats-recorded")

	await _close_main(main)


func _test_themed_tiles_and_stone_push_boost_pad_guard() -> void:
	# 1) All 4 maps load distinct themed border / pillar / crate textures
	var main: MatchController = await _open_main(&"garden_arena", true, true)
	var seen_borders: Dictionary = {}
	var seen_pillars: Dictionary = {}
	var seen_crates: Dictionary = {}
	for map_id: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]:
		main.board.load_map(map_id, false)
		var theme: Dictionary = main.board.get_theme_textures()
		var b_tex: Texture2D = theme.get("border") as Texture2D
		var p_tex: Texture2D = theme.get("pillar") as Texture2D
		var c_tex: Texture2D = theme.get("crate") as Texture2D
		if b_tex != null:
			seen_borders[b_tex.resource_path] = true
		if p_tex != null:
			seen_pillars[p_tex.resource_path] = true
		if c_tex != null:
			seen_crates[c_tex.resource_path] = true
	_check(seen_borders.size() == 4 and seen_pillars.size() == 4 and seen_crates.size() == 4,
		"all-four-maps-use-distinct-themed-wall-pillar-crate-textures",
		"borders=%d pillars=%d crates=%d" % [seen_borders.size(), seen_pillars.size(), seen_crates.size()])

	# 2) Pushing STONE_BLOCK onto a BOOST_PAD or CONVEYOR gimmick is cleanly blocked
	main.board.load_map(&"starleaf_plaza", false)
	var board: Board = main.board
	var tokens: TokenSystem = main.token_system
	var boost_cell: Vector2i = Vector2i(-1, -1)
	for g_val: Variant in board.grid.gimmicks.keys():
		var c: Vector2i = Vector2i(g_val)
		if board.grid.get_gimmick_type(c) == Grid.GimmickType.BOOST_PAD:
			boost_cell = c
			break
	_check(boost_cell.x >= 0, "starleaf-has-boost-pad-for-push-test")
	if boost_cell.x >= 0:
		var stone_cell: Vector2i = boost_cell + Vector2i.LEFT
		var pusher_cell: Vector2i = stone_cell + Vector2i.LEFT
		board.grid.set_cell(pusher_cell, Grid.CellType.FLOOR)
		board.grid.set_cell(stone_cell, Grid.CellType.STONE_BLOCK)
		board.grid.set_cell(boost_cell, Grid.CellType.FLOOR)
		board.sync_grid()
		main.player.teleport_to(pusher_cell)
		var pushed_onto_boost: bool = tokens.try_push_stone(main.player, pusher_cell, Vector2i.RIGHT)
		_check(
			not pushed_onto_boost
			and board.grid.get_cell(stone_cell) == Grid.CellType.STONE_BLOCK
			and board.grid.get_cell(boost_cell) == Grid.CellType.FLOOR,
			"stone-push-blocked-by-boost-pad",
			"pushed=%s stone=%d boost_tile=%d" % [str(pushed_onto_boost), board.grid.get_cell(stone_cell), board.grid.get_cell(boost_cell)]
		)

	await _close_main(main)


func _test_persistent_player_ghost_and_garden_events() -> void:
	# 1) Player Ghost persists indefinitely (no 12s timeout) & throws bomb cleanly via Space even from corner (0,0)
	var main: MatchController = await _open_main(&"garden_arena", true, true)
	var board: Board = main.board
	var tokens: TokenSystem = main.token_system
	var pickups: PickupSystem = main.pickup_system
	var player: Player = main.player
	var ghost_sys: GhostRevengeSystem = main.ghost_revenge_system
	var events_sys: GardenEventSystem = main.garden_event_system

	player.has_shield = false
	player.health = 1
	player.invincible_remaining = 0.0
	player.controls_enabled = true
	player.take_damage()
	await _wait_physics(4)
	_check(not player.alive and ghost_sys.has_player_ghost() and not main.match_over,
		"player-becomes-persistent-ghost-when-multi-bots-alive")

	# Simulate 20 seconds of ghost physics -> player ghost must STILL exist and match must NOT end!
	ghost_sys._physics_process(20.0)
	_check(ghost_sys.has_player_ghost() and not main.match_over,
		"player-ghost-persists-without-timeout")

	# Position player ghost at exact corner (0,0) and press Space -> must throw spectral bomb into arena!
	var gdata: Dictionary = ghost_sys._ghosts[player] as Dictionary
	gdata["perimeter_pos"] = 0.0
	gdata["throw_cooldown"] = 0.0
	var tokens_before: int = tokens.get_active_tokens().size()
	Input.action_press(&"place_token")
	await _wait_physics(3)
	Input.action_release(&"place_token")
	var tokens_after: int = tokens.get_active_tokens().size()
	_check(tokens_after == tokens_before + 1 and ghost_sys.get_player_ghost_throw_cooldown() > 0.0,
		"player-ghost-throws-bomb-from-corner-via-space",
		"before=%d after=%d cd=%.2f" % [tokens_before, tokens_after, ghost_sys.get_player_ghost_throw_cooldown()])

	# 2) Garden Events: Petal Wind (drifts bombs 2 cells), Compute Overload (1.2s fuse + 15% speed), Golden Airdrop (3 rare center pickups)
	# Clear lane (1..10, 1) and remove existing tokens
	for t: Token in tokens.get_active_tokens().duplicate():
		tokens.destroy_token_at(t.cell)
	for x: int in range(1, 11):
		board.grid.set_cell(Vector2i(x, 1), Grid.CellType.FLOOR)
	board.sync_grid()

	# 2a) Petal Wind drifts placed bomb by exactly 2 cells to the right
	events_sys.trigger_event(GardenEventSystem.EventType.PETAL_WIND, Vector2i.RIGHT)
	tokens.try_place_token(Vector2i(3, 1), main.bot_gpt, 3, 5)
	var wind_bomb: Token = tokens.get_token_at(Vector2i(3, 1))
	_check(wind_bomb != null and wind_bomb.is_wind_drifting(), "petal-wind-starts-bomb-drift")
	if wind_bomb != null:
		wind_bomb.fuse_remaining = 99.0
		await _wait_physics(80)
		_check(wind_bomb.cell == Vector2i(5, 1) and not wind_bomb.is_wind_drifting(),
			"petal-wind-drifts-bomb-two-cells", "cell=%s" % str(wind_bomb.cell))

	# 2b) Compute Overload: 1.2s fuse + 1.15x speed, reverts cleanly when ended
	var base_speed: float = main.bot_grok.move_speed * main.bot_grok._speed_scale
	events_sys.trigger_event(GardenEventSystem.EventType.COMPUTE_OVERLOAD)
	tokens.try_place_token(Vector2i(7, 1), main.bot_grok, 3, 5)
	var fast_bomb: Token = tokens.get_token_at(Vector2i(7, 1))
	_check(
		fast_bomb != null and is_equal_approx(fast_bomb.fuse_remaining, Constants.GARDEN_EVENT_OVERLOAD_FUSE_SECONDS)
		and is_equal_approx(main.bot_grok.get_current_speed(), base_speed * Constants.GARDEN_EVENT_OVERLOAD_SPEED_SCALE),
		"compute-overload-shortens-fuse-and-boosts-speed",
		"fuse=%.2f speed=%.2f expected=%.2f" % [
			fast_bomb.fuse_remaining if fast_bomb != null else -1.0,
			main.bot_grok.get_current_speed(),
			base_speed * Constants.GARDEN_EVENT_OVERLOAD_SPEED_SCALE,
		]
	)
	events_sys._clear_current_event()
	_check(is_equal_approx(main.bot_grok.get_current_speed(), base_speed),
		"compute-overload-reverts-speed-on-end")

	# 2c) Golden Airdrop: drops 3 rare pickups (LASER, SHIELD, HEAL) inside center 3x3
	for c: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(c)
	events_sys.trigger_event(GardenEventSystem.EventType.GOLDEN_AIRDROP)
	var cx: int = board.grid.size.x / 2
	var cy: int = board.grid.size.y / 2
	var center_rare_types: Dictionary = {}
	for cell: Vector2i in pickups.get_pickup_cells():
		if absi(cell.x - cx) <= 1 and absi(cell.y - cy) <= 1:
			var pk: Pickup = pickups._pickups.get(cell) as Pickup
			if pk != null:
				center_rare_types[pk.pickup_type] = true
	_check(
		center_rare_types.has(Pickup.Type.LASER)
		and center_rare_types.has(Pickup.Type.SHIELD)
		and center_rare_types.has(Pickup.Type.HEAL),
		"golden-airdrop-drops-three-rare-pickups-in-center",
		"types=%s" % str(center_rare_types.keys())
	)

	# 2d) Auto-trigger every 25s
	events_sys._clear_current_event()
	events_sys.next_event_in = 0.05
	main.set_physics_process(true)
	await _wait_physics(6)
	_check(events_sys.is_event_active(), "garden-event-auto-triggers-on-interval")

	# 3) While player is a persistent ghost, when bots eliminate each other down to 1 survivor, match ends cleanly as DEFEAT
	for bot: Bot in [main.bot_gpt, main.bot_grok]:
		bot.has_shield = false
		bot.health = 1
		bot.invincible_remaining = 0.0
		bot.controls_enabled = true
		bot.take_damage()
	await _wait_physics(4)
	_check(main.match_over and main.match_hud.result_visible,
		"persistent-ghost-match-ends-when-single-bot-remains")

	await _close_main(main)


func _test_gold_rush_mode() -> void:
	# 1) MapSelectScreen mode switch toggles Session.game_mode cleanly
	Session.set_game_mode(&"survival")
	var screen: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var gold_btn: Button = screen.get_node_or_null("Margin/Layout/Actions/ModeSelector/ModeButton_gold_rush") as Button
	var surv_btn: Button = screen.get_node_or_null("Margin/Layout/Actions/ModeSelector/ModeButton_survival") as Button
	_check(gold_btn != null and surv_btn != null, "map-select-has-game-mode-buttons")
	if gold_btn != null:
		gold_btn.pressed.emit()
		_check(Session.game_mode == &"gold_rush" and Session.is_gold_rush_mode(),
			"mode-button-activates-gold-rush")
	screen.queue_free()
	await get_tree().process_frame

	# 2) Match opens in 90s Gold Rush mode with 1 HP per actor and active GoldRushSystem
	var main: MatchController = await _open_main(&"garden_arena", true, true)
	var board: Board = main.board
	var player: Player = main.player
	var gold: GoldRushSystem = main.gold_rush_system
	_check(
		main.gold_rush_mode and gold != null and gold.is_active()
		and is_equal_approx(main.remaining_time, Constants.GOLD_RUSH_DURATION_SECONDS)
		and player.max_health == Constants.GOLD_RUSH_HEALTH and player.health == Constants.GOLD_RUSH_HEALTH
		and main.match_hud.mode_label.text.contains("淘金战"),
		"gold-rush-match-initializes-90s-1hp-and-hud",
		"mode=%s time=%.1f hp=%d/%d label=%s" % [str(main.gold_rush_mode), main.remaining_time, player.health, player.max_health, main.match_hud.mode_label.text]
	)

	# 3) Destroying crate drops golden Token coin and collecting awards +10 score
	var coin_cell: Vector2i = Vector2i(3, 1)
	board.grid.set_cell(coin_cell, Grid.CellType.FLOOR)
	board.sync_grid()
	Events.crate_destroyed.emit(coin_cell)
	_check(gold.get_coin_value(coin_cell) == Constants.GOLD_RUSH_CRATE_COIN_VALUE,
		"gold-rush-crate-drops-coin", "val=%d" % gold.get_coin_value(coin_cell))

	player.teleport_to(coin_cell)
	await _wait_physics(3)
	_check(gold.get_score(player) == Constants.GOLD_RUSH_CRATE_COIN_VALUE and gold.get_coin_value(coin_cell) == 0,
		"gold-rush-player-collects-coin", "score=%d" % gold.get_score(player))

	# 4) Being eliminated drops 40% score as scattered coins, does NOT end match, and respawns AT SPAWN POINT after 3s with 1 HP + invincibility!
	for x: int in range(2, 7):
		for y: int in range(2, 6):
			board.grid.set_cell(Vector2i(x, y), Grid.CellType.FLOOR)
	board.sync_grid()
	gold.scores[player] = 100
	player.has_shield = false
	player.health = 1
	player.invincible_remaining = 0.0
	player.controls_enabled = true
	player.teleport_to(Vector2i(4, 3))
	var coins_before_death: int = gold.get_coin_count()
	player.take_damage()
	await _wait_physics(4)
	_check(
		not main.match_over and not player.alive
		and gold.get_score(player) == 60
		and gold.get_coin_count() > coins_before_death
		and gold.get_respawn_remaining(player) > 0.0,
		"gold-rush-death-drops-40pct-and-queues-respawn",
		"over=%s score=%d coins=%d->%d respawn=%.2f" % [
			str(main.match_over), gold.get_score(player), coins_before_death, gold.get_coin_count(), gold.get_respawn_remaining(player)
		]
	)

	# Simulate 3.1s -> player respawns at their original spawn_cell with 1 HP and invincibility!
	gold._physics_process(3.1)
	_check(
		player.alive and player.visible
		and player.grid_position == player.spawn_cell
		and player.health == Constants.GOLD_RUSH_HEALTH
		and player.invincible_remaining > 0.0,
		"gold-rush-respawns-at-spawn-cell-after-3s",
		"pos=%s spawn=%s hp=%d inv=%.2f" % [str(player.grid_position), str(player.spawn_cell), player.health, player.invincible_remaining]
	)

	# 5) Live HUD ranking: higher score card slides ABOVE lower score cards!
	gold.scores[player] = 80
	gold.scores[main.bot_gpt] = 40
	gold.scores[main.bot_grok] = 220
	gold.scores[main.bot_deepseek] = 150
	main.match_hud._refresh_player_state(1.0)
	_check(
		main.match_hud.actor_cards[2].position.y < main.match_hud.actor_cards[3].position.y
		and main.match_hud.actor_cards[3].position.y < main.match_hud.actor_cards[0].position.y
		and main.match_hud.actor_cards[0].position.y < main.match_hud.actor_cards[1].position.y
		and main.match_hud._actor_rank_labels[2].text == "#1",
		"gold-rush-live-hud-cards-sort-by-score",
		"ys=[%.0f, %.0f, %.0f, %.0f] r2=%s" % [
			main.match_hud.actor_cards[0].position.y,
			main.match_hud.actor_cards[1].position.y,
			main.match_hud.actor_cards[2].position.y,
			main.match_hud.actor_cards[3].position.y,
			main.match_hud._actor_rank_labels[2].text,
		]
	)

	# 6) Final 20s triggers Double Points (2x) WITHOUT Sudden Death falling stones!
	main.set_physics_process(true)
	main.remaining_time = Constants.GOLD_RUSH_DOUBLE_TIME_SECONDS + 0.05
	await _wait_physics(8)
	_check(gold.double_points_active and not main.sudden_death_system.is_active(),
		"gold-rush-final-20s-double-points-without-sudden-death",
		"double=%s sd=%s" % [str(gold.double_points_active), str(main.sudden_death_system.is_active())])
	var double_cell: Vector2i = Vector2i(5, 3)
	board.grid.set_cell(double_cell, Grid.CellType.FLOOR)
	board.sync_grid()
	gold._coins.erase(double_cell)
	Events.crate_destroyed.emit(double_cell)
	_check(gold.get_coin_value(double_cell) == Constants.GOLD_RUSH_CRATE_COIN_VALUE * 2,
		"gold-rush-double-points-doubles-crate-coin", "val=%d" % gold.get_coin_value(double_cell))

	# 7) Reaching 0.0s ends match, crowns highest scorer, and populates visual 4-row ResultLeaderboard
	gold.scores[player] = 250
	for i: int in range(1, main.actors.size()):
		gold.scores[main.actors[i]] = 50 + i * 10
	main.remaining_time = 0.02
	await _wait_physics(5)
	_check(
		main.match_over and main.match_hud.result_visible
		and main.match_hud._result_title.text == "胜利"
		and main.match_hud._result_leaderboard != null
		and main.match_hud._result_leaderboard.visible
		and main.match_hud._result_leaderboard.get_child_count() == 4,
		"gold-rush-90s-finish-shows-visual-leaderboard",
		"title=%s rows=%d" % [
			main.match_hud._result_title.text,
			main.match_hud._result_leaderboard.get_child_count() if main.match_hud._result_leaderboard != null else -1,
		]
	)

	Session.set_game_mode(&"survival")
	await _close_main(main)


func _test_revive_scale_and_new_offensive_weapons() -> void:
	Session.set_game_mode(&"survival")
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	var bot: Player = main.actors[1]
	var base_scale: Vector2 = player._base_sprite_scale

	# 1. 预先清理测试直道，再验证淘汰后等缩小时长结束复活，角色精灵比例与透明度完全恢复（修复复活变小 Bug）
	for y: int in range(5, 10):
		for x: int in range(5, 12):
			main.board.grid.set_cell(Vector2i(x, y), Grid.CellType.FLOOR)
	main.board.sync_grid()
	for old_cell: Vector2i in main.pickup_system.get_pickup_cells():
		main.pickup_system.remove_pickup_at(old_cell)

	player.has_shield = false
	player.invincible_remaining = 0.0
	player.health = 1
	player.take_damage()
	await _wait_physics(28)
	var shrunk_scale: float = player._sprite.scale.x
	player.revive_from_ghost(Vector2i(7, 7))
	await _wait_physics(2)
	_check(
		shrunk_scale < base_scale.x * 0.6 and player._sprite.scale.is_equal_approx(base_scale) and player._sprite.modulate.a >= 0.99,
		"revive-from-ghost-restores-sprite-scale",
		"shrunk=%.3f restored=%s base=%s alpha=%.2f" % [shrunk_scale, str(player._sprite.scale), str(base_scale), player._sprite.modulate.a]
	)

	player.has_shield = false
	player.invincible_remaining = 0.0
	player.health = 1
	player.take_damage()
	await _wait_physics(28)
	player.respawn_in_gold_rush(Vector2i(1, 1))
	await _wait_physics(2)
	_check(
		player._sprite.scale.is_equal_approx(base_scale) and player._sprite.modulate.a >= 0.99 and player.visible,
		"respawn-gold-rush-restores-sprite-scale",
		"restored=%s base=%s alpha=%.2f" % [str(player._sprite.scale), str(base_scale), player._sprite.modulate.a]
	)

	# 2. 摆好玩家与机器人用于攻击性武器测试
	player.teleport_to(Vector2i(5, 7))
	player.facing_direction = Vector2i.RIGHT
	bot.teleport_to(Vector2i(8, 7))
	bot.has_shield = false
	bot.invincible_remaining = 0.0
	bot.health = 3

	# 3. 寒冰射线道具：生成、拾取、发射命中扣血并冰冻 2.2s
	var freeze_spawned: bool = main.pickup_system.spawn_pickup(Vector2i(6, 7), Pickup.Type.FREEZE)
	var freeze_pickup: Pickup = main.pickup_system._pickups.get(Vector2i(6, 7)) as Pickup
	_check(
		freeze_spawned and freeze_pickup != null and is_equal_approx(freeze_pickup.lifetime_remaining, Constants.PICKUP_FREEZE_LIFETIME_SECONDS),
		"pickup-freeze-spawns-with-24s-lifetime"
	)
	player.teleport_to(Vector2i(6, 7))
	main.pickup_system._collect_pickups()
	_check(
		player.freeze_charges == Constants.FREEZE_MAX_CHARGES,
		"pickup-freeze-grants-charges",
		"charges=%d" % player.freeze_charges
	)
	player.facing_direction = Vector2i.RIGHT
	player._laser_cooldown_remaining = 0.0
	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	await _wait_physics(2)
	_check(
		player.freeze_charges == Constants.FREEZE_MAX_CHARGES - 1
		and bot.health == 2
		and bot.freeze_remaining > 1.5
		and bot._ice_overlay != null
		and bot._ice_overlay.visible,
		"freeze-ray-damages-and-freezes-enemy",
		"charges=%d bot_hp=%d freeze=%.2f" % [player.freeze_charges, bot.health, bot.freeze_remaining]
	)
	# 验证被冰冻时玩家无法移动
	player.apply_freeze(1.0)
	var frozen_pos: Vector2 = player.global_position
	Input.action_press(&"move_right")
	await _wait_physics(8)
	Input.action_release(&"move_right")
	_check(
		player.global_position.distance_to(frozen_pos) < 0.5,
		"frozen-actor-cannot-move",
		"delta=%.2f" % player.global_position.distance_to(frozen_pos)
	)
	player.freeze_remaining = 0.0
	player.freeze_charges = 0

	# 4. 炎爆三连火球道具：生成、拾取、发射生成 3 颗火球并破箱伤敌
	main.board.grid.set_cell(Vector2i(8, 7), Grid.CellType.CRATE)
	main.board.sync_grid()
	bot.freeze_remaining = 0.0
	bot.invincible_remaining = 0.0
	bot.has_shield = false
	bot.health = 3
	bot.teleport_to(Vector2i(8, 6))
	var fb_spawned: bool = main.pickup_system.spawn_pickup(Vector2i(6, 7), Pickup.Type.FIREBALL)
	var fb_pickup: Pickup = main.pickup_system._pickups.get(Vector2i(6, 7)) as Pickup
	_check(
		fb_spawned and fb_pickup != null and is_equal_approx(fb_pickup.lifetime_remaining, Constants.PICKUP_FIREBALL_LIFETIME_SECONDS),
		"pickup-fireball-spawns-with-24s-lifetime"
	)
	player.teleport_to(Vector2i(6, 7))
	main.pickup_system._collect_pickups()
	_check(
		player.fireball_charges == Constants.FIREBALL_MAX_CHARGES,
		"pickup-fireball-grants-charges",
		"charges=%d" % player.fireball_charges
	)
	player.facing_direction = Vector2i.RIGHT
	player._laser_cooldown_remaining = 0.0
	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	var fb_count: int = 0
	for child: Node in main.token_system.get_children():
		if child is FireballProjectile:
			fb_count += 1
	await _wait_physics(35)
	_check(
		fb_count == 3
		and main.board.grid.get_cell(Vector2i(8, 7)) == Grid.CellType.FLOOR
		and bot.health == 2,
		"fireball-spread-spawns-3-breaks-crate-and-hits-enemy",
		"fb_count=%d crate=%d bot_hp=%d" % [fb_count, main.board.grid.get_cell(Vector2i(8, 7)), bot.health]
	)
	await _close_main(main)

	# 5. 全界面粉彩动态背景挂载验证（Title / CharacterSelect / MapSelect）
	for entry: Array in [
		[TITLE_SCENE, "title"],
		[CHAR_SELECT_SCENE, "character-select"],
		[MAP_SELECT_SCENE, "map-select"],
	]:
		var packed: PackedScene = entry[0] as PackedScene
		var tag: String = String(entry[1])
		var screen: Control = packed.instantiate() as Control
		get_tree().root.add_child(screen)
		await _wait_physics(3)
		var bg: Node = screen.get_node_or_null("PastelGardenBackdrop")
		_check(bg is PastelGardenBackdrop, "ui-backdrop-mounted-" + tag)
		screen.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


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
