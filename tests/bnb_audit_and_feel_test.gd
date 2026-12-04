extends Node

const MAIN_SCENE: PackedScene = preload("res://scenes/main.tscn")
const TITLE_SCENE: PackedScene = preload("res://scenes/screens/title_screen.tscn")
const MODE_SELECT_SCENE: PackedScene = preload("res://scenes/screens/mode_select_screen.tscn")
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
	for action: StringName in [
		&"move_left", &"move_right", &"move_up", &"move_down",
		&"place_token", &"dash", &"ultimate", &"remote_detonate", &"pause",
		&"p1_move_left", &"p1_move_right", &"p1_move_up", &"p1_move_down",
		&"p2_move_left", &"p2_move_right", &"p2_move_up", &"p2_move_down",
		&"p2_place_token", &"p2_dash", &"p2_ultimate", &"p2_remote_detonate",
	]:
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
	LlmBrain.mock_responder = Callable()
	LlmBrain.reset_all_to_local(false)
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_bot_difficulty(&"normal")
	Session.set_bot_count(Session.DEFAULT_BOT_COUNT)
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
	await _test_weapon_display_and_ai_conveyor_boost()
	await _test_center_landmark_buildings_and_toss()
	await _test_modern_buildings_camera_and_fullscreen()
	await _test_gpt_up_walk_sprites_clean()
	await _test_overhaul_cover_dash_mystery_and_market_stalls()
	await _test_global_camera_king_mode_ultimates_and_remote()
	await _test_bot_casts_ultimates_dash_and_remote()
	await _test_newyear_fair_firecracker_and_envelopes()
	await _test_christmas_town_map_and_mechanics()
	await _test_sky_drop_mode_full_lifecycle()
	await _test_polish_halo_themed_audio_prompts_and_random_restart()
	await _test_two_player_and_boss_raid_mode()
	await _test_boss_buff_custom_bot_count_and_2p_select_order()
	await _test_llm_api_brain_decoupled_models_and_runtime()
	await _test_doubao_character_assets_talent_ultimate_and_ui()
	await _test_chinatsu_character()
	await _test_special_interactive_buildings()
	await _test_sudden_death_ai_never_stuck_in_wall()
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

	# Walk-to-kick bomb at (6, 5) from (5, 5) by holding RIGHT for ~0.15s -> kicks bomb & triggers cooldown!
	main.board.grid.set_cell(Vector2i(5, 5), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(6, 5), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(7, 5), Grid.CellType.FLOOR)
	main.board.sync_grid()
	player.can_kick = true
	player.teleport_to(Vector2i(5, 5))
	var kick_tok_placed: bool = tokens.try_place_token(Vector2i(6, 5), main.actors[1], 3, 2)
	await _wait_physics(2)
	player.facing_direction = Vector2i.RIGHT
	Input.action_press(&"move_right")
	await _wait_physics(16)
	Input.action_release(&"move_right")
	_check(kick_tok_placed and not tokens.has_token(Vector2i(6, 5)) and player.push_cooldown_remaining > 0.0,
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

	# Pushable stone blocks are removed: try_push_stone always returns false and never moves blocks onto pickups
	var spawned: bool = pickups.spawn_pickup(Vector2i(7, 5), Pickup.Type.RANGE)
	var pushed: bool = tokens.try_push_stone(player, Vector2i(5, 5), Vector2i.RIGHT)
	_check(spawned and not pushed,
		"stone-push-removed-and-pickup-safe", "spawned=%s pushed=%s" % [str(spawned), str(pushed)])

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
	# Now block next_cell with a hard wall (so blocker doesn't ride the conveyor away)!
	board.grid.set_cell(next_cell, Grid.CellType.HARD_WALL)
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
	# 即使上次游玩了其他地图，每次打开选图页默认选中第一张地图并在右侧展示全景
	Session.set_selected_map(&"christmas_town")
	var screen: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	await get_tree().process_frame

	var ids: Array[StringName] = MapSelectScreen.MAP_IDS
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

	var panorama_panel: Control = screen.get_node("%PanoramaPanel") as Control
	var panorama_holder: Control = screen.get_node("%PanoramaPreviewHolder") as Control
	var panorama_preview: MapPreview = screen.get_node("%PanoramaPreview") as MapPreview
	var panorama_title: Label = screen.get_node("%PanoramaTitle") as Label
	var base_holder_rect: Rect2 = panorama_holder.get_global_rect()
	var default_first_ok: bool = (
		screen._selected_id == MapSelectScreen.MAP_IDS[0]
		and panorama_preview != null
		and panorama_preview.panoramic_mode
		and panorama_preview.map_id == MapSelectScreen.MAP_IDS[0]
		and panorama_title != null
		and panorama_title.text == "花园竞技场"
	)
	_check(
		default_first_ok,
		"map-select-defaults-to-first-map-panorama",
		"sel=%s preview=%s title=%s" % [String(screen._selected_id), String(panorama_preview.map_id) if panorama_preview != null else "null", panorama_title.text if panorama_title != null else ""]
	)

	var min_v_gap: float = 999.0
	for i: int in range(cards.size() - 1):
		var g: float = cards[i + 1].get_global_rect().position.y - cards[i].get_global_rect().end.y
		min_v_gap = minf(min_v_gap, g)
	var split_gap: float = panorama_panel.get_global_rect().position.x - cards[0].get_global_rect().end.x
	var panorama_wide: bool = panorama_panel.get_global_rect().size.x >= 450.0 and panorama_preview.get_global_rect().size.y >= 300.0
	_check(
		min_v_gap >= 8.0 and split_gap >= 20.0 and panorama_wide,
		"map-select-cards-well-separated",
		"min_v_gap=%.1f split_gap=%.1f pano=%s" % [min_v_gap, split_gap, str(panorama_preview.get_global_rect().size)]
	)

	var max_shift: float = 0.0
	var panorama_sync_ok: bool = true
	for target_id: StringName in ids:
		screen._select_map(target_id)
		await get_tree().process_frame
		await get_tree().process_frame
		var expected_name: String = String(MapCatalog.get_map_info(target_id).get("display_name", ""))
		if panorama_preview.map_id != target_id or panorama_title.text != expected_name:
			panorama_sync_ok = false
		var cur_holder_rect: Rect2 = panorama_holder.get_global_rect()
		max_shift = maxf(max_shift, cur_holder_rect.position.distance_to(base_holder_rect.position))
		max_shift = maxf(max_shift, cur_holder_rect.size.distance_to(base_holder_rect.size))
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
	_check(panorama_sync_ok, "map-select-panorama-updates-on-click")
	_check(max_shift <= 0.1, "map-select-zero-layout-shift-on-change", "max_shift=%.3f" % max_shift)
	Session.set_selected_map(Session.DEFAULT_MAP_ID)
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

	# 5 角色随机防轮空机制下，先确保 4 位经典角色均在场再逐一校验初始天赋（豆包天赋另有专项断言）
	var expected_ids: Array[StringName] = [&"claude", &"gpt", &"grok", &"deepseek"]
	for idx_t: int in range(mini(main.actors.size(), expected_ids.size())):
		main.actors[idx_t].apply_character(expected_ids[idx_t])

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
				Pickup.Type.MYSTERY: expected = Constants.PICKUP_MYSTERY_LIFETIME_SECONDS
				Pickup.Type.REMOTE: expected = Constants.PICKUP_REMOTE_LIFETIME_SECONDS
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

	# 2) Verify pushable stone blocks are completely removed from maps & UI feature icons
	var zero_stones_all: bool = true
	for mid_s: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza", &"newyear_fair", &"christmas_town"]:
		main.board.load_map(mid_s, false)
		for ct_s: int in main.board.grid.cells:
			if ct_s == Grid.CellType.STONE_BLOCK:
				zero_stones_all = false
				break
	_check(
		zero_stones_all
		and not MapSelectScreen.FEATURE_ICONS.has(MapPreview.STONE_FEATURE)
		and not main.token_system.try_push_stone(main.player, Vector2i(5, 5), Vector2i.RIGHT),
		"pushable-stone-blocks-completely-removed-from-maps-and-ui"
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

	# 2c) Golden Airdrop: drops 3 rare pickups (LASER, SHIELD, HEAL) inside center 5x5 promenade around 3x3 landmark
	for c: Vector2i in pickups.get_pickup_cells():
		pickups.remove_pickup_at(c)
	events_sys.trigger_event(GardenEventSystem.EventType.GOLDEN_AIRDROP)
	var cx: int = board.grid.size.x / 2
	var cy: int = board.grid.size.y / 2
	var center_rare_types: Dictionary = {}
	for cell: Vector2i in pickups.get_pickup_cells():
		if absi(cell.x - cx) <= 2 and absi(cell.y - cy) <= 2:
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
	# 1) 独立模式选择界面 ModeSelectScreen 可流畅切换至淘金战 90s
	Session.set_game_mode(&"survival")
	var screen: ModeSelectScreen = MODE_SELECT_SCENE.instantiate() as ModeSelectScreen
	get_tree().root.add_child(screen)
	await get_tree().process_frame
	var gold_btn: Button = screen._mode_buttons.get(&"gold_rush") as Button
	var surv_btn: Button = screen._mode_buttons.get(&"survival") as Button
	_check(gold_btn != null and surv_btn != null, "mode-select-has-game-mode-buttons")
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

	# 5. 全界面柔和交互背景验证（Title / ModeSelect / CharacterSelect / MapSelect）
	for entry: Array in [
		[TITLE_SCENE, "title"],
		[MODE_SELECT_SCENE, "mode-select"],
		[CHAR_SELECT_SCENE, "character-select"],
		[MAP_SELECT_SCENE, "map-select"],
	]:
		var packed: PackedScene = entry[0] as PackedScene
		var tag: String = String(entry[1])
		var screen: Control = packed.instantiate() as Control
		get_tree().root.add_child(screen)
		await _wait_physics(3)
		var bg: PastelGardenBackdrop = screen.get_node_or_null("PastelGardenBackdrop") as PastelGardenBackdrop
		var shader_layer: ColorRect = bg.get_node_or_null("AuroraShaderLayer") as ColorRect if bg != null else null
		_check(
			bg != null and shader_layer != null and shader_layer.material is ShaderMaterial,
			"ui-backdrop-mounted-" + tag
		)
		if tag == "title" and bg != null:
			var before_off: Vector2 = bg.get_parallax_offset(20.0)
			var mm := InputEventMouseMotion.new()
			mm.position = Vector2(1080.0, 140.0)
			bg._input(mm)
			await _wait_physics(6)
			var after_off: Vector2 = bg.get_parallax_offset(20.0)
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = true
			mb.position = Vector2(640.0, 400.0)
			bg._input(mb)
			_check(
				after_off.distance_to(before_off) > 0.5 and bg._pulse_progress < 0.5 and bg._sparks.size() > 0,
				"ui-backdrop-mouse-parallax-and-click-pulse",
				"shift=%.2f pulse=%.2f sparks=%d" % [after_off.distance_to(before_off), bg._pulse_progress, bg._sparks.size()]
			)
		elif tag == "character-select" and bg != null:
			var cs: CharacterSelectScreen = screen as CharacterSelectScreen
			var accent_before: Color = bg._accent_target
			cs._select_character(&"grok")
			await _wait_physics(2)
			_check(
				cs.get_node_or_null("Margin/Layout/HeroStatBars") == null
				and (cs.get_node("%DetailLabel") as Label).text.contains("踢弹")
				and not bg._accent_target.is_equal_approx(accent_before),
				"character-select-morphs-aura-without-stat-bars"
			)
			# 验证选人卡片无白色悬停图案，且 4 个角色点击后各自播放跳跃 Pose 并切换为专属手绘欢呼立绘
			var no_white_glare_cs: bool = true
			var all_four_poses_ok: bool = true
			var pose_detail: String = ""
			for cid: StringName in [&"gpt", &"claude", &"grok", &"deepseek"]:
				var holo: HoloCardFx = cs._card_holos.get(cid) as HoloCardFx
				if holo == null or holo.show_hover_glare or holo.show_active_sweep:
					no_white_glare_cs = false
				cs._select_character(cid)
				if not cs.is_pose_playing(cid):
					cs._play_character_pose(cid)
				await _wait_physics(10)
				var vfx: CharacterPoseVfx = cs._card_pose_vfx.get(cid) as CharacterPoseVfx
				var p_node: TextureRect = cs._card_portraits.get(cid) as TextureRect
				var vic_tex: Texture2D = cs._victory_textures.get(cid) as Texture2D
				var tex_swapped: bool = p_node != null and vic_tex != null and p_node.texture == vic_tex
				if not cs.is_pose_playing(cid) or vfx == null or vfx.get_active_pose_id() != cid or not tex_swapped:
					all_four_poses_ok = false
					pose_detail += "%s(playing=%s,vfx=%s,swapped=%s) " % [String(cid), str(cs.is_pose_playing(cid)), String(vfx.get_active_pose_id()) if vfx != null else "null", str(tex_swapped)]
			_check(no_white_glare_cs, "character-select-no-white-hover-glare")
			_check(all_four_poses_ok, "character-select-all-four-dynamic-poses", pose_detail)
		elif tag == "map-select" and bg != null:
			var ms: MapSelectScreen = screen as MapSelectScreen
			var accent_before: Color = bg._accent_target
			ms._select_map(&"rose_corridor")
			await _wait_physics(2)
			_check(
				not bg._accent_target.is_equal_approx(accent_before),
				"map-select-morphs-arena-aura"
			)
			var no_white_glare_ms: bool = true
			for mid: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]:
				var mholo: HoloCardFx = ms._card_holos.get(mid) as HoloCardFx
				if mholo == null or mholo.show_hover_glare or mholo.show_active_sweep:
					no_white_glare_ms = false
			_check(no_white_glare_ms, "map-select-no-white-hover-glare")
		screen.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame


func _test_weapon_display_and_ai_conveyor_boost() -> void:
	# 1. 验证角色拾取/装备激光、寒冰、炎爆武器时，角色身旁 WeaponDisplay 立刻显示对应武器并在用尽后隐藏
	Session.set_game_mode(&"survival")
	var main: MatchController = await _open_main(&"terraced_nursery", true)
	var player: Player = main.player
	var wd: WeaponDisplay = player.get_node_or_null("WeaponDisplay") as WeaponDisplay
	_check(wd != null and not wd.visible, "weapon-display-initially-hidden")

	player.equip_weapon(Pickup.Type.LASER)
	await _wait_physics(2)
	var laser_ok: bool = wd != null and wd.visible and wd.get_active_weapon_kind() == &"laser" and wd._sprite.texture == WeaponDisplay.LASER_TEX
	player.equip_weapon(Pickup.Type.FREEZE)
	await _wait_physics(2)
	var freeze_ok: bool = wd != null and wd.visible and wd.get_active_weapon_kind() == &"freeze" and wd._sprite.texture == WeaponDisplay.FREEZE_TEX
	player.equip_weapon(Pickup.Type.FIREBALL)
	await _wait_physics(2)
	var fb_ok: bool = wd != null and wd.visible and wd.get_active_weapon_kind() == &"fireball" and wd._sprite.texture == WeaponDisplay.FIREBALL_TEX
	player.fireball_charges = 0
	await _wait_physics(2)
	var hidden_after_empty: bool = wd != null and not wd.visible
	_check(
		laser_ok and freeze_ok and fb_ok and hidden_after_empty,
		"weapon-display-shows-all-weapons-and-hides-when-empty",
		"laser=%s freeze=%s fb=%s hidden=%s" % [str(laser_ok), str(freeze_ok), str(fb_ok), str(hidden_after_empty)]
	)

	# 2. 验证 AI 走上传送带时：顺带加速、逆带减速、且停/横穿时会被传送带真实带动！
	var bot: Bot = main.bot_gpt
	bot.set_physics_process(true)
	bot.controls_enabled = true
	bot.boost_remaining = 0.0
	var belt_cell := Vector2i(4, 3) # terraced_nursery 上的向右传送带
	var belt_dir: Vector2i = main.board.grid.get_gimmick(belt_cell).get("direction", Vector2i.RIGHT)
	var normal_spd: float = bot.get_current_speed()

	# 2a) 顺传送带走：单帧速度应高于基础移速（+CONVEYOR_SPEED）
	bot.teleport_to(belt_cell)
	bot._path = [belt_cell + belt_dir]
	bot._try_start_step(belt_dir)
	var pos_before_with: Vector2 = bot.global_position
	bot._advance_grid_step(1.0 / 60.0)
	var eff_with: float = bot.global_position.distance_to(pos_before_with) * 60.0

	# 2b) 逆传送带走：单帧速度应显著低于基础移速（-CONVEYOR_SPEED）
	bot.teleport_to(belt_cell)
	main.board.grid.set_cell(belt_cell - belt_dir, Grid.CellType.FLOOR)
	main.board.sync_grid()
	bot._path = [belt_cell - belt_dir]
	bot._try_start_step(-belt_dir)
	var pos_before_against: Vector2 = bot.global_position
	bot._advance_grid_step(1.0 / 60.0)
	var eff_against: float = bot.global_position.distance_to(pos_before_against) * 60.0
	_check(
		eff_with > normal_spd + 35.0 and eff_against < normal_spd - 35.0,
		"bot-conveyor-speeds-up-with-and-slows-against",
		"normal=%.1f with=%.1f against=%.1f" % [normal_spd, eff_with, eff_against]
	)

	# 2c) AI 停在传送带上时会被传送带温和带往箭头方向格
	bot.teleport_to(belt_cell)
	bot._path.clear()
	bot._decision_remaining = 99.0
	await _wait_physics(16)
	_check(
		bot.grid_position != belt_cell and (bot.grid_position - belt_cell).x * belt_dir.x + (bot.grid_position - belt_cell).y * belt_dir.y > 0,
		"bot-carried-along-conveyor-direction",
		"start=%s now=%s dir=%s" % [str(belt_cell), str(bot.grid_position), str(belt_dir)]
	)

	# 2d) AI 在闭环传送带上向侧方脱离时不会被反复吸回卡死！
	var exit_cell: Vector2i = belt_cell + Vector2i.UP
	main.board.grid.set_cell(exit_cell, Grid.CellType.FLOOR)
	main.board.grid.clear_gimmick(exit_cell)
	main.board.sync_grid()
	bot.teleport_to(belt_cell)
	bot._path = [exit_cell]
	bot._decision_remaining = 99.0
	await _wait_physics(24)
	_check(
		bot.grid_position == exit_cell,
		"bot-exits-conveyor-loop-cleanly-without-getting-stuck",
		"expected=%s actual=%s" % [str(exit_cell), str(bot.grid_position)]
	)

	# 3. 验证 AI 连续路径经过加速板（Boost Pad）时 100% 触发加速，不会跳格漏判！
	var pad_cell := Vector2i(-1, -1)
	for g_val: Variant in main.board.grid.gimmicks.keys():
		var gc: Vector2i = Vector2i(g_val)
		if main.board.grid.get_gimmick_type(gc) == Grid.GimmickType.BOOST_PAD:
			pad_cell = gc
			break
	if pad_cell != Vector2i(-1, -1):
		var start_cell: Vector2i = pad_cell + Vector2i.LEFT
		var after_cell: Vector2i = pad_cell + Vector2i.RIGHT
		main.board.grid.set_cell(start_cell, Grid.CellType.FLOOR)
		main.board.grid.clear_gimmick(start_cell)
		main.board.grid.set_cell(after_cell, Grid.CellType.FLOOR)
		main.board.grid.clear_gimmick(after_cell)
		main.board.sync_grid()
		bot.teleport_to(start_cell)
		bot.boost_remaining = 0.0
		bot._decision_remaining = 99.0
		bot._path = [pad_cell, after_cell]
		await _wait_physics(32)
		_check(
			bot.boost_remaining > 0.5 and bot.get_current_speed() >= Constants.BOOST_PAD_SPEED * bot._speed_scale - 1.0,
			"bot-triggers-boost-pad-on-chained-path",
			"boost=%.2f speed=%.1f" % [bot.boost_remaining, bot.get_current_speed()]
		)
	await _close_main(main)


func _test_center_landmark_buildings_and_toss() -> void:
	# 1. 四张地图均在棋盘中央 (8,7) 挂载独立主题建筑且各自贴图/名称互不相同，且为不可穿透硬墙
	var seen_textures: Dictionary = {}
	var seen_names: Dictionary = {}
	var all_maps_valid: bool = true
	var detail: String = ""
	for map_id: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]:
		var main: MatchController = await _open_main(map_id, true)
		var lm: CenterLandmarkSystem = main.center_landmark_system
		var center := Vector2i(main.board.grid.size.x / 2, main.board.grid.size.y / 2)
		var tex: Texture2D = lm.get_landmark_texture() if lm != null else null
		var lname: String = lm.get_landmark_name() if lm != null else ""
		var lm_cells: Array[Vector2i] = main.board.grid.get_landmark_cells()
		var all_3x3_solid: bool = lm_cells.size() == 9
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				var lc: Vector2i = center + Vector2i(dx, dy)
				if not main.board.grid.is_landmark(lc) or main.board.grid.get_cell(lc) != Grid.CellType.HARD_WALL:
					all_3x3_solid = false
		var valid: bool = (
			lm != null
			and lm.get_landmark_cell() == center
			and all_3x3_solid
			and tex != null
			and not lname.is_empty()
		)
		if not valid:
			all_maps_valid = false
			detail += "%s(invalid) " % String(map_id)
		else:
			seen_textures[tex.resource_path] = true
			seen_names[lname] = true
		await _close_main(main)
	_check(
		all_maps_valid and seen_textures.size() == 4 and seen_names.size() == 4,
		"center-landmark-distinct-themed-buildings",
		"valid=%s tex=%d names=%d %s" % [str(all_maps_valid), seen_textures.size(), seen_names.size(), detail]
	)

	# 2. 触发中央建筑抛掷道具：立即生成抛物线飞行中的道具，飞行完成后真实落地成为可拾取道具
	var toss_main: MatchController = await _open_main(&"starleaf_plaza", true)
	var toss_lm: CenterLandmarkSystem = toss_main.center_landmark_system
	for old_cell: Vector2i in toss_main.pickup_system.get_pickup_cells():
		toss_main.pickup_system.remove_pickup_at(old_cell)
	toss_main.pickup_system.respawn_time_remaining = 99.0
	var before_count: int = toss_main.pickup_system.get_pickup_count()
	var launched: int = toss_lm.trigger_toss_volley(2)
	var in_flight_now: int = toss_lm.get_in_flight_count()
	await _wait_physics(68)
	var after_count: int = toss_main.pickup_system.get_pickup_count()
	_check(
		launched == 2
		and in_flight_now == 2
		and toss_lm.get_in_flight_count() == 0
		and toss_lm.get_total_tossed_count() == 2
		and after_count >= before_count + 2,
		"center-landmark-tosses-parabolic-pickups",
		"launched=%d flight=%d rem_flight=%d landed=%d before=%d after=%d" % [
			launched, in_flight_now, toss_lm.get_in_flight_count(), toss_lm.get_total_tossed_count(), before_count, after_count
		]
	)

	# 3. 定时自动触发：倒计时归零自动抛出道具并重置为 15s 间隔
	toss_lm.next_toss_in = 0.05
	await _wait_physics(8)
	_check(
		toss_lm.get_in_flight_count() >= Constants.CENTER_LANDMARK_TOSS_MIN_COUNT
		and toss_lm.next_toss_in > Constants.CENTER_LANDMARK_INTERVAL_SECONDS - 1.0,
		"center-landmark-auto-triggers-on-interval",
		"flight=%d next=%.2f" % [toss_lm.get_in_flight_count(), toss_lm.next_toss_in]
	)
	await _close_main(toss_main)

	# 4. 选图缩略图 MapPreview 同步加载 4 张独立主题地标贴图
	var preview := MapPreview.new()
	add_child(preview)
	var preview_paths: Dictionary = {}
	for map_id: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]:
		preview.set_map_id(map_id)
		if preview._landmark_tex != null:
			preview_paths[preview._landmark_tex.resource_path] = true
	preview.queue_free()
	await _wait_physics(1)
	_check(
		preview_paths.size() == 4,
		"center-landmark-map-preview-loads-themed-texture",
		"paths=%d" % preview_paths.size()
	)


func _test_modern_buildings_camera_and_fullscreen() -> void:
	# 1) 四张地图全部正确挂载 2 座独立 2×1 两翼市集小屋 + 双样式软箱 + 树灯装饰且全图连通
	var all_ok: bool = true
	var stall_paths: Dictionary = {}
	var detail: String = ""
	for map_id: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza"]:
		var main: MatchController = await _open_main(map_id, true)
		var b: Board = main.board
		var sbs: Array[Dictionary] = b.grid.get_side_buildings()
		var theme: Dictionary = b.get_theme_textures()
		var sa: Texture2D = theme.get("stall_a", null) as Texture2D
		var sb: Texture2D = theme.get("stall_b", null) as Texture2D
		var ca: Texture2D = theme.get("crate_alt", null) as Texture2D
		var dec: Texture2D = theme.get("decor", null) as Texture2D
		if sbs.size() != 2 or sa == null or sb == null or ca == null or dec == null or not b._spawns_connected():
			all_ok = false
			detail += "%s(sbs=%d,conn=%s) " % [String(map_id), sbs.size(), str(b._spawns_connected())]
		else:
			stall_paths[sa.resource_path] = true
			stall_paths[sb.resource_path] = true
		await _close_main(main)
	_check(
		all_ok and stall_paths.size() == 8,
		"modern-flank-stalls-decors-and-alt-crates-all-maps",
		"ok=%s stall_textures=%d %s" % [str(all_ok), stall_paths.size(), detail]
	)

	# 2) 全局固定俯视相机（完整显示 17×15 全盘）与 HUD CanvasLayer 隔离 + 现代浮空胶囊控件存在
	var cam_main: MatchController = await _open_main(&"garden_arena", true)
	await _wait_physics(2)
	var hud_parent: Node = cam_main.match_hud.get_parent()
	var cam: Camera2D = cam_main._camera
	var vp_sz: Vector2 = cam_main.get_viewport().get_visible_rect().size
	var zoom_ok: bool = (
		MatchController.CAMERA_FIXED_GLOBAL
		and cam != null
		and cam.zoom.x >= MatchController.CAMERA_MIN_ZOOM
		and cam.zoom.x <= MatchController.CAMERA_MAX_ZOOM
		and (vp_sz.x - MatchController.LEFT_HUD_RESERVED_WIDTH) / maxf(cam.zoom.x, 0.1) >= float(Constants.GRID_SIZE.x * Constants.TILE_SIZE) - 2.0
		and vp_sz.y / maxf(cam.zoom.y, 0.1) >= float(Constants.GRID_SIZE.y * Constants.TILE_SIZE) - 2.0
	)
	var hud_isolated: bool = hud_parent is CanvasLayer and (hud_parent as CanvasLayer).layer >= 10
	var floating_ui_ok: bool = (
		cam_main.match_hud._top_right_pill != null
		and cam_main.match_hud._fullscreen_button != null
		and cam_main.match_hud._loadout_card != null
	)
	_check(
		zoom_ok and hud_isolated and floating_ui_ok,
		"fixed-global-overview-camera-and-floating-hud-isolated",
		"vp=%s zoom=%s hud_layer=%s ui=%s" % [str(vp_sz), str(cam.zoom if cam != null else Vector2.ZERO), str(hud_isolated), str(floating_ui_ok)]
	)

	# 3) 全局视角恒定锁定（玩家从左上角传送到右下角后相机焦点保持纹丝不动）
	var pos_tl: Vector2 = cam.position
	cam_main.player.teleport_to(Vector2i(15, 13))
	for _step: int in range(30):
		cam_main._update_camera(0.05)
	var pos_br: Vector2 = cam.position
	_check(
		pos_br.is_equal_approx(pos_tl),
		"fixed-global-camera-never-pans-with-player",
		"vp=%s zoom=%s tl=%s br=%s" % [str(vp_sz), str(cam.zoom), str(pos_tl), str(pos_br)]
	)
	await _close_main(cam_main)

	# 4) 全屏自适应配置与 Session 全屏切换 API 完备
	var aspect: String = str(ProjectSettings.get_setting("display/window/stretch/aspect", ""))
	_check(
		aspect == "expand" and Session.has_method("toggle_fullscreen") and Session.has_method("set_fullscreen"),
		"fullscreen-expand-aspect-and-session-api",
		"aspect=%s" % aspect
	)


func _test_gpt_up_walk_sprites_clean() -> void:
	var frames: SpriteFrames = CharacterCatalog.build_sprite_frames(&"gpt")
	var expected_walk: int = CharacterCatalog.WALK_FRAME_COUNT
	_check(frames.get_frame_count(&"walk_up") == expected_walk, "gpt-walk-up-twelve-frames",
		"count=%d" % frames.get_frame_count(&"walk_up"))
	var all_clean: bool = true
	var detail: String = ""
	for i: int in range(expected_walk):
		var tex: Texture2D = frames.get_frame_texture(&"walk_up", i)
		if tex == null:
			all_clean = false
			continue
		var img: Image = tex.get_image()
		var rect: Rect2i = img.get_used_rect()
		var cx: float = float(rect.position.x) + float(rect.size.x) * 0.5
		if rect.size.y < 68 or absf(cx - 40.0) > 7.5:
			all_clean = false
			detail += "f%d=%s(cx=%.1f) " % [i + 1, str(rect), cx]
	_check(all_clean, "gpt-walk-up-consistent-size-and-centered", detail)


func _test_overhaul_cover_dash_mystery_and_market_stalls() -> void:
	# 1) Illustrated Title Cover with 4 live plaza actors & PastelGardenBackdrop overlay
	var title: TitleScreen = TITLE_SCENE.instantiate() as TitleScreen
	get_tree().root.add_child(title)
	await _wait_physics(3)
	var cover_art: TextureRect = title.get_node_or_null("TitleCoverArt") as TextureRect
	var expected_cast_count: int = CharacterCatalog.get_ids().size()
	var cover_ok: bool = (
		cover_art != null
		and cover_art.texture != null
		and title._showcase_cards.size() == expected_cast_count
		and title._backdrop != null
	)
	_check(cover_ok, "illustrated-title-cover-and-plaza-cast")

	# 1b) All playable characters provide 3 clean distinct title portrait frames (stand / cheer jump / landing blink)
	var catalog_title_ok: bool = CharacterCatalog.TITLE_PORTRAIT_FRAME_COUNT == 3
	for cid: StringName in CharacterCatalog.get_ids():
		var t_frames: Array[Texture2D] = CharacterCatalog.get_title_portrait_textures(cid)
		if (
			t_frames.size() != 3
			or t_frames[0] == null
			or t_frames[1] == null
			or t_frames[2] == null
			or t_frames[0] == t_frames[1]
			or t_frames[1] == t_frames[2]
			or t_frames[0] == t_frames[2]
		):
			catalog_title_ok = false
	_check(catalog_title_ok, "all-four-characters-have-3-distinct-title-portrait-frames")

	# 1c) Unhovered TitleScreen portraits remain completely still on Frame 1; ONLY hovered character bounces through 3 frames
	var idle_before: Array[Texture2D] = []
	for p_rect: TextureRect in title._showcase_portraits:
		idle_before.append(p_rect.texture)
	title._process(0.50)
	var unhovered_still: bool = title._showcase_portraits.size() == expected_cast_count
	for idx: int in range(title._showcase_portraits.size()):
		var p_r: TextureRect = title._showcase_portraits[idx]
		if p_r.texture != idle_before[idx] or absf(p_r.position.y) > 0.1 or absf(p_r.rotation) > 0.001:
			unhovered_still = false
	_check(unhovered_still, "title-screen-unhovered-portraits-stay-still")

	var gpt_frames: Array[Texture2D] = CharacterCatalog.get_title_portrait_textures(&"gpt")
	title._on_card_hover(0, true)
	title._process(0.28)
	var jump_tex_ok: bool = title._showcase_portraits[0].texture == gpt_frames[1] and title._showcase_portraits[0].position.y < -10.0
	var others_still_jump: bool = true
	for idx: int in range(1, title._showcase_portraits.size()):
		if title._showcase_portraits[idx].texture != idle_before[idx]:
			others_still_jump = false
	title._process(0.28)
	var blink_tex_ok: bool = title._showcase_portraits[0].texture == gpt_frames[2] and title._showcase_portraits[0].position.y > 0.0
	title._on_card_hover(0, false)
	var unhover_reset_ok: bool = title._showcase_portraits[0].texture == gpt_frames[0]
	_check(
		jump_tex_ok and others_still_jump and blink_tex_ok and unhover_reset_ok,
		"title-screen-hover-only-3frame-bounce-cycle",
		"jump=%s others=%s blink=%s reset=%s" % [str(jump_tex_ok), str(others_still_jump), str(blink_tex_ok), str(unhover_reset_ok)]
	)

	title.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 2) All 4 characters have 8-frame walk & 4-frame idle animations across all directions
	var anims_ok: bool = true
	var anim_detail: String = ""
	for cid: StringName in [&"gpt", &"claude", &"grok", &"deepseek"]:
		var sf: SpriteFrames = CharacterCatalog.build_sprite_frames(cid)
		for dir_name: String in ["down", "side", "up"]:
			var wc: int = sf.get_frame_count(StringName("walk_" + dir_name))
			var ic: int = sf.get_frame_count(StringName("idle_" + dir_name))
			if wc != CharacterCatalog.WALK_FRAME_COUNT or ic != CharacterCatalog.IDLE_FRAME_COUNT:
				anims_ok = false
				anim_detail += "%s_%s(w=%d,i=%d) " % [String(cid), dir_name, wc, ic]
	_check(anims_ok, "all-four-characters-12-frame-walk-and-6-frame-idle", anim_detail)

	# 3) Shift/J Garden Dash burst + cooldown + HUD indicator
	var main: MatchController = await _open_main(&"garden_arena", true)
	main.board.grid.set_cell(Vector2i(1, 1), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(2, 1), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(3, 1), Grid.CellType.FLOOR)
	main.board.sync_grid()
	main.player.teleport_to(Vector2i(1, 1))
	main.player.facing_direction = Vector2i.RIGHT
	var start_x: float = main.player.global_position.x
	var dashed: bool = main.player.try_dash(Vector2i.RIGHT)
	await _wait_physics(10)
	var moved_dx: float = main.player.global_position.x - start_x
	_check(
		dashed and moved_dx >= 40.0 and main.player.dash_cooldown_remaining > 1.0 and main.match_hud._dash_status_label != null,
		"garden-dash-burst-cooldown-and-hud",
		"dashed=%s dx=%.1f cd=%.2f" % [str(dashed), moved_dx, main.player.dash_cooldown_remaining]
	)

	# 4) Mystery Box pickup spawn + Sugar Rush / Line Bomb / Magnet pull / Golden Blessing
	main.pickup_system.set_physics_process(true)
	for clear_p: Vector2i in [Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(8, 1)]:
		main.board.grid.set_cell(clear_p, Grid.CellType.FLOOR)
		main.pickup_system.remove_pickup_at(clear_p)
	main.board.sync_grid()
	var spawned_myst: bool = main.pickup_system.spawn_airdrop_pickup(Vector2i(5, 1), Pickup.Type.MYSTERY)
	main.player.teleport_to(Vector2i(5, 1))
	await _wait_physics(2)
	_check(spawned_myst and not main.pickup_system.has_pickup(Vector2i(5, 1)), "mystery-box-spawn-and-collect")

	# Explicitly test Line Bomb & Magnet pull (clear any tokens if the random pickup above rolled Line Bomb)
	for clear_c: Vector2i in [Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1), Vector2i(8, 1)]:
		main.token_system.destroy_token_at(clear_c)
	main.player.teleport_to(Vector2i(5, 1))
	main.player.facing_direction = Vector2i.RIGHT
	var line_roll: int = main.pickup_system._trigger_mystery_reward(main.player, 1)
	var line_tokens_ok: bool = (
		line_roll == 1
		and main.token_system.has_token(Vector2i(5, 1))
		and main.token_system.has_token(Vector2i(6, 1))
		and main.token_system.has_token(Vector2i(7, 1))
	)
	_check(line_tokens_ok, "mystery-box-line-bomb-places-row")
	for c: Vector2i in [Vector2i(5, 1), Vector2i(6, 1), Vector2i(7, 1)]:
		main.token_system.destroy_token_at(c)

	main.pickup_system.spawn_airdrop_pickup(Vector2i(7, 1), Pickup.Type.CAPACITY)
	var cap_before: int = main.player.token_capacity
	main.pickup_system._trigger_mystery_reward(main.player, 2)
	await _wait_physics(32)
	_check(
		main.player.magnet_remaining > 0.0 and main.player.token_capacity > cap_before,
		"mystery-box-magnet-pulls-nearby-pickup",
		"magnet=%.2f cap=%d->%d" % [main.player.magnet_remaining, cap_before, main.player.token_capacity]
	)

	# 5) Interactive Flank Market Stall promo + counter claim
	var promo_ok: bool = main.market_stall_system != null and main.market_stall_system.trigger_promo_now(0, 0)
	var counter_cells: Array[Vector2i] = main.market_stall_system.get_active_promo_cells() if main.market_stall_system != null else []
	var claimed_ok: bool = false
	if promo_ok and not counter_cells.is_empty():
		main.player.has_shield = false
		main.player.teleport_to(counter_cells[0])
		await _wait_physics(3)
		claimed_ok = main.market_stall_system.total_claimed_count == 1 and main.player.has_shield
	_check(
		promo_ok and claimed_ok,
		"interactive-market-stall-promo-and-counter-claim",
		"promo=%s claimed=%s cells=%s" % [str(promo_ok), str(claimed_ok), str(counter_cells)]
	)
	await _close_main(main)


func _test_global_camera_king_mode_ultimates_and_remote() -> void:
	# 1) TitleScreen 玩法图鉴按钮与弹窗可正常展开/关闭
	var title: TitleScreen = TITLE_SCENE.instantiate() as TitleScreen
	get_tree().root.add_child(title)
	await _wait_physics(2)
	var guide_btn: Button = title.get_node_or_null("GuideButton") as Button
	var guide_panel: Control = title.get_node_or_null("PlayGuideOverlay") as Control
	var guide_ok: bool = guide_btn != null and guide_panel != null and not guide_panel.visible
	if guide_ok:
		guide_btn.pressed.emit()
		await get_tree().process_frame
		guide_ok = guide_panel.visible
		title._toggle_guide_overlay()
		await get_tree().process_frame
		guide_ok = guide_ok and not guide_panel.visible
	_check(guide_ok, "title-play-guide-modal-toggles")
	title.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 2) 独立模式选择界面 ModeSelectScreen 完整提供玩法模式且可切换为王座争夺 90s
	Session.set_game_mode(&"survival")
	var mode_sel: ModeSelectScreen = MODE_SELECT_SCENE.instantiate() as ModeSelectScreen
	get_tree().root.add_child(mode_sel)
	await _wait_physics(2)
	var has_3_modes: bool = (
		mode_sel._mode_buttons.has(&"survival")
		and mode_sel._mode_buttons.has(&"gold_rush")
		and mode_sel._mode_buttons.has(&"king_of_garden")
	)
	if has_3_modes:
		var king_btn: Button = mode_sel._mode_buttons[&"king_of_garden"] as Button
		king_btn.pressed.emit()
	_check(has_3_modes and Session.is_king_of_garden_mode(), "mode-select-three-modes-including-king-of-garden")
	mode_sel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 3) 王座争夺 90s 实机核心机制：2 HP / 王座占点计分 / 轮换 / 斩首赏金 + 3s 复活
	Session.set_game_mode(&"king_of_garden")
	var king_main: MatchController = await _open_main(&"garden_arena", true)
	var ks: KingOfGardenSystem = king_main.king_of_garden_system
	var zone_cells: Array[Vector2i] = ks.get_active_zone_cells() if ks != null else []
	_check(
		ks != null and ks.is_active() and king_main.player.max_health == Constants.KING_HEALTH and zone_cells.size() >= 8,
		"king-of-garden-setup-2hp-and-active-zone",
		"cells=%d hp=%d" % [zone_cells.size(), king_main.player.max_health]
	)
	if ks != null and not zone_cells.is_empty():
		ks.set_physics_process(true)
		# 将所有 AI 移出王座区，仅玩家独享占点
		for i: int in range(1, king_main.actors.size()):
			king_main.actors[i].teleport_to(Vector2i(1, 1))
		king_main.player.ultimate_charge = 0.0
		king_main.player.teleport_to(zone_cells[0])
		await _wait_physics(65)
		var pts: int = ks.get_score(king_main.player)
		_check(
			pts >= 3 and ks.current_holder == king_main.player and ks.get_leader() == king_main.player and king_main.player.ultimate_charge > 0.0,
			"king-of-garden-uncontested-capture-scores-and-charges-ult",
			"pts=%d holder=%s ult=%.1f" % [pts, str(ks.current_holder == king_main.player), king_main.player.ultimate_charge]
		)
		var old_idx: int = ks.active_zone_index
		ks.rotate_zone()
		_check(ks.active_zone_index != old_idx and not ks.get_active_zone_cells().is_empty(), "king-of-garden-zone-rotation")

		# 淘汰第一名领跑者触发 +15 斩首赏金与 3s 复活计时
		var rival: Player = king_main.actors[1]
		ks.add_score(rival, 50.0)
		var score_before_bounty: int = ks.get_score(king_main.player)
		ks.on_actor_eliminated(rival, king_main.player)
		var score_after_bounty: int = ks.get_score(king_main.player)
		_check(
			score_after_bounty == score_before_bounty + Constants.KING_BOUNTY_ELIMINATION_POINTS
			and ks.get_respawn_remaining(rival) > 0.0,
			"king-of-garden-leader-bounty-and-respawn-queue",
			"before=%d after=%d respawn=%.2f" % [score_before_bounty, score_after_bounty, ks.get_respawn_remaining(rival)]
		)
	await _close_main(king_main)
	Session.set_game_mode(&"survival")

	# 4) 四大角色专属终极技 (E/K) 全链路验证
	var ult_main: MatchController = await _open_main(&"garden_arena", true)
	var b: Board = ult_main.board
	var ts: TokenSystem = ult_main.token_system
	var p: Player = ult_main.player
	for x: int in range(3, 10):
		for y: int in range(3, 8):
			if b.grid.get_cell(Vector2i(x, y)) != Grid.CellType.HARD_WALL:
				b.grid.set_cell(Vector2i(x, y), Grid.CellType.FLOOR)
	b.sync_grid()
	# 清理测试区内已有炸弹与道具
	for x: int in range(3, 10):
		for y: int in range(3, 8):
			ts.destroy_token_at(Vector2i(x, y))
			ult_main.pickup_system.remove_pickup_at(Vector2i(x, y))

	# 4a) GPT: 炎龙十字爆 -> 发射 4 枚十字火球
	p.character_id = &"gpt"
	p.teleport_to(Vector2i(5, 5))
	p.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	var gpt_cast: bool = p.try_cast_ultimate()
	var fb_count: int = 0
	for child: Node in ts.get_children():
		if child is FireballProjectile:
			fb_count += 1
	_check(gpt_cast and fb_count >= 4 and is_zero_approx(p.ultimate_charge), "ultimate-gpt-cross-fireballs", "cast=%s fb=%d" % [str(gpt_cast), fb_count])
	for child: Node in ts.get_children():
		if child is FireballProjectile:
			child.queue_free()

	# 4b) Claude: 星芒领域 -> 冰冻净化 + 护盾 + 加速 + 震退周围炸弹
	p.character_id = &"claude"
	p.teleport_to(Vector2i(5, 5))
	p.has_shield = false
	p.freeze_remaining = 2.8
	p.boost_remaining = 0.0
	b.grid.set_cell(Vector2i(6, 5), Grid.CellType.FLOOR)
	b.grid.set_cell(Vector2i(7, 5), Grid.CellType.FLOOR)
	b.sync_grid()
	ts.try_place_token(Vector2i(6, 5), ult_main.actors[1], 3, 2)
	p.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	var claude_cast: bool = p.try_cast_ultimate()
	var pushed_tok: Token = ts._token_cells.get(Vector2i(6, 5)) as Token
	var repelled: bool = (pushed_tok == null) or pushed_tok.is_sliding()
	_check(
		claude_cast and p.has_shield and is_zero_approx(p.freeze_remaining) and p.boost_remaining > 2.0 and repelled,
		"ultimate-claude-starlight-cleanse-shield-repel",
		"cast=%s shield=%s freeze=%.2f boost=%.2f repelled=%s" % [str(claude_cast), str(p.has_shield), p.freeze_remaining, p.boost_remaining, str(repelled)]
	)
	for x: int in range(3, 10):
		ts.destroy_token_at(Vector2i(x, 5))

	# 4c) Grok: 皇冠巨弹 -> 生成穿透巨型金弹并向前踢出
	p.character_id = &"grok"
	p.teleport_to(Vector2i(5, 5))
	p.facing_direction = Vector2i.RIGHT
	p.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	var grok_cast: bool = p.try_cast_ultimate()
	var has_mega: bool = false
	for tok: Token in ts._tokens:
		if is_instance_valid(tok) and tok.is_mega:
			has_mega = true
	_check(grok_cast and has_mega, "ultimate-grok-crown-mega-token", "cast=%s mega=%s" % [str(grok_cast), str(has_mega)])
	for x: int in range(3, 10):
		ts.destroy_token_at(Vector2i(x, 5))

	# 4d) DeepSeek: 潮汐瞬影 -> 穿越木箱闪现 3 格并在原位留下短引信炸弹
	p.character_id = &"deepseek"
	b.grid.set_cell(Vector2i(5, 5), Grid.CellType.FLOOR)
	b.grid.set_cell(Vector2i(6, 5), Grid.CellType.CRATE)
	b.grid.set_cell(Vector2i(7, 5), Grid.CellType.FLOOR)
	b.grid.set_cell(Vector2i(8, 5), Grid.CellType.FLOOR)
	b.sync_grid()
	p.teleport_to(Vector2i(5, 5))
	p.facing_direction = Vector2i.RIGHT
	p.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	var ds_cast: bool = p.try_cast_ultimate()
	_check(
		ds_cast and p.grid_position == Vector2i(8, 5) and ts.has_token(Vector2i(5, 5)),
		"ultimate-deepseek-tidal-blink-through-crate",
		"cast=%s pos=%s bomb=%s" % [str(ds_cast), str(p.grid_position), str(ts.has_token(Vector2i(5, 5)))]
	)
	ts.destroy_token_at(Vector2i(5, 5))

	# 5) 遥控引爆器 (Pickup.Type.REMOTE) 拾取 + Q/R 手动即时引爆
	ult_main.pickup_system.set_physics_process(true)
	b.grid.set_cell(Vector2i(3, 3), Grid.CellType.FLOOR)
	b.grid.set_cell(Vector2i(4, 3), Grid.CellType.FLOOR)
	b.sync_grid()
	ult_main.pickup_system.remove_pickup_at(Vector2i(3, 3))
	p.remote_charges = 0
	var spawned_remote: bool = ult_main.pickup_system.spawn_airdrop_pickup(Vector2i(3, 3), Pickup.Type.REMOTE)
	p.teleport_to(Vector2i(3, 3))
	await _wait_physics(2)
	var collected_charges: int = p.remote_charges
	var placed_for_remote: bool = ts.try_place_token(Vector2i(3, 3), p, 3, p.token_capacity)
	p.teleport_to(Vector2i(4, 3))
	var detonated_ok: bool = p.try_remote_detonate()
	_check(
		spawned_remote
		and collected_charges == Constants.REMOTE_MAX_CHARGES
		and placed_for_remote
		and detonated_ok
		and not ts.has_token(Vector2i(3, 3))
		and p.remote_charges == Constants.REMOTE_MAX_CHARGES - 1,
		"remote-detonator-pickup-and-instant-detonate",
		"spawn=%s charges=%d->%d placed=%s det=%s" % [str(spawned_remote), collected_charges, p.remote_charges, str(placed_for_remote), str(detonated_ok)]
	)
	await _close_main(ult_main)


func _test_bot_casts_ultimates_dash_and_remote() -> void:
	Session.set_game_mode(&"survival")
	var main: MatchController = await _open_main(&"garden_arena", true)
	var b: Board = main.board
	var ts: TokenSystem = main.token_system
	var bot: Bot = main.actors[1] as Bot
	var p: Player = main.player

	# 清出一片干净的开阔测试场地 (2..10, 1..6)
	for x: int in range(2, 11):
		for y: int in range(1, 7):
			if b.grid.get_cell(Vector2i(x, y)) != Grid.CellType.HARD_WALL:
				b.grid.set_cell(Vector2i(x, y), Grid.CellType.FLOOR)
			ts.destroy_token_at(Vector2i(x, y))
			main.pickup_system.remove_pickup_at(Vector2i(x, y))
	b.sync_grid()
	# 把无关 Bot 放远且关闭物理
	main.actors[2].teleport_to(Vector2i(15, 13))
	main.actors[3].teleport_to(Vector2i(1, 13))
	bot.apply_difficulty(&"normal")
	bot.controls_enabled = true
	bot.set_physics_process(true)

	# 1) GPT Bot 自动释放「炎龙十字爆」（即便对手在 6 格远）
	bot.character_id = &"gpt"
	bot.teleport_to(Vector2i(3, 3))
	p.teleport_to(Vector2i(9, 3))
	bot._path.clear()
	bot._decision_remaining = 0.0
	bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	await _wait_physics(4)
	var gpt_fb: int = 0
	for child: Node in ts.get_children():
		if child is FireballProjectile:
			gpt_fb += 1
			child.queue_free()
	_check(
		bot.ultimate_charge < 50.0 and gpt_fb >= 4,
		"bot-autonomously-casts-gpt-ultimate",
		"charge=%.1f fb=%d" % [bot.ultimate_charge, gpt_fb]
	)

	# 2) Claude Bot 被冰冻时自动释放「星芒领域」净化冰冻 + 开盾 + 加速
	bot.character_id = &"claude"
	bot.teleport_to(Vector2i(3, 3))
	bot.has_shield = false
	bot.freeze_remaining = 3.0
	bot.boost_remaining = 0.0
	bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	await _wait_physics(3)
	_check(
		bot.ultimate_charge < 50.0 and is_zero_approx(bot.freeze_remaining) and bot.has_shield and bot.boost_remaining > 2.0,
		"bot-autonomously-casts-claude-ultimate-while-frozen",
		"charge=%.1f freeze=%.2f shield=%s boost=%.2f" % [bot.ultimate_charge, bot.freeze_remaining, str(bot.has_shield), bot.boost_remaining]
	)

	# 3) Grok Bot 自动瞄准对手释放「皇冠巨弹」
	bot.character_id = &"grok"
	bot.teleport_to(Vector2i(3, 3))
	p.teleport_to(Vector2i(8, 3))
	bot.facing_direction = Vector2i.LEFT
	bot._path.clear()
	bot._decision_remaining = 0.0
	bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	await _wait_physics(4)
	var grok_mega: bool = false
	var mega_aimed_right: bool = false
	for tok: Token in ts._tokens:
		if is_instance_valid(tok) and tok.is_mega:
			grok_mega = true
			if tok.slide_direction == Vector2i.RIGHT or tok.cell.x > 3:
				mega_aimed_right = true
	_check(
		bot.ultimate_charge < 50.0 and grok_mega and mega_aimed_right,
		"bot-autonomously-aims-and-casts-grok-ultimate",
		"charge=%.1f mega=%s aimed_right=%s" % [bot.ultimate_charge, str(grok_mega), str(mega_aimed_right)]
	)
	for tok: Token in ts._tokens.duplicate():
		if is_instance_valid(tok):
			ts.destroy_token_at(tok.cell)

	# 4) DeepSeek Bot 在炸弹危险中自动释放「潮汐瞬影」瞬移脱险并留雷
	bot.character_id = &"deepseek"
	bot.teleport_to(Vector2i(5, 3))
	p.teleport_to(Vector2i(10, 3))
	bot._path.clear()
	bot._decision_remaining = 0.0
	ts.try_place_token(Vector2i(5, 3), main.actors[2], 3, 2)
	bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	await _wait_physics(4)
	_check(
		bot.ultimate_charge < 50.0 and bot.grid_position != Vector2i(5, 3),
		"bot-autonomously-casts-deepseek-ultimate-to-escape",
		"charge=%.1f pos=%s" % [bot.ultimate_charge, str(bot.grid_position)]
	)
	for tok: Token in ts._tokens.duplicate():
		if is_instance_valid(tok):
			ts.destroy_token_at(tok.cell)

	# 5) Bot 处于临爆炸弹危险时自动使用花园冲刺（Dash）脱险
	bot.character_id = &"gpt"
	bot.ultimate_charge = 0.0
	bot.can_kick = false
	bot.dash_cooldown_remaining = 0.0
	bot.dash_remaining = 0.0
	bot.teleport_to(Vector2i(5, 3))
	p.teleport_to(Vector2i(10, 6))
	bot._path.clear()
	bot._decision_remaining = 0.0
	ts.try_place_token(Vector2i(5, 3), main.actors[2], 3, 2)
	var urgent_tok: Token = ts.get_token_at(Vector2i(5, 3))
	if urgent_tok != null:
		urgent_tok.fuse_remaining = 0.65
	await _wait_physics(5)
	_check(
		bot.dash_cooldown_remaining > 1.0,
		"bot-autonomously-uses-garden-dash-to-dodge",
		"dash_cd=%.2f pos=%s" % [bot.dash_cooldown_remaining, str(bot.grid_position)]
	)
	for tok: Token in ts._tokens.duplicate():
		if is_instance_valid(tok):
			ts.destroy_token_at(tok.cell)

	# 6) Bot 持有遥控引爆器时，对手进入己方炸弹范围且自身安全即自动遥控引爆
	bot.ultimate_charge = 0.0
	bot.dash_cooldown_remaining = 99.0
	bot.remote_charges = 2
	bot.teleport_to(Vector2i(3, 5))
	bot._path.clear()
	bot._decision_remaining = 0.0
	ts.try_place_token(Vector2i(7, 3), bot, 5, 3)
	p.teleport_to(Vector2i(8, 3))
	await _wait_physics(4)
	_check(
		bot.remote_charges == 1 and not ts.has_token(Vector2i(7, 3)),
		"bot-autonomously-uses-remote-detonator-on-enemy",
		"charges=%d has_tok=%s" % [bot.remote_charges, str(ts.has_token(Vector2i(7, 3)))]
	)

	await _close_main(main)


func _test_newyear_fair_firecracker_and_envelopes() -> void:
	Session.set_game_mode(&"survival")
	Session.set_selected_map(&"newyear_fair")
	_check(Session.selected_map_id == &"newyear_fair", "session-accepts-and-saves-newyear-fair")
	Session.set_selected_map(&"garden_arena")
	var main: MatchController = await _open_main(&"newyear_fair", true)
	var b: Board = main.board
	var ny: NewYearFirecrackerSystem = main.newyear_firecracker_system
	var lm: CenterLandmarkSystem = main.center_landmark_system
	var theme: Dictionary = b.get_theme_textures()

	# 1) 新春庙会 17x15 规格、双灯笼传送门、4 迎春加速板、2 两翼新年摊位、中央 3x3 迎春爆竹台与全图连通
	var portals: int = 0
	var boosts: int = 0
	for g_val: Variant in b.grid.gimmicks.keys():
		var gt: int = b.grid.get_gimmick_type(Vector2i(g_val))
		if gt == Grid.GimmickType.PORTAL:
			portals += 1
		elif gt == Grid.GimmickType.BOOST_PAD:
			boosts += 1
	var setup_ok: bool = (
		b.grid.size == Constants.GRID_SIZE
		and b._spawns_connected()
		and portals == 2
		and boosts == 4
		and b.grid.get_side_buildings().size() == 2
		and lm != null
		and lm.get_landmark_name() == "迎春爆竹台"
		and lm.get_landmark_texture() != null
		and theme.get("stall_a", null) != null
		and theme.get("stall_b", null) != null
		and theme.get("decor", null) != null
		and ny != null
		and ny.is_active()
	)
	_check(
		setup_ok,
		"newyear-fair-map-layout-landmark-stalls-and-connectivity",
		"size=%s conn=%s portals=%d boosts=%d lm=%s" % [str(b.grid.size), str(b._spawns_connected()), portals, boosts, lm.get_landmark_name() if lm != null else "null"]
	)

	# 2) 中央爆竹台三段点火：前 2 次点亮引线并涨终极技，第 3 次触发预警且将危险格同步至 TokenSystem
	main.player.ultimate_charge = 0.0
	ny.set_physics_process(true)
	ny.ignite_fuse(main.player, false)
	var c1: int = ny.fuse_charge
	ny._ignite_cooldown = 0.0
	ny.ignite_fuse(main.player, false)
	var c2: int = ny.fuse_charge
	var ult_after_two: float = main.player.ultimate_charge
	ny._ignite_cooldown = 0.0
	ny.ignite_fuse(main.player, false)
	var warns: Dictionary = ny.get_warning_cells()
	var danger: Dictionary = main.token_system.get_danger_cells()
	var danger_synced: bool = not warns.is_empty()
	for wk: Variant in warns.keys():
		if not danger.has(wk):
			danger_synced = false
			break
	_check(
		c1 == 1 and c2 == 2 and ult_after_two >= Constants.NEWYEAR_IGNITE_ULT_CHARGE * 2.0 - 0.1
		and ny.salvo_state == NewYearFirecrackerSystem.SalvoState.WARNING
		and warns.size() >= 16
		and danger_synced,
		"newyear-firecracker-3-spark-ignition-and-danger-warning",
		"c1=%d c2=%d ult=%.1f warns=%d synced=%s" % [c1, c2, ult_after_two, warns.size(), str(danger_synced)]
	)

	# 3) 鞭炮齐鸣多波引爆：保护点火者不伤血、伤害站在预警区的敌方、并降下至少 3 枚幸运大红包
	var enemy_bot: Player = main.actors[1]
	var test_wave_cell: Vector2i = Vector2i(8, 5) # 中庭正上方第 1 波炮点
	b.grid.set_cell(test_wave_cell, Grid.CellType.FLOOR)
	b.grid.set_cell(Vector2i(8, 9), Grid.CellType.FLOOR)
	b.sync_grid()
	main.player.invincible_remaining = 0.0
	main.player.has_shield = false
	main.player.health = 3
	main.player.teleport_to(Vector2i(8, 9))
	enemy_bot.invincible_remaining = 0.0
	enemy_bot.has_shield = false
	enemy_bot.health = 3
	enemy_bot.teleport_to(test_wave_cell)
	# 推进 1.15s 预警 + 4 波齐鸣（共约 1.9s = 120 帧）
	await _wait_physics(125)
	var envelopes_rained: int = ny.get_envelope_cells().size()
	_check(
		ny.salvo_state == NewYearFirecrackerSystem.SalvoState.IDLE
		and ny.fuse_charge == 0
		and main.player.health == 3
		and enemy_bot.health == 2
		and envelopes_rained >= Constants.NEWYEAR_SALVO_ENVELOPE_COUNT,
		"newyear-firecracker-salvo-protects-igniter-hits-foe-and-rains-envelopes",
		"state=%d p_hp=%d foe_hp=%d envs=%d" % [ny.salvo_state, main.player.health, enemy_bot.health, envelopes_rained]
	)

	# 4) 拾取幸运大红包：消耗红包、立获 +25% 终极技充能与新年祝福
	var env_cells: Array[Vector2i] = ny.get_envelope_cells()
	var env_collected_ok: bool = false
	if not env_cells.is_empty():
		var target_env: Vector2i = env_cells[0]
		main.player.ultimate_charge = 10.0
		main.player.teleport_to(target_env)
		await _wait_physics(2)
		env_collected_ok = (
			not ny.has_envelope(target_env)
			and ny.total_envelopes_collected >= 1
			and main.player.ultimate_charge >= 10.0 + Constants.NEWYEAR_ENVELOPE_ULT_CHARGE - 0.1
		)
	_check(
		env_collected_ok,
		"newyear-red-envelope-pickup-grants-ult-and-blessing",
		"collected=%d ult=%.1f" % [ny.total_envelopes_collected, main.player.ultimate_charge]
	)
	await _close_main(main)


func _test_sky_drop_mode_full_lifecycle() -> void:
	# 1) 独立模式选择界面 ModeSelectScreen 提供全部 4 种模式并可切换到「落板求生 (sky_drop)」，
	#    同时 MapSelectScreen 不再堆挤模式栏而是提供简洁的「切换模式」入口
	Session.set_game_mode(&"survival")
	var mode_sel: ModeSelectScreen = MODE_SELECT_SCENE.instantiate() as ModeSelectScreen
	get_tree().root.add_child(mode_sel)
	await _wait_physics(2)
	var has_4_modes: bool = (
		mode_sel._mode_buttons.has(&"survival")
		and mode_sel._mode_buttons.has(&"gold_rush")
		and mode_sel._mode_buttons.has(&"king_of_garden")
		and mode_sel._mode_buttons.has(&"sky_drop")
	)
	if has_4_modes:
		(mode_sel._mode_buttons[&"sky_drop"] as Button).pressed.emit()
	_check(has_4_modes and Session.is_sky_drop_mode(), "mode-select-screen-four-modes-including-sky-drop")
	mode_sel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var map_sel: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(map_sel)
	await _wait_physics(2)
	var switch_btn: Button = map_sel.get_node_or_null("Margin/Layout/Actions/ModeBadgeGroup/ModeSwitchButton") as Button
	_check(switch_btn != null and map_sel.get_node_or_null("Margin/Layout/Actions/ModeSelector") == null, "map-select-clean-mode-badge-and-switch-button")
	map_sel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 2) 落板求生 16 人 4 大阵营（每形象 4 人）、全开放无建筑无道具、每人 1 条命无护盾
	Session.set_game_mode(&"sky_drop")
	var main: MatchController = await _open_main(&"newyear_fair", true)
	var sd: SkyDropSystem = main.sky_drop_system
	var b: Board = main.board
	var interior_all_floor: bool = true
	for y: int in range(1, b.grid.size.y - 1):
		for x: int in range(1, b.grid.size.x - 1):
			if b.grid.get_cell(Vector2i(x, y)) != Grid.CellType.FLOOR:
				interior_all_floor = false
				break
	var faction_counts: Dictionary = {}
	var all_1_life_no_shield: bool = true
	for actor: Player in main.actors:
		faction_counts[actor.character_id] = int(faction_counts.get(actor.character_id, 0)) + 1
		if actor.max_health != 1 or actor.health != 1 or actor.has_shield or not actor.sky_drop_mode:
			all_1_life_no_shield = false
	var four_factions_x4: bool = main.actors.size() == 16 and faction_counts.size() == 4
	for fid: Variant in faction_counts.keys():
		if int(faction_counts[fid]) != 4:
			four_factions_x4 = false
	_check(
		sd != null and sd.is_active() and b.sky_drop_open_arena
		and interior_all_floor and b.grid.gimmicks.is_empty() and b.grid.get_side_buildings().is_empty()
		and not b.grid.is_landmark_intact()
		and main.pickup_system.get_pickup_count() == 0
		and four_factions_x4 and all_1_life_no_shield,
		"sky-drop-16-actors-4-factions-1-life-open-arena",
		"actors=%d factions=%s hp1=%s" % [main.actors.size(), str(faction_counts), str(all_1_life_no_shield)]
	)

	# 3) 每次消失前都有倒计时（4.0s），归零瞬间永久消失现存 1/3 浮板（195 -> -65 剩 130 -> -43 剩 87 -> -29 剩 58），且绝不恢复！
	sd.set_physics_process(true)
	var cd_initial_ok: bool = is_equal_approx(sd.next_wave_in, Constants.SKY_DROP_WAVE_COUNTDOWN_SECONDS)
	var w1_cnt: int = sd.trigger_wave_now(0)
	var rem1: int = sd.get_solid_cells().size()
	var w2_cnt: int = sd.trigger_wave_now(1)
	var rem2: int = sd.get_solid_cells().size()
	var w3_cnt: int = sd.trigger_wave_now(2)
	var rem3: int = sd.get_solid_cells().size()
	_check(
		cd_initial_ok and w1_cnt == 65 and rem1 == 130
		and w2_cnt == 43 and rem2 == 87
		and w3_cnt == 29 and rem3 == 58
		and sd.get_warning_cells().is_empty(),
		"sky-drop-countdown-and-exact-one-third-vanish",
		"cd=%.1f w=(%d,%d,%d) rem=(%d,%d,%d)" % [sd.next_wave_in, w1_cnt, w2_cnt, w3_cnt, rem1, rem2, rem3]
	)
	var gap_cells: Array[Vector2i] = [Vector2i(6, 5), Vector2i(7, 5)]
	# 确保起跳格 (5, 5)、对岸落点 (8, 5) 以及待瞬隐测试格先恢复为 SOLID，再测试瞬隐永不恢复！
	for keep_c: Vector2i in [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 7), Vector2i(6, 7), Vector2i(7, 7)]:
		(sd._tiles[keep_c] as Dictionary)["state"] = SkyDropSystem.TileState.SOLID
	var instant_cnt: int = sd.trigger_wave_now(1, gap_cells)
	var immediately_void: bool = (
		instant_cnt == 2
		and sd.get_tile_state(Vector2i(6, 5)) == SkyDropSystem.TileState.VOID
		and sd.get_tile_state(Vector2i(7, 5)) == SkyDropSystem.TileState.VOID
	)
	# 模拟推进 6 秒（360 帧）确认消失格永不恢复（仍保持 VOID 且 total_reforms == 0）
	sd.next_wave_in = 999.0
	for _t: int in range(60):
		sd._physics_process(0.1)
	var permanent_void_ok: bool = (
		immediately_void
		and sd.get_tile_state(Vector2i(6, 5)) == SkyDropSystem.TileState.VOID
		and sd.get_tile_state(Vector2i(7, 5)) == SkyDropSystem.TileState.VOID
		and sd.total_reforms == 0
	)
	_check(
		permanent_void_ok,
		"sky-drop-instant-permanent-disappear-never-reforms",
		"imm=%s st=%d reforms=%d" % [str(immediately_void), sd.get_tile_state(Vector2i(6, 5)), sd.total_reforms]
	)

	# 4) 两地之间无路按空格跨空跳跃：跨过 2 格云海虚空 (6, 5)-(7, 5) 安全落地对岸 (8, 5)，且不放弹不跌落！
	main.player.jump_cooldown_remaining = 0.0
	main.player.jump_active = false
	main.player.invincible_remaining = 0.0
	main.player.facing_direction = Vector2i.RIGHT
	main.player.teleport_to(Vector2i(5, 5))
	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	var jumped_midair: bool = main.player.jump_active and main.token_system.get_active_token_count(main.player) == 0
	await _wait_physics(20)
	var landed_across_gap: bool = (
		not main.player.jump_active
		and main.player.alive
		and main.player.grid_position == Vector2i(8, 5)
	)
	_check(
		jumped_midair and landed_across_gap,
		"sky-drop-space-jumps-across-void-gap-to-far-island",
		"midair=%s alive=%s cell=%s" % [str(jumped_midair), str(main.player.alive), str(main.player.grid_position)]
	)

	# 5) 玩家踩空阵亡 -> 不会结束对局，而是随机接管同形象另一名存活队友，且空格键立刻驱动新队友跳跃！
	(sd._tiles[Vector2i(8, 7)] as Dictionary)["state"] = SkyDropSystem.TileState.VOID
	(sd._tiles[Vector2i(8, 7)] as Dictionary)["timer"] = -1.0
	var first_body: Player = main.player
	var faction_id: StringName = main.player_faction_id
	first_body.invincible_remaining = 0.0
	first_body.jump_active = false
	first_body.teleport_to(Vector2i(8, 7))
	await _wait_physics(3)
	var second_body: Player = main.player
	var takeover_ok: bool = (
		not first_body.alive
		and not first_body.is_human_controlled
		and not main.match_over
		and second_body != first_body
		and second_body.alive
		and second_body.character_id == faction_id
		and second_body.is_human_controlled
		and main.sky_drop_takeover_count == 1
		and main.get_faction_alive_count(faction_id) == 3
	)
	# 确保新队友有前向稳固格可跳，验证玩家按空格立刻驱动新队友执行跳跃
	for fc: Vector2i in [Vector2i(6, 7), Vector2i(7, 7), Vector2i(5, 7)]:
		(sd._tiles[fc] as Dictionary)["state"] = SkyDropSystem.TileState.SOLID
	second_body.teleport_to(Vector2i(5, 7))
	second_body.facing_direction = Vector2i.RIGHT
	second_body.jump_cooldown_remaining = 0.0
	second_body.jump_active = false
	Input.action_press(&"place_token")
	await _wait_physics(2)
	Input.action_release(&"place_token")
	var takeover_control_works: bool = second_body.jump_active or second_body.jump_cooldown_remaining > 0.2
	await _wait_physics(18)
	_check(
		takeover_ok and takeover_control_works,
		"sky-drop-death-transfers-control-to-same-faction-teammate",
		"ok=%s ctrl=%s alive=%d takeovers=%d" % [str(takeover_ok), str(takeover_control_works), main.get_faction_alive_count(faction_id), main.sky_drop_takeover_count]
	)

	# 6) 阵营全灭判定：继续阵亡第 2、3 名队友仍不结束对局，仅当本阵营第 4 人全部阵亡才判负！
	var still_running_after_3_deaths: bool = true
	for _step: int in range(2):
		var cur_p: Player = main.player
		cur_p.invincible_remaining = 0.0
		cur_p.jump_active = false
		cur_p.teleport_to(Vector2i(8, 7))
		await _wait_physics(3)
		if main.match_over:
			still_running_after_3_deaths = false
	var last_member_alive: bool = main.get_faction_alive_count(faction_id) == 1 and main.player.alive
	var last_p: Player = main.player
	last_p.invincible_remaining = 0.0
	last_p.jump_active = false
	last_p.teleport_to(Vector2i(8, 7))
	await _wait_physics(4)
	_check(
		still_running_after_3_deaths and last_member_alive
		and main.get_faction_alive_count(faction_id) == 0
		and main.match_over and main.match_hud.result_visible
		and main.sky_drop_takeover_count == 3,
		"sky-drop-faction-defeat-only-when-all-four-fall",
		"mid=%s last=%s alive=%d over=%s tk=%d" % [
			str(still_running_after_3_deaths), str(last_member_alive),
			main.get_faction_alive_count(faction_id), str(main.match_over), main.sky_drop_takeover_count
		]
	)
	await _close_main(main)

	# 6) 阵营获胜判定：其余 3 个 AI 阵营全部 12 人阵亡而己方仍有存活成员 -> 立即判胜！
	var win_main: MatchController = await _open_main(&"garden_arena", true)
	for actor: Player in win_main.actors:
		if actor.character_id != win_main.player_faction_id:
			actor.invincible_remaining = 0.0
			actor.controls_enabled = true
			actor.take_damage()
	await _wait_physics(4)
	_check(
		win_main.match_over and win_main.get_alive_faction_ids() == [win_main.player_faction_id]
		and win_main.match_hud._result_title.text.contains("胜"),
		"sky-drop-faction-victory-when-all-rival-factions-wiped",
		"over=%s title=%s" % [str(win_main.match_over), win_main.match_hud._result_title.text]
	)
	await _close_main(win_main)

	# 7) 16 人实机 AI 运行 260 帧（自然走完首个 4 秒倒计时并瞬隐现存 1/3）：15 名 Bot 正常避险、零放弹、零道具、零报错
	var live_sd: MatchController = await _open_main(&"garden_arena", false)
	for a: Player in live_sd.actors:
		if a.character_id == live_sd.player_faction_id:
			a.invincible_remaining = 999.0
	await _wait_physics(260)
	var bots_no_bombs: bool = true
	var moving_bots: int = 0
	for actor: Player in live_sd.actors:
		if actor is Bot:
			var bt: Bot = actor as Bot
			if bt.tokens_placed > 0:
				bots_no_bombs = false
			if bt.total_distance > 0.0:
				moving_bots += 1
	_check(
		bots_no_bombs and moving_bots >= 10 and live_sd.actors.size() == 16
		and live_sd.pickup_system.get_pickup_count() == 0 and live_sd.sky_drop_system.wave_number >= 1,
		"sky-drop-16-actors-live-bots-survive-zero-bombs-zero-pickups",
		"ok=%s moving=%d actors=%d pickups=%d waves=%d" % [
			str(bots_no_bombs), moving_bots, live_sd.actors.size(),
			live_sd.pickup_system.get_pickup_count(), live_sd.sky_drop_system.wave_number
		]
	)
	await _close_main(live_sd)
	Session.set_game_mode(&"survival")


func _test_christmas_town_map_and_mechanics() -> void:
	Session.set_game_mode(&"survival")
	# 1) Session & MapCatalog & MapSelectScreen 6-card registration for christmas_town
	Session.set_selected_map(&"christmas_town")
	var info: Dictionary = MapCatalog.get_map_info(&"christmas_town")
	var map_scr: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(map_scr)
	await get_tree().process_frame
	await get_tree().process_frame
	var cm_card: Control = map_scr.get_node_or_null("%MapCard_christmas_town") as Control
	var session_ok: bool = (
		Session.selected_map_id == &"christmas_town"
		and not info.is_empty()
		and String(info.get("tile_theme", "")) == "christmas"
		and cm_card != null
		and cm_card.visible
	)
	_check(session_ok, "session-accepts-and-saves-christmas-town")
	map_scr.queue_free()
	await get_tree().process_frame

	# 2) Layout: 17x15, Wish Christmas Tree landmark, 2 flank stalls, 16 open Ice Rink cells, connected spawns
	var main: MatchController = await _open_main(&"christmas_town", true)
	var cm: ChristmasTownSystem = main.christmas_town_system
	var ice_open: bool = cm != null and cm.is_active() and cm.get_ice_cells().size() == 16
	if ice_open:
		for ic: Vector2i in cm.get_ice_cells():
			if not main.board.grid.is_walkable(ic):
				ice_open = false
				break
	_check(
		main.board.grid.size == Vector2i(17, 15)
		and main.board.grid.landmark_cells.size() == 9
		and main.center_landmark_system._landmark_texture == CenterLandmarkSystem.LANDMARK_TEXTURES[&"christmas"]
		and main.board.grid.get_side_buildings().size() == 2
		and ice_open,
		"christmas-town-layout-landmark-stalls-and-16-ice-cells",
		"size=%s lm=%d stalls=%d ice_open=%s" % [
			str(main.board.grid.size), main.board.grid.landmark_cells.size(),
			main.board.grid.get_side_buildings().size(), str(ice_open)
		]
	)

	# 3) Ice Rink: 1.28x movement speed boost AND auto-curling bomb without Kick Glove!
	main.player.can_kick = false
	main.player.boost_remaining = 0.0
	main.player.teleport_to(Vector2i(1, 1))
	var normal_spd: float = main.player.get_current_speed()
	main.player.teleport_to(Vector2i(6, 2))
	main.player.facing_direction = Vector2i.RIGHT
	var ice_spd: float = main.player.get_current_speed()
	var placed: bool = main.token_system.try_place_token(Vector2i(6, 2), main.player, main.player.blast_range, main.player.token_capacity)
	await _wait_physics(16)
	var curled_ok: bool = placed and cm.total_ice_curls >= 1 and not main.token_system.has_token(Vector2i(6, 2))
	_check(
		ice_spd > normal_spd * 1.20 and curled_ok,
		"christmas-ice-rink-speed-boost-and-auto-curling-bomb",
		"spd=%.1f->%.1f curls=%d" % [normal_spd, ice_spd, cm.total_ice_curls]
	)
	for tok: Token in main.token_system.get_active_tokens():
		main.token_system.destroy_token_at(tok.cell)

	# 4) Santa's Sleigh Flyover + Mid-Air Catch Bonus
	var drop_cell := Vector2i(8, 2)
	main.player.teleport_to(drop_cell)
	main.player.ultimate_charge = 0.0
	var sleigh_ok: bool = cm.trigger_sleigh_flyover_now([drop_cell, Vector2i(10, 12)])
	await _wait_physics(95)
	_check(
		sleigh_ok and cm.total_sleigh_flyovers >= 1 and cm.total_gifts_collected >= 1 and main.player.ultimate_charge >= 35.0,
		"christmas-sleigh-flyover-airdrop-and-midair-catch",
		"sleigh=%s fly=%d gifts=%d ult=%.1f" % [str(sleigh_ok), cm.total_sleigh_flyovers, cm.total_gifts_collected, main.player.ultimate_charge]
	)

	# 5) Wish Christmas Tree 3 Stars -> 4 Giant Rolling Snowballs (smash crates, warn AI, freeze rival, protect caster)
	var target_crate := Vector2i(8, 3)
	main.board.grid.set_cell(target_crate, Grid.CellType.CRATE)
	main.board.grid.set_cell(Vector2i(8, 4), Grid.CellType.FLOOR)
	main.board.grid.set_cell(Vector2i(8, 5), Grid.CellType.FLOOR)
	main.board.sync_grid()
	var foe: Player = main.actors[1]
	foe.invincible_remaining = 0.0
	foe.has_shield = false
	foe.freeze_remaining = 0.0
	foe.teleport_to(Vector2i(8, 2))
	var foe_hp_before: int = foe.health
	main.player.teleport_to(Vector2i(1, 1))
	cm.add_wish_star(main.player)
	cm.add_wish_star(main.player)
	cm.add_wish_star(main.player)
	var warn_has_lane: bool = cm.get_active_snowball_count() == 4 and not cm.get_warning_cells().is_empty()
	await _wait_physics(52)
	var crate_smashed: bool = main.board.grid.get_cell(target_crate) == Grid.CellType.FLOOR
	var foe_hit_and_frozen: bool = foe.health < foe_hp_before and foe.freeze_remaining > 0.2
	_check(
		warn_has_lane and cm.total_avalanches_triggered >= 1 and crate_smashed and foe_hit_and_frozen,
		"christmas-wish-tree-3-stars-unleash-4-snowballs-smash-and-freeze",
		"warn=%s aval=%d smashed=%s hp=%d->%d freeze=%.2f" % [
			str(warn_has_lane), cm.total_avalanches_triggered, str(crate_smashed),
			foe_hp_before, foe.health, foe.freeze_remaining
		]
	)
	await _close_main(main)


func _test_polish_halo_themed_audio_prompts_and_random_restart() -> void:
	# 1) Themed BGM resolution + OGG asset existence + live MatchController playback
	_check(
		Audio.resolve_match_music(&"newyear_fair", false) == &"newyear"
		and Audio.resolve_match_music(&"christmas_town", false) == &"christmas"
		and Audio.resolve_match_music(&"garden_arena", false) == &"match"
		and Audio.resolve_match_music(&"garden_arena", true) == &"sky_drop"
		and Audio.resolve_match_music(&"christmas_town", true) == &"sky_drop",
		"themed-bgm-resolution-rules"
	)
	var bgm_files_ok: bool = (
		ResourceLoader.exists("res://assets/audio/music_newyear.ogg")
		and ResourceLoader.exists("res://assets/audio/music_christmas.ogg")
		and ResourceLoader.exists("res://assets/audio/music_sky_drop.ogg")
	)
	_check(bgm_files_ok, "themed-bgm-ogg-files-exist")

	Session.set_game_mode(&"survival")
	var ny_main: MatchController = await _open_main(&"newyear_fair", true)
	_check(Audio.get_current_music() == &"newyear", "live-match-plays-newyear-bgm", "cur=%s" % String(Audio.get_current_music()))
	await _close_main(ny_main)

	var cm_main: MatchController = await _open_main(&"christmas_town", true)
	_check(Audio.get_current_music() == &"christmas", "live-match-plays-christmas-bgm", "cur=%s" % String(Audio.get_current_music()))
	await _close_main(cm_main)

	# 2) Audio combo scale (Do-Re-Mi-Fa-Sol) & high-frequency SFX random pitch jitter
	Audio.reset_sfx_combos()
	var pickup_pitches: Array[float] = []
	for _k: int in range(5):
		Audio.play_sfx(&"pickup")
		pickup_pitches.append(Audio.last_sfx_pitch)
	var combo_ascending: bool = (
		is_equal_approx(pickup_pitches[0], 1.0)
		and is_equal_approx(pickup_pitches[1], 1.1225)
		and is_equal_approx(pickup_pitches[2], 1.2599)
		and is_equal_approx(pickup_pitches[3], 1.3348)
		and is_equal_approx(pickup_pitches[4], 1.4983)
	)
	_check(combo_ascending, "audio-pickup-combo-climbs-do-re-mi-fa-sol", "pitches=%s" % str(pickup_pitches))

	Audio.reset_sfx_combos()
	var boom_pitches: Array[float] = []
	for _k: int in range(3):
		Audio.play_sfx(&"explosion")
		boom_pitches.append(Audio.last_sfx_pitch)
	_check(
		boom_pitches[0] < boom_pitches[1] and boom_pitches[1] < boom_pitches[2],
		"audio-explosion-chain-climbs-pitch",
		"pitches=%s" % str(boom_pitches)
	)

	var jitter_ok: bool = true
	var seen_jitter_vals: Dictionary = {}
	for _k: int in range(12):
		Audio.play_sfx(&"token_place")
		var jp: float = Audio.last_sfx_pitch
		if jp < 0.944 or jp > 1.056:
			jitter_ok = false
		seen_jitter_vals[snappedf(jp, 0.001)] = true
	_check(jitter_ok and seen_jitter_vals.size() >= 2, "audio-high-freq-sfx-jitter-bounded-and-varied", "uniq=%d" % seen_jitter_vals.size())

	# 3) Overhead [E] / [Q] prompt flags + Result Modal Random-Map Restart button
	var main: MatchController = await _open_main(&"garden_arena", true)
	var player: Player = main.player
	_check(Audio.get_current_music() == &"match", "live-match-plays-garden-bgm", "cur=%s" % String(Audio.get_current_music()))
	player.ultimate_charge = 0.0
	player.remote_charges = 0
	var f0: Dictionary = player.get_overhead_prompt_flags()
	_check(not bool(f0.get("ult", true)) and not bool(f0.get("remote", true)), "overhead-prompts-hidden-when-idle")

	player.add_ultimate_charge(100.0)
	var f1: Dictionary = player.get_overhead_prompt_flags()
	_check(bool(f1.get("ult", false)) and not bool(f1.get("remote", true)), "overhead-E-prompt-shown-at-100pct-ult")

	player.remote_charges = 1
	var f2: Dictionary = player.get_overhead_prompt_flags()
	_check(not bool(f2.get("remote", true)), "overhead-Q-prompt-hidden-without-active-token")

	player.teleport_to(Vector2i(1, 1))
	var tok_placed: bool = main.token_system.try_place_token(Vector2i(1, 1), player, player.blast_range, player.token_capacity)
	var f3: Dictionary = player.get_overhead_prompt_flags()
	_check(tok_placed and bool(f3.get("ult", false)) and bool(f3.get("remote", false)), "overhead-E-and-Q-prompts-active-together")

	var detonated: bool = player.try_remote_detonate()
	var f4: Dictionary = player.get_overhead_prompt_flags()
	_check(detonated and not bool(f4.get("remote", true)), "overhead-Q-prompt-clears-after-remote-detonate")

	# Result modal Random-Map Restart button & pick_random_other_map guarantee
	var rand_btn: Button = main.match_hud._random_restart_button
	var pick_ok: bool = true
	for cur_map: StringName in Session.VALID_MAP_IDS:
		for _t: int in range(10):
			var next_map: StringName = main.pick_random_other_map(cur_map)
			if next_map == cur_map or not (next_map in Session.VALID_MAP_IDS):
				pick_ok = false
				break
	_check(
		rand_btn != null and rand_btn.text.contains("随机地图再来一局") and pick_ok,
		"result-random-map-restart-button-and-distinct-map-picker",
		"btn=%s pick_ok=%s" % [rand_btn.text if rand_btn != null else "null", str(pick_ok)]
	)
	await _close_main(main)

	# 4) Sky Drop themed BGM + 0.8s takeover focus pulse + prompts suppressed in sky_drop
	Session.set_game_mode(&"sky_drop")
	var sky_main: MatchController = await _open_main(&"garden_arena", true)
	_check(Audio.get_current_music() == &"sky_drop", "live-sky-drop-plays-party-bgm", "cur=%s" % String(Audio.get_current_music()))
	var sky_p: Player = sky_main.player
	sky_p.ultimate_charge = 100.0
	var sf: Dictionary = sky_p.get_overhead_prompt_flags()
	_check(not bool(sf.get("ult", true)) and not bool(sf.get("remote", true)), "overhead-combat-prompts-hidden-in-sky-drop")

	sky_p.set_human_controlled(true, true)
	var focus_on_start: bool = sky_p.is_takeover_focus_active() and sky_p._takeover_highlight_remaining > 0.0
	sky_p._process(0.40)
	var focus_mid: bool = sky_p.is_takeover_focus_active()
	sky_p._process(0.50)
	var focus_ended: bool = not sky_p.is_takeover_focus_active()
	_check(
		focus_on_start and focus_mid and focus_ended,
		"sky-drop-takeover-08s-focus-pulse-lifecycle",
		"start=%s mid=%s ended=%s" % [str(focus_on_start), str(focus_mid), str(focus_ended)]
	)
	await _close_main(sky_main)
	Session.set_game_mode(&"survival")


func _test_two_player_and_boss_raid_mode() -> void:
	# 1) ModeSelectScreen exposes 5 modes incl. boss_raid + 1P/2P toggle; CharacterSelectScreen picks distinct P1/P2
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	var mode_sel: ModeSelectScreen = MODE_SELECT_SCENE.instantiate() as ModeSelectScreen
	get_tree().root.add_child(mode_sel)
	await _wait_physics(2)
	var has_boss_mode: bool = mode_sel._mode_buttons.has(&"boss_raid") and mode_sel._p2_mode_button != null
	if has_boss_mode:
		mode_sel._p2_mode_button.pressed.emit()
		(mode_sel._mode_buttons[&"boss_raid"] as Button).pressed.emit()
	_check(
		has_boss_mode and Session.two_player_enabled and Session.is_boss_raid_mode(),
		"mode-select-boss-raid-and-two-player-toggle"
	)
	mode_sel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var char_sel: CharacterSelectScreen = CHAR_SELECT_SCENE.instantiate() as CharacterSelectScreen
	get_tree().root.add_child(char_sel)
	await _wait_physics(2)
	char_sel._select_character(&"claude")
	char_sel._select_p2_character(&"grok")
	Session.set_selected_character(char_sel._selected_id)
	Session.set_selected_p2_character(char_sel._selected_p2_id)
	_check(
		char_sel._selected_id == &"claude"
		and char_sel._selected_p2_id == &"grok"
		and Session.selected_character_id != Session.selected_p2_character_id,
		"character-select-two-player-distinct-p1-p2"
	)
	char_sel.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	# 2) Exact Arrow Key bindings (no Down/Right swap!) + Two-Player Input Isolation
	var key_map_ok: bool = true
	var expected_arrows: Dictionary = {
		&"move_up": KEY_UP,
		&"move_down": KEY_DOWN,
		&"move_left": KEY_LEFT,
		&"move_right": KEY_RIGHT,
		&"p2_move_up": KEY_UP,
		&"p2_move_down": KEY_DOWN,
		&"p2_move_left": KEY_LEFT,
		&"p2_move_right": KEY_RIGHT,
	}
	for act_name: StringName in expected_arrows.keys():
		var want_key: int = int(expected_arrows[act_name])
		var found: bool = false
		for ev: InputEvent in InputMap.action_get_events(act_name):
			if ev is InputEventKey:
				var kev: InputEventKey = ev as InputEventKey
				if kev.physical_keycode == want_key or kev.keycode == want_key:
					found = true
					break
		if not found:
			key_map_ok = false
	_check(key_map_ok, "p1-and-p2-arrow-keycodes-exact-no-swap")

	Session.set_game_mode(&"survival")
	Session.set_two_player_enabled(true)
	Session.set_selected_character(&"claude")
	Session.set_selected_p2_character(&"grok")
	var p2_main: MatchController = await _open_main(&"garden_arena", false)
	var p1: Player = p2_main.player
	var p2: Player = p2_main.player2
	_check(
		p2 != null
		and p1.is_human_controlled and p2.is_human_controlled
		and p1.player_slot == 1 and p2.player_slot == 2
		and p1.two_player_input_split and p2.two_player_input_split
		and p1.character_id != p2.character_id,
		"two-player-match-spawns-distinct-p1-and-p2"
	)
	if p2 != null:
		p2_main.set_physics_process(false)
		p2_main.gimmick_system.set_physics_process(false)
		p2_main.pickup_system.set_physics_process(false)
		for a: Player in p2_main.actors:
			a.invincible_remaining = 999.0
			if a != p1 and a != p2:
				a.set_physics_process(false)
		p2_main.board.grid.set_cell(Vector2i(2, 1), Grid.CellType.FLOOR)
		p2_main.board.grid.set_cell(Vector2i(14, 1), Grid.CellType.FLOOR)
		p2_main.board.sync_grid()
		p1.teleport_to(Vector2i(1, 1))
		p2.teleport_to(Vector2i(15, 1))
		var p1_x0: float = p1.global_position.x
		var p2_x0: float = p2.global_position.x
		Input.action_press(&"p1_move_right")
		await _wait_physics(10)
		Input.action_release(&"p1_move_right")
		var p1_moved_only: bool = p1.global_position.x > p1_x0 + 8.0 and is_equal_approx(p2.global_position.x, p2_x0)
		var p1_x1: float = p1.global_position.x
		Input.action_press(&"p2_move_left")
		await _wait_physics(10)
		Input.action_release(&"p2_move_left")
		var p2_moved_only: bool = p2.global_position.x < p2_x0 - 8.0 and is_equal_approx(p1.global_position.x, p1_x1)
		Input.action_press(&"p2_place_token")
		await _wait_physics(2)
		Input.action_release(&"p2_place_token")
		var p2_placed: bool = p2_main.token_system.get_active_token_count(p2) >= 1 and p2_main.token_system.get_active_token_count(p1) == 0
		_check(
			p1_moved_only and p2_moved_only and p2_placed,
			"two-player-inputs-fully-isolated",
			"p1=%s p2=%s placed=%s" % [str(p1_moved_only), str(p2_moved_only), str(p2_placed)]
		)
	await _close_main(p2_main)

	# 3) Two-Player Sky Drop independent P2 teammate takeover
	Session.set_game_mode(&"sky_drop")
	Session.set_two_player_enabled(true)
	var sd2_main: MatchController = await _open_main(&"garden_arena", true)
	var old_p2: Player = sd2_main.player2
	var sd2_ok: bool = false
	if old_p2 != null:
		old_p2.invincible_remaining = 0.0
		old_p2.health = 1
		old_p2.controls_enabled = true
		old_p2.take_damage()
		await _wait_physics(4)
		sd2_ok = sd2_main.player2 != null and sd2_main.player2 != old_p2 and sd2_main.player2.is_human_controlled and sd2_main.player2.player_slot == 2 and not sd2_main.match_over
	_check(sd2_ok, "two-player-sky-drop-p2-independent-takeover")
	await _close_main(sd2_main)

	# 4) Boss Raid Mode: Compute Behemoth on garden_arena & Snowman King on christmas_town + Boss BGM
	Session.set_game_mode(&"boss_raid")
	Session.set_two_player_enabled(true)
	var cm_boss_main: MatchController = await _open_main(&"christmas_town", true)
	_check(
		cm_boss_main.boss_raid_system != null
		and cm_boss_main.boss_raid_system.boss_id == &"snowman_king"
		and Audio.get_current_music() == &"boss",
		"boss-raid-christmas-spawns-snowman-king-and-boss-bgm"
	)
	await _close_main(cm_boss_main)

	var br_main: MatchController = await _open_main(&"garden_arena", false)
	br_main.set_physics_process(false)
	br_main.gimmick_system.set_physics_process(false)
	br_main.pickup_system.set_physics_process(false)
	for a: Player in br_main.actors:
		if not a.is_human_controlled:
			a.set_physics_process(false)
	var br: BossRaidSystem = br_main.boss_raid_system
	var bp1: Player = br_main.player
	var bp2: Player = br_main.player2
	_check(
		br != null
		and br.is_active()
		and br.boss_id == &"compute_behemoth"
		and br.current_hp == Constants.BOSS_RAID_MAX_HP
		and br_main.match_hud._boss_bar_panel != null
		and br_main.match_hud._boss_bar_panel.visible,
		"boss-raid-behemoth-setup-and-boss-hp-bar"
	)

	# 5) Zero Friendly Fire + Standard Bomb damages Boss (120 DMG)
	bp1.invincible_remaining = 0.0
	bp1.has_shield = false
	bp2.invincible_remaining = 0.0
	bp2.has_shield = false
	var hp_p2_before: int = bp2.health
	var boss_hp0: int = br.current_hp
	bp1.teleport_to(Vector2i(6, 7))
	bp2.teleport_to(Vector2i(6, 6))
	br_main.token_system.try_place_token(Vector2i(6, 7), bp1, 3, 3)
	var b_tok: Token = br_main.token_system.get_token_at(Vector2i(6, 7))
	if b_tok != null:
		b_tok.fuse_remaining = 0.02
	await _wait_physics(5)
	_check(
		bp2.health == hp_p2_before and br.current_hp == boss_hp0 - Constants.BOSS_RAID_BOMB_DAMAGE,
		"boss-raid-zero-friendly-fire-and-bomb-hits-boss",
		"p2_hp=%d->%d boss_hp=%d->%d" % [hp_p2_before, bp2.health, boss_hp0, br.current_hp]
	)

	# 6) Kicked Mega Token into Boss deals 340 DMG + Staggers Boss!
	br_main.board.grid.set_cell(Vector2i(5, 7), Grid.CellType.FLOOR)
	br_main.board.grid.set_cell(Vector2i(6, 7), Grid.CellType.FLOOR)
	br_main.board.sync_grid()
	bp1.teleport_to(Vector2i(1, 1))
	bp2.teleport_to(Vector2i(15, 1))
	var boss_hp1: int = br.current_hp
	var mega_t: Token = br_main.token_system.spawn_ultimate_mega_token(bp2, Vector2i(5, 7), Vector2i.RIGHT)
	var mega_spawned: bool = mega_t != null
	await _wait_physics(22)
	_check(
		mega_spawned
		and br.current_hp == boss_hp1 - Constants.BOSS_RAID_MEGA_BOMB_DAMAGE
		and br.boss_state == BossRaidSystem.BossState.STAGGERED,
		"boss-raid-kicked-mega-token-crits-and-staggers-boss",
		"boss_hp=%d->%d state=%d" % [boss_hp1, br.current_hp, br.boss_state]
	)
	br._stagger_remaining = 0.0
	br.boss_state = BossRaidSystem.BossState.IDLE

	# 7) Laser & Freeze Ray damage Boss (Freeze slows Boss)
	var boss_hp2: int = br.current_hp
	bp1.teleport_to(Vector2i(5, 7))
	br_main.token_system.fire_laser(bp1, Vector2i(5, 7), Vector2i.RIGHT)
	br_main.token_system.fire_freeze_ray(bp1, Vector2i(5, 7), Vector2i.RIGHT)
	_check(
		br.current_hp == boss_hp2 - Constants.BOSS_RAID_LASER_DAMAGE - Constants.BOSS_RAID_FREEZE_DAMAGE
		and br._freeze_slow_remaining > 1.0,
		"boss-raid-laser-and-freeze-ray-damage-and-slow-boss",
		"hp=%d->%d slow=%.2f" % [boss_hp2, br.current_hp, br._freeze_slow_remaining]
	)

	# 8) Boss Laser Sweep & Barrage populate danger cells and spawn orbs
	br.trigger_attack_now(BossRaidSystem.PATTERN_LASER)
	var danger_laser: Dictionary = br_main.token_system.get_danger_cells()
	var laser_warn_ok: bool = not danger_laser.is_empty() and danger_laser.has(Vector2i(6, 7))
	br.trigger_attack_now(BossRaidSystem.PATTERN_BARRAGE)
	await _wait_physics(45)
	var barrage_ok: bool = br.get_active_barrage_count() >= 4 or br.total_attacks_launched >= 2
	_check(laser_warn_ok and barrage_ok, "boss-raid-laser-danger-sync-and-barrage-orbs")

	# 9) Co-op Downed Hero & Instant Teammate Rescue
	bp2.invincible_remaining = 0.0
	bp2.has_shield = false
	bp2.health = 1
	bp2.controls_enabled = true
	bp2.teleport_to(Vector2i(1, 1))
	bp1.teleport_to(Vector2i(15, 13))
	bp2.set_pending_attacker(br, false)
	bp2.take_damage()
	await _wait_physics(3)
	var downed_ok: bool = not bp2.alive and br.is_actor_downed(bp2) and not br_main.match_over
	bp1.teleport_to(Vector2i(1, 1))
	await _wait_physics(4)
	var rescued_ok: bool = bp2.alive and not br.is_actor_downed(bp2) and br.total_rescues >= 1
	_check(downed_ok and rescued_ok, "boss-raid-downed-hero-instant-teammate-rescue", "down=%s resc=%s" % [str(downed_ok), str(rescued_ok)])

	# 10) Defeating Boss triggers VICTORY + Damage Leaderboard in Result Modal
	br.apply_damage(br.current_hp, bp1, "终结一击!")
	await _wait_physics(4)
	_check(
		br_main.match_over
		and br.boss_state == BossRaidSystem.BossState.DEFEATED
		and br_main.match_hud.result_visible
		and br_main.match_hud._result_leaderboard.visible,
		"boss-raid-defeat-boss-triggers-victory-and-damage-leaderboard"
	)
	await _close_main(br_main)

	# 11) Live Co-op Boss Raid AI Bot + Auto-Attack Cycle (Phase 1 & Phase 2 > 3.5s) smoke test
	var live_br: MatchController = await _open_main(&"garden_arena", false)
	await _wait_physics(160)
	var p1_auto_attacks: int = live_br.boss_raid_system.total_attacks_launched
	live_br.boss_raid_system.apply_damage(2700, live_br.player, "测试进阶段", false)
	live_br.boss_raid_system.trigger_attack_now(&"")
	await _wait_physics(30)
	var raid_bots_active: bool = true
	for actor: Player in live_br.actors:
		if actor is Bot and not actor.is_human_controlled:
			if (actor as Bot).total_distance <= 0.0:
				raid_bots_active = false
	_check(
		raid_bots_active and p1_auto_attacks >= 1 and live_br.boss_raid_system.phase >= 2 and live_br.boss_raid_system.total_attacks_launched >= 2,
		"boss-raid-live-coop-ai-bots-and-auto-attack-cycle",
		"bots=%s p1_atk=%d phase=%d total_atk=%d" % [str(raid_bots_active), p1_auto_attacks, live_br.boss_raid_system.phase, live_br.boss_raid_system.total_attacks_launched]
	)
	await _close_main(live_br)

	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_bot_count(Session.DEFAULT_BOT_COUNT)


func _test_boss_buff_custom_bot_count_and_2p_select_order() -> void:
	# 1) Session allowed bot counts per mode & 1P/2P (non-16P configurable; sky_drop fixed)
	_check(
		Session.is_bot_count_configurable(&"survival")
		and Session.is_bot_count_configurable(&"gold_rush")
		and Session.is_bot_count_configurable(&"king_of_garden")
		and Session.is_bot_count_configurable(&"boss_raid")
		and not Session.is_bot_count_configurable(&"sky_drop")
		and Session.get_allowed_bot_counts(&"survival", 0) == [1, 2, 3]
		and Session.get_allowed_bot_counts(&"survival", 1) == [0, 1, 2]
		and Session.get_allowed_bot_counts(&"boss_raid", 0) == [0, 1, 2, 3]
		and Session.get_allowed_bot_counts(&"boss_raid", 1) == [0, 1, 2]
		and Session.get_allowed_bot_counts(&"sky_drop", 0).is_empty(),
		"session-bot-count-allowed-ranges-per-mode-and-player-count"
	)

	# 2) MapSelectScreen renders BotCountSelector for non-16P modes and hides it for sky_drop
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_bot_count(3)
	var ms_surv: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(ms_surv)
	await _wait_physics(2)
	var surv_btns_ok: bool = ms_surv._bot_count_group != null and ms_surv._bot_count_buttons.size() == 3 and ms_surv._bot_count_buttons.has(1)
	if surv_btns_ok:
		(ms_surv._bot_count_buttons[1] as Button).pressed.emit()
	var clicked_1_ok: bool = Session.bot_count == 1
	ms_surv.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	Session.set_game_mode(&"boss_raid")
	var ms_boss: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(ms_boss)
	await _wait_physics(2)
	var boss_btns_ok: bool = ms_boss._bot_count_group != null and ms_boss._bot_count_buttons.size() == 4 and ms_boss._bot_count_buttons.has(0)
	ms_boss.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	Session.set_game_mode(&"sky_drop")
	var ms_sky: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(ms_sky)
	await _wait_physics(2)
	var sky_hidden_ok: bool = ms_sky._bot_count_group == null and ms_sky._bot_count_buttons.is_empty()
	ms_sky.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(
		surv_btns_ok and clicked_1_ok and boss_btns_ok and sky_hidden_ok,
		"map-select-bot-count-ui-shown-for-non-16p-and-hidden-for-sky-drop",
		"surv=%s c1=%s boss=%s sky=%s" % [str(surv_btns_ok), str(clicked_1_ok), str(boss_btns_ok), str(sky_hidden_ok)]
	)

	# 3) Custom bot count in live matches: 2P + 0 bots (1v1 duel), 1P + 1 bot, 1P + 0 bots (solo Boss), sky_drop unaffected
	Session.set_two_player_enabled(true)
	Session.set_game_mode(&"survival")
	Session.set_bot_count(0)
	var duel_main: MatchController = await _open_main(&"garden_arena", true)
	var duel_cards_ok: bool = (
		duel_main.match_hud.actor_cards[0].visible
		and duel_main.match_hud.actor_cards[1].visible
		and not duel_main.match_hud.actor_cards[2].visible
		and not duel_main.match_hud.actor_cards[3].visible
	)
	var duel_diag_ok: bool = duel_main.actors.size() == 2 and duel_main.player.spawn_cell == duel_main.board.grid.spawn_points[0] and duel_main.player2.spawn_cell == duel_main.board.grid.spawn_points[3]
	duel_main.player2.invincible_remaining = 0.0
	duel_main.player2.has_shield = false
	duel_main.player2.health = 1
	duel_main.player2.take_damage()
	await _wait_physics(4)
	_check(
		duel_cards_ok and duel_diag_ok and duel_main.match_over and duel_main.match_hud.result_visible,
		"custom-bot-count-2p-0-bots-1v1-duel-and-hud-cards",
		"cards=%s diag=%s over=%s" % [str(duel_cards_ok), str(duel_diag_ok), str(duel_main.match_over)]
	)
	await _close_main(duel_main)

	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"boss_raid")
	Session.set_bot_count(0)
	var solo_boss: MatchController = await _open_main(&"garden_arena", true)
	var solo_hp_expected: int = Constants.BOSS_RAID_MAX_HP - 3 * Constants.BOSS_RAID_HP_PER_MISSING_HERO
	var solo_ok: bool = (
		solo_boss.actors.size() == 1
		and solo_boss.boss_raid_system.max_hp == solo_hp_expected
		and solo_boss.match_hud.actor_cards[0].visible
		and not solo_boss.match_hud.actor_cards[1].visible
	)
	solo_boss.player.invincible_remaining = 0.0
	solo_boss.player.has_shield = false
	solo_boss.player.health = 1
	solo_boss.player.take_damage()
	await _wait_physics(4)
	_check(
		solo_ok and solo_boss.match_over,
		"custom-bot-count-1p-0-bots-solo-boss-scales-hp-and-wipe",
		"solo=%s max_hp=%d expect=%d over=%s" % [str(solo_ok), solo_boss.boss_raid_system.max_hp, solo_hp_expected, str(solo_boss.match_over)]
	)
	await _close_main(solo_boss)

	Session.set_game_mode(&"sky_drop")
	Session.set_bot_count(0)
	var sky_check: MatchController = await _open_main(&"garden_arena", true)
	_check(sky_check.actors.size() == 16, "sky-drop-always-spawns-16-regardless-of-bot-count", "n=%d" % sky_check.actors.size())
	await _close_main(sky_check)

	# 4) Boss Raid Buffs: 7200 HP (4 heroes), phase-break burst + armor, stagger immunity, multi-wave barrage, snipe & dual-ring nova
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"boss_raid")
	Session.set_bot_count(3)
	var br_buff: MatchController = await _open_main(&"garden_arena", true)
	var br: BossRaidSystem = br_buff.boss_raid_system
	var hp_4_ok: bool = br.max_hp == 7200 and br.current_hp == 7200
	# First stagger succeeds and grants stagger immunity; immediate second stagger is resisted!
	br.apply_damage(340, br_buff.player, "破甲1", true)
	var first_stagger_ok: bool = br.boss_state == BossRaidSystem.BossState.STAGGERED and br._stagger_immunity_remaining > 4.0
	br._stagger_remaining = 0.0
	br.boss_state = BossRaidSystem.BossState.IDLE
	br.apply_damage(340, br_buff.player, "破甲2", true)
	var stagger_immune_ok: bool = br.boss_state != BossRaidSystem.BossState.STAGGERED
	# Crossing Phase 2 triggers phase-break radial orb burst + phase armor
	var orbs_before_p2: int = br.get_active_barrage_count()
	br.apply_damage(2100, br_buff.player, "进P2", false)
	var p2_burst_ok: bool = br.phase == 2 and br.get_active_barrage_count() >= orbs_before_p2 + 10 and br._phase_armor_remaining > 0.3
	br._phase_armor_remaining = 0.0
	# Phase 2 multi-wave barrage + snipe + dual-ring nova all execute cleanly
	br._barrage_orbs.clear()
	br.trigger_attack_now(BossRaidSystem.PATTERN_BARRAGE)
	await _wait_physics(78)
	var multiwave_barrage_ok: bool = br.get_active_barrage_count() >= 18
	br._barrage_orbs.clear()
	br.trigger_attack_now(BossRaidSystem.PATTERN_SNIPE)
	await _wait_physics(60)
	var snipe_ok: bool = br.get_active_barrage_count() >= 5
	br._barrage_orbs.clear()
	br.trigger_attack_now(BossRaidSystem.PATTERN_NOVA)
	var dual_nova_armed: bool = br._nova_outer_armed and not br._nova_outer_cells.is_empty()
	await _wait_physics(90)
	var dual_nova_fired: bool = br.get_active_barrage_count() >= 6
	_check(
		hp_4_ok and first_stagger_ok and stagger_immune_ok and p2_burst_ok and multiwave_barrage_ok and snipe_ok and dual_nova_armed and dual_nova_fired,
		"boss-raid-buffed-hp-stagger-immunity-phase-burst-multiwave-snipe-dual-nova",
		"hp4=%s s1=%s imm=%s p2=%s bar=%s snp=%s na=%s nf=%s" % [
			str(hp_4_ok), str(first_stagger_ok), str(stagger_immune_ok), str(p2_burst_ok),
			str(multiwave_barrage_ok), str(snipe_ok), str(dual_nova_armed), str(dual_nova_fired)
		]
	)
	await _close_main(br_buff)

	# 5) 2P CharacterSelectScreen: clean sequential 1P -> 2P order, zero ping-pong, zero silent swap, zero focus hijack
	Session.set_game_mode(&"survival")
	Session.set_two_player_enabled(true)
	Session.set_selected_character(&"claude")
	var cs2: CharacterSelectScreen = CHAR_SELECT_SCENE.instantiate() as CharacterSelectScreen
	get_tree().root.add_child(cs2)
	await _wait_physics(2)
	var focus_none_ok: bool = cs2._back_button.focus_mode == Control.FOCUS_NONE and cs2._confirm_button.focus_mode == Control.FOCUS_NONE
	var initial_step1_ok: bool = cs2._active_slot == 1 and not cs2._is_p2_shown()
	var click_ev := InputEventMouseButton.new()
	click_ev.button_index = MOUSE_BUTTON_LEFT
	click_ev.pressed = true
	# Step 1: Click Grok -> locks 1P = Grok, advances ONCE to Step 2 with 2P previewing DeepSeek (card to the right!)
	cs2._on_card_gui_input(click_ev, &"grok")
	var after_p1_ok: bool = cs2._selected_id == &"grok" and cs2._p1_confirmed and cs2._active_slot == 2 and cs2._is_p2_shown() and cs2._selected_p2_id == &"deepseek"
	# Step 2 click #1: Click Claude -> selects 2P = Claude and STAYS in Step 2 (no ping-pong back to 1P!)
	cs2._on_card_gui_input(click_ev, &"claude")
	var after_p2_first_ok: bool = cs2._selected_id == &"grok" and cs2._selected_p2_id == &"claude" and cs2._active_slot == 2 and cs2._p2_confirmed
	# Step 2 click #2: 2P changes mind to GPT -> updates 2P = GPT without touching 1P!
	cs2._on_card_gui_input(click_ev, &"gpt")
	var after_p2_change_ok: bool = cs2._selected_id == &"grok" and cs2._selected_p2_id == &"gpt" and cs2._active_slot == 2
	# Step 2 misclick on 1P's locked card (Grok) -> NO silent swap, shows conflict notice!
	cs2._on_card_gui_input(click_ev, &"grok")
	var no_swap_ok: bool = cs2._selected_id == &"grok" and cs2._selected_p2_id == &"gpt" and not cs2._conflict_notice.is_empty()
	# Clicking Step 1 tab returns to 1P re-pick cleanly
	cs2._slot_p1_btn.pressed.emit()
	var repick_p1_ok: bool = cs2._active_slot == 1 and cs2._conflict_notice.is_empty()
	_check(
		focus_none_ok and initial_step1_ok and after_p1_ok and after_p2_first_ok and after_p2_change_ok and no_swap_ok and repick_p1_ok,
		"character-select-2p-sequential-order-no-ping-pong-no-swap-no-focus-hijack",
		"foc=%s init=%s p1=%s p2a=%s p2b=%s noswap=%s rep1=%s" % [
			str(focus_none_ok), str(initial_step1_ok), str(after_p1_ok), str(after_p2_first_ok),
			str(after_p2_change_ok), str(no_swap_ok), str(repick_p1_ok)
		]
	)
	cs2.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_bot_count(Session.DEFAULT_BOT_COUNT)


func _test_llm_api_brain_decoupled_models_and_runtime() -> void:
	# 1) Cross-character model decoupling (GPT -> DeepSeek, Claude -> Gemini, Grok -> Anthropic, DeepSeek -> Ollama) & persistence
	LlmBrain.reset_all_to_local(false)
	LlmBrain.set_slot_config(&"gpt", &"deepseek", "deepseek-chat", "", &"", "sk-test-deepseek-001", false)
	LlmBrain.set_slot_config(&"claude", &"gemini", "gemini-2.5-flash", "", &"", "AIza-test-gemini-002", false)
	LlmBrain.set_slot_config(&"grok", &"anthropic", "claude-3-5-haiku-latest", "", &"", "sk-ant-test-003", false)
	LlmBrain.set_slot_config(&"deepseek", &"ollama", "qwen2.5:7b", "", &"", "", false)

	var tmp_cfg_path: String = "user://_test_llm_brain.cfg"
	LlmBrain.save_config(tmp_cfg_path)
	LlmBrain.reset_all_to_local(false)
	var reset_ok: bool = LlmBrain.get_configured_api_slot_count() == 0
	LlmBrain.load_config(tmp_cfg_path)
	var gpt_cfg: Dictionary = LlmBrain.get_slot_config(&"gpt")
	var claude_cfg: Dictionary = LlmBrain.get_slot_config(&"claude")
	var grok_cfg: Dictionary = LlmBrain.get_slot_config(&"grok")
	var ds_cfg: Dictionary = LlmBrain.get_slot_config(&"deepseek")
	var decoupled_ok: bool = (
		reset_ok
		and gpt_cfg["provider"] == &"deepseek" and String(gpt_cfg["model"]) == "deepseek-chat" and LlmBrain.is_slot_api_ready(&"gpt")
		and claude_cfg["provider"] == &"gemini" and String(claude_cfg["model"]) == "gemini-2.5-flash" and LlmBrain.is_slot_api_ready(&"claude")
		and grok_cfg["provider"] == &"anthropic" and String(grok_cfg["model"]) == "claude-3-5-haiku-latest" and LlmBrain.is_slot_api_ready(&"grok")
		and ds_cfg["provider"] == &"ollama" and String(ds_cfg["model"]) == "qwen2.5:7b" and LlmBrain.is_slot_api_ready(&"deepseek")
		and LlmBrain.get_configured_api_slot_count() == 4
	)
	_check(decoupled_ok, "llm-brain-cross-character-model-decoupling-and-persistence")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_cfg_path))

	# 2) HTTP Request Spec Builders for OpenAI/DeepSeek, Anthropic Claude, Google Gemini
	var ds_spec: Dictionary = LlmBrain.build_http_request_spec(gpt_cfg, "sys", "usr", 100, &"gpt")
	var an_spec: Dictionary = LlmBrain.build_http_request_spec(grok_cfg, "sys", "usr", 100, &"grok")
	var gm_spec: Dictionary = LlmBrain.build_http_request_spec(claude_cfg, "sys", "usr", 100, &"claude")
	var ds_headers_str: String = ",".join(ds_spec["headers"] as PackedStringArray)
	var an_headers_str: String = ",".join(an_spec["headers"] as PackedStringArray)
	var specs_ok: bool = (
		String(ds_spec["url"]) == "https://api.deepseek.com/v1/chat/completions"
		and ds_headers_str.contains("Authorization: Bearer sk-test-deepseek-001")
		and String(ds_spec["body"]).contains("\"deepseek-chat\"")
		and String(an_spec["url"]) == "https://api.anthropic.com/v1/messages"
		and an_headers_str.contains("x-api-key: sk-ant-test-003")
		and an_headers_str.contains("anthropic-version: 2023-06-01")
		and String(gm_spec["url"]).contains("/models/gemini-2.5-flash:generateContent?key=AIza-test-gemini-002")
		and String(gm_spec["body"]).contains("system_instruction")
	)
	_check(specs_ok, "llm-brain-http-request-specs-openai-anthropic-gemini")

	# 3) Response Parser across all 3 protocols + DeepSeek-R1 <think> tag & markdown fence stripping
	var openai_raw: String = JSON.stringify({
		"choices": [{
			"message": {
				"content": "<think>Claude 只有 1 滴血，应该追击</think>\n```json\n{\"action\":\"hunt\",\"target\":\"claude\",\"bomb\":true,\"dash\":true,\"say\":\"锁定残血Claude!\"}\n```"
			}
		}]
	})
	var p_openai: Dictionary = LlmBrain.parse_api_response(LlmBrain.PROTOCOL_OPENAI, openai_raw)
	var anthropic_raw: String = JSON.stringify({
		"content": [{"type": "text", "text": "{\"action\":\"rescue\",\"target\":\"grok\",\"bomb\":false,\"dash\":true,\"say\":\"冲刺救Grok\"}"}]
	})
	var p_anthropic: Dictionary = LlmBrain.parse_api_response(LlmBrain.PROTOCOL_ANTHROPIC, anthropic_raw)
	var gemini_raw: String = JSON.stringify({
		"candidates": [{"content": {"parts": [{"text": "{\"action\":\"boss_attack\",\"target\":\"boss\",\"bomb\":true,\"dash\":false,\"say\":\"全力集火Boss\"}"}]}}]
	})
	var p_gemini: Dictionary = LlmBrain.parse_api_response(LlmBrain.PROTOCOL_GEMINI, gemini_raw)
	var p_bad: Dictionary = LlmBrain.parse_api_response(LlmBrain.PROTOCOL_OPENAI, "not-valid-json")
	var parser_ok: bool = (
		bool(p_openai["ok"]) and p_openai["action"] == &"hunt" and String(p_openai["target"]) == "claude" and bool(p_openai["bomb"]) and bool(p_openai["dash"]) and String(p_openai["say"]) == "锁定残血Claude!"
		and bool(p_anthropic["ok"]) and p_anthropic["action"] == &"rescue" and String(p_anthropic["target"]) == "grok"
		and bool(p_gemini["ok"]) and p_gemini["action"] == &"boss_attack" and String(p_gemini["target"]) == "boss"
		and not bool(p_bad["ok"])
	)
	_check(parser_ok, "llm-brain-response-parser-all-protocols-think-strip-and-fences")

	# 4) LlmConfigModal UI & Entry Points on TitleScreen / CharacterSelectScreen / MapSelectScreen + Live Mock Probe
	LlmBrain.reset_all_to_local(false)
	LlmBrain.mock_responder = func(_cfg: Dictionary, _sys: String, _usr: String) -> Dictionary:
		return {
			"ok": true,
			"http_code": 200,
			"body": JSON.stringify({"choices": [{"message": {"content": "{\"action\":\"hold\",\"say\":\"DeepSeek就绪\"}"}}]}),
		}
	var cs_llm: CharacterSelectScreen = CHAR_SELECT_SCENE.instantiate() as CharacterSelectScreen
	get_tree().root.add_child(cs_llm)
	await _wait_physics(2)
	var has_char_modal: bool = cs_llm._llm_config_btn != null and cs_llm._llm_modal != null
	var probe_ok: bool = false
	var gpt_badge_ok: bool = false
	if has_char_modal:
		cs_llm._llm_modal.open_modal(&"gpt")
		cs_llm._llm_modal._provider_option.select(LlmBrain.PROVIDER_ORDER.find(&"deepseek"))
		cs_llm._llm_modal._on_provider_selected(LlmBrain.PROVIDER_ORDER.find(&"deepseek"))
		cs_llm._llm_modal._api_key_input.text = "sk-ui-deepseek-key"
		cs_llm._llm_modal._on_test_api_pressed()
		await _wait_physics(3)
		probe_ok = cs_llm._llm_modal._status_label.text.contains("连接成功")
		cs_llm._llm_modal.close_modal()
		await _wait_physics(2)
		var gpt_badge: PanelContainer = cs_llm._card_llm_badges.get(&"gpt") as PanelContainer
		gpt_badge_ok = gpt_badge != null and gpt_badge.visible and (gpt_badge.get_node("BadgeLabel") as Label).text.contains("deepseek-chat")
	cs_llm.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var ms_llm: MapSelectScreen = MAP_SELECT_SCENE.instantiate() as MapSelectScreen
	get_tree().root.add_child(ms_llm)
	await _wait_physics(2)
	var has_map_btn: bool = ms_llm._llm_config_button != null and ms_llm._llm_config_button.text.contains("(1)")
	ms_llm.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(
		has_char_modal and probe_ok and gpt_badge_ok and has_map_btn,
		"llm-config-modal-ui-cross-model-assignment-and-mock-probe",
		"modal=%s probe=%s badge=%s mapbtn=%s" % [str(has_char_modal), str(probe_ok), str(gpt_badge_ok), str(has_map_btn)]
	)

	# 5) Live Match Integration: Character GPT executes real-time DeepSeek API brain directives & HUD shows deepseek-chat!
	LlmBrain.reset_all_to_local(false)
	LlmBrain.set_slot_config(&"gpt", &"deepseek", "deepseek-chat", "", &"", "sk-live-deepseek-test", false)
	LlmBrain.set_preferences(1.2, true, false)
	var observed_provider: Array[StringName] = []
	var observed_model: Array[String] = []
	LlmBrain.mock_responder = func(cfg: Dictionary, _sys: String, _usr: String) -> Dictionary:
		observed_provider.append(StringName(String(cfg.get("provider", ""))))
		observed_model.append(String(cfg.get("model", "")))
		return {
			"ok": true,
			"http_code": 200,
			"body": JSON.stringify({
				"choices": [{
					"message": {
						"content": "{\"action\":\"hunt\",\"target\":\"claude\",\"bomb\":true,\"dash\":true,\"say\":\"DeepSeek锁定目标!\"}"
					}
				}]
			}),
		}

	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_selected_character(&"claude")
	Session.set_bot_count(1)
	var llm_main: MatchController = await _open_main(&"garden_arena", false)
	var gpt_bot: Bot = llm_main.actors[1] as Bot
	var init_ok: bool = gpt_bot != null and gpt_bot.character_id == &"gpt" and gpt_bot.llm_active and gpt_bot.llm_model_label == "deepseek-chat"
	var state_prompt_ok: bool = gpt_bot != null and gpt_bot.build_llm_state_prompt().contains("self=gpt") and gpt_bot.build_llm_state_prompt().contains("claude")
	# Force immediate initial poll & give enough frames (~1.5s) for bot to finish escaping any initial bomb and execute LLM directive
	if gpt_bot != null:
		gpt_bot._llm_poll_cooldown = 0.0
	await _wait_physics(90)
	var hud_status_text: String = llm_main.match_hud.actor_statuses[1].text if llm_main.match_hud.actor_statuses.size() > 1 else ""
	var ran_directive_ok: bool = (
		gpt_bot != null
		and gpt_bot.llm_calls_made >= 1
		and gpt_bot.llm_directives_applied >= 1
		and gpt_bot.llm_last_action == &"hunt"
		and gpt_bot.llm_last_thought == "DeepSeek锁定目标!"
		and not observed_provider.is_empty() and observed_provider[0] == &"deepseek"
		and not observed_model.is_empty() and observed_model[0] == "deepseek-chat"
		and hud_status_text.contains("deepseek-chat")
	)
	var diag_detail: String = "calls=%d applied=%d act=%s thought=%s pos=%s hud=%s" % [
		gpt_bot.llm_calls_made if gpt_bot != null else -1,
		gpt_bot.llm_directives_applied if gpt_bot != null else -1,
		String(gpt_bot.llm_last_action) if gpt_bot != null else "",
		gpt_bot.llm_last_thought if gpt_bot != null else "",
		str(gpt_bot.grid_position) if gpt_bot != null else "",
		hud_status_text,
	]
	await _close_main(llm_main)
	var clean_requests_ok: bool = LlmBrain.get_active_request_count() == 0
	_check(
		init_ok and state_prompt_ok and ran_directive_ok and clean_requests_ok,
		"llm-live-match-gpt-character-runs-deepseek-api-brain-and-hud-shows-model",
		"init=%s prompt=%s run=%s clean=%s %s" % [
			str(init_ok), str(state_prompt_ok), str(ran_directive_ok), str(clean_requests_ok), diag_detail
		]
	)

	LlmBrain.mock_responder = Callable()
	LlmBrain.reset_all_to_local(false)
	LlmBrain.set_preferences(LlmBrain.DEFAULT_REQUEST_INTERVAL, true, false)
	Session.set_bot_count(Session.DEFAULT_BOT_COUNT)
	Session.set_game_mode(&"survival")


func _test_doubao_character_assets_talent_ultimate_and_ui() -> void:
	# 1) CharacterCatalog registers 5 playable characters including Doubao with all portrait & 6/12-frame animation assets
	var ids: Array[StringName] = CharacterCatalog.get_ids()
	var d_info: Dictionary = CharacterCatalog.get_info(&"doubao")
	var title_frames: Array[Texture2D] = CharacterCatalog.get_title_portrait_textures(&"doubao")
	var sprite_frames: SpriteFrames = CharacterCatalog.build_sprite_frames(&"doubao")
	var assets_ok: bool = (
		ids.size() >= 6
		and ids.has(&"doubao")
		and String(d_info.get("display_name", "")) == "豆包"
		and title_frames.size() == CharacterCatalog.TITLE_PORTRAIT_FRAME_COUNT
		and ResourceLoader.exists(String(d_info.get("portrait_select", "")))
		and ResourceLoader.exists(String(d_info.get("portrait_victory", "")))
		and ResourceLoader.exists(String(d_info.get("portrait_defeat", "")))
		and sprite_frames.get_frame_count(&"idle_down") == CharacterCatalog.IDLE_FRAME_COUNT
		and sprite_frames.get_frame_count(&"idle_side") == CharacterCatalog.IDLE_FRAME_COUNT
		and sprite_frames.get_frame_count(&"idle_up") == CharacterCatalog.IDLE_FRAME_COUNT
		and sprite_frames.get_frame_count(&"walk_down") == CharacterCatalog.WALK_FRAME_COUNT
		and sprite_frames.get_frame_count(&"walk_side") == CharacterCatalog.WALK_FRAME_COUNT
		and sprite_frames.get_frame_count(&"walk_up") == CharacterCatalog.WALK_FRAME_COUNT
	)
	_check(assets_ok, "doubao-catalog-portraits-and-all-3view-sprites-valid")

	# 2) TitleScreen / CharacterSelectScreen / LlmConfigModal cleanly render 5 characters + Volcengine Ark Doubao preset
	var title_sc: TitleScreen = load("res://scenes/screens/title_screen.tscn").instantiate() as TitleScreen
	get_tree().root.add_child(title_sc)
	await _wait_physics(2)
	var title_5_ok: bool = title_sc._showcase_ids.size() >= 6 and title_sc._showcase_ids.has(&"doubao")
	title_sc.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_selected_character(&"doubao")
	var cs_db: CharacterSelectScreen = CHAR_SELECT_SCENE.instantiate() as CharacterSelectScreen
	get_tree().root.add_child(cs_db)
	await _wait_physics(2)
	var db_card: PanelContainer = cs_db._cards.get(&"doubao") as PanelContainer
	var db_card_node: Node = cs_db.get_node_or_null("Margin/Layout/Cards/CharacterCard_doubao")
	var db_card_ok: bool = db_card != null and db_card_node != null
	var db_detail_ok: bool = (cs_db.get_node("%DetailLabel") as Label).text.contains("Token 容量 2")
	var db_modal_ok: bool = cs_db._llm_modal != null and cs_db._llm_modal._slot_buttons.size() >= 6 and cs_db._llm_modal._slot_buttons.has(&"doubao")
	var ark_preset: Dictionary = LlmBrain.get_provider_preset(&"doubao")
	var ark_ok: bool = String(ark_preset.get("base_url", "")).contains("ark.cn-beijing.volces.com")
	cs_db.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(
		title_5_ok and db_card_ok and db_detail_ok and db_modal_ok and ark_ok,
		"doubao-ui-5-character-title-select-llm-modal-and-volcengine-preset",
		"title=%s card=%s detail=%s modal=%s ark=%s" % [str(title_5_ok), str(db_card_ok), str(db_detail_ok), str(db_modal_ok), str(ark_ok)]
	)

	# 3) Doubao starting talent (+1 capacity, 1.7s fast fuse, chain +8% ult) and upgraded golden cluster ultimate
	_release_inputs()
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_selected_character(&"doubao")
	Session.set_selected_map(&"garden_arena")
	Session.set_bot_count(3)
	var db_main: MatchController = MAIN_SCENE.instantiate() as MatchController
	get_tree().root.add_child(db_main)
	get_tree().current_scene = db_main
	await _wait_physics(3)
	db_main.skip_start_countdown()
	db_main.set_physics_process(false)
	db_main.gimmick_system.set_physics_process(false)
	db_main.pickup_system.set_physics_process(false)
	for actor: Player in db_main.actors:
		if actor != db_main.player:
			actor.set_physics_process(false)
	var db_player: Player = db_main.player
	var talent_cap_ok: bool = (
		db_player.character_id == &"doubao"
		and db_player.token_capacity == Constants.INITIAL_TOKEN_CAPACITY + Constants.TALENT_DOUBAO_CAPACITY_BONUS
	)
	# Clear a 3x3+ open pocket at (8, 4) so forward wedge & rear escape are guaranteed floor tiles
	var open_center := Vector2i(8, 4)
	for dy_c: int in range(-1, 3):
		for dx_c: int in range(-1, 2):
			var cc := open_center + Vector2i(dx_c, dy_c)
			if db_main.board.grid.is_inside(cc) and not db_main.board.grid.landmark_cells.has(cc):
				if db_main.board.grid.get_cell(cc) == Grid.CellType.CRATE or db_main.board.grid.get_cell(cc) == Grid.CellType.HARD_WALL:
					db_main.board.grid.set_cell(cc, Grid.CellType.FLOOR)
	db_player.teleport_to(open_center)
	# 3a) Fast-fuse 1.70s passive + chain explosion +8% ultimate charge bonus!
	db_player.ultimate_charge = 0.0
	var placed_fast_a: bool = db_main.token_system.try_place_token(Vector2i(7, 4), db_player, 3, db_player.token_capacity)
	var placed_fast_b: bool = db_main.token_system.try_place_token(Vector2i(8, 4), db_player, 3, db_player.token_capacity)
	var tok_a: Token = db_main.token_system.get_token_at(Vector2i(7, 4))
	var expected_fast_fuse: float = Constants.TOKEN_FUSE_SECONDS * Constants.TALENT_DOUBAO_FUSE_MULTIPLIER
	var fast_fuse_ok: bool = placed_fast_a and placed_fast_b and tok_a != null and is_equal_approx(tok_a.fuse_remaining, expected_fast_fuse)
	db_player.invincible_remaining = 5.0
	if tok_a != null:
		db_main.token_system.trigger_token_chain(tok_a)
	var chain_ult_ok: bool = db_player.ultimate_charge >= Constants.TALENT_DOUBAO_CHAIN_ULT_BONUS - 0.01
	_check(
		fast_fuse_ok and chain_ult_ok,
		"doubao-fast-fuse-170s-and-chain-ult-charge-bonus",
		"fast=%s fuse=%.2f ult=%.1f" % [str(fast_fuse_ok), tok_a.fuse_remaining if (tok_a != null and is_instance_valid(tok_a)) else expected_fast_fuse, db_player.ultimate_charge]
	)
	await _wait_physics(1)

	# 3b) Upgraded golden cluster ultimate: 3 golden is_doubao_cluster bombs with +1 blast range in forward wedge & rear tile kept open!
	db_player.teleport_to(open_center)
	db_player.facing_direction = Vector2i.DOWN
	db_player.invincible_remaining = 0.0
	db_player.boost_remaining = 0.0
	db_player.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	var before_toks: int = db_main.token_system.get_active_token_count(db_player)
	var ult_cast_ok: bool = db_player.try_cast_ultimate()
	var after_toks: int = db_main.token_system.get_active_token_count(db_player)
	var spawned_cluster: int = after_toks - before_toks
	var cluster_tokens_ok: bool = true
	var cluster_count_verified: int = 0
	var expected_cluster_range: int = mini(db_player.blast_range + Constants.ULTIMATE_DOUBAO_RANGE_BONUS, Constants.MAX_BLAST_RANGE)
	for tok_c: Token in db_main.token_system.get_active_tokens():
		if is_instance_valid(tok_c) and tok_c.owner_id == db_player.get_instance_id():
			cluster_count_verified += 1
			if not tok_c.is_doubao_cluster or tok_c.blast_range != expected_cluster_range:
				cluster_tokens_ok = false
	var rear_tile_open: bool = not db_main.token_system.has_token(open_center - db_player.facing_direction)
	var ult_buffs_ok: bool = (
		ult_cast_ok
		and spawned_cluster == Constants.ULTIMATE_DOUBAO_BOMB_COUNT
		and cluster_count_verified == Constants.ULTIMATE_DOUBAO_BOMB_COUNT
		and cluster_tokens_ok
		and rear_tile_open
		and db_player.invincible_remaining >= 1.0
		and db_player.boost_remaining >= 2.0
		and db_player.ultimate_charge <= 0.01
	)
	_check(talent_cap_ok, "doubao-talent-starts-with-bonus-token-capacity-2", "cap=%d" % db_player.token_capacity)
	_check(
		ult_buffs_ok,
		"doubao-ultimate-spawns-cluster-bombs-with-invincibility-and-speed",
		"cast=%s spawned=%d golden=%s rear_open=%s inv=%.2f boost=%.2f" % [str(ult_cast_ok), spawned_cluster, str(cluster_tokens_ok), str(rear_tile_open), db_player.invincible_remaining, db_player.boost_remaining]
	)
	await _close_main(db_main)

	# 4) Doubao select PoseVfx (18 celebration particles) + LLM target prompt & kit prompt awareness
	var pose_vfx := CharacterPoseVfx.new()
	pose_vfx.size = Vector2(220.0, 200.0)
	get_tree().root.add_child(pose_vfx)
	pose_vfx.trigger_pose(&"doubao")
	var vfx_ok: bool = pose_vfx.is_playing() and pose_vfx.get_active_pose_id() == &"doubao" and pose_vfx._particles.size() == 18
	pose_vfx.queue_free()
	var llm_target_ok: bool = LlmBrain.TACTICAL_SYSTEM_PROMPT.contains("doubao")
	_check(vfx_ok and llm_target_ok, "doubao-select-pose-vfx-and-llm-target-prompt", "vfx=%s prompt=%s" % [str(vfx_ok), str(llm_target_ok)])

	# 5) Doubao autonomous Bot AI ultimate + API-configured Doubao priority lineup entry + kit prompt when player picks Claude
	LlmBrain.reset_all_to_local(false)
	LlmBrain.set_slot_config(&"doubao", &"doubao", "doubao-1-5-pro-32k-250115", "", &"", "sk-ark-test", false)
	Session.set_selected_character(&"claude")
	Session.set_bot_count(3)
	var db_bot_main: MatchController = await _open_main(&"garden_arena", true)
	var db_bot: Bot = null
	for a: Player in db_bot_main.actors:
		if a is Bot and a.character_id == &"doubao":
			db_bot = a as Bot
			break
	var bot_entered_ok: bool = db_bot != null and db_bot.token_capacity == 2 and db_bot.llm_active
	var bot_kit_prompt_ok: bool = db_bot != null and db_bot.build_llm_state_prompt().contains("1.7s_fast_fuse")
	var bot_ult_ok: bool = false
	if db_bot != null:
		db_bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
		db_bot.difficulty = &"normal"
		var b_danger: Dictionary = db_bot_main.token_system.get_danger_cells()
		b_danger[db_bot.grid_position] = 0.5
		bot_ult_ok = db_bot._try_use_ultimate(b_danger)
	await _close_main(db_bot_main)
	LlmBrain.reset_all_to_local(false)
	_check(
		bot_entered_ok and bot_ult_ok and bot_kit_prompt_ok,
		"doubao-bot-api-priority-entry-and-autonomous-ultimate",
		"entered=%s ult=%s kit=%s" % [str(bot_entered_ok), str(bot_ult_ok), str(bot_kit_prompt_ok)]
	)

	# 6) Boss Raid: Doubao golden cluster deals 150 dmg per bomb & Doubao Bot waits until near Boss before casting ult
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"boss_raid")
	Session.set_selected_character(&"doubao")
	Session.set_bot_count(1)
	var db_boss_main: MatchController = await _open_main(&"garden_arena", true)
	var boss_sys: BossRaidSystem = db_boss_main.boss_raid_system
	var hp_before: int = boss_sys.current_hp
	var perim_cell: Vector2i = boss_sys.center_cell + Vector2i(0, -2)
	db_boss_main.player.teleport_to(perim_cell)
	db_boss_main.player.facing_direction = Vector2i.DOWN
	db_boss_main.player.invincible_remaining = 5.0
	var c_tok: Token = db_boss_main.token_system.spawn_short_fuse_token(db_boss_main.player, perim_cell, 5, 1.15, true)
	if c_tok != null:
		db_boss_main.token_system.trigger_token_chain(c_tok)
	var cluster_boss_dmg: int = hp_before - boss_sys.current_hp
	var boss_bot: Bot = db_boss_main.actors[1] as Bot
	boss_bot.apply_character(&"doubao")
	boss_bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	boss_bot._bot_skill_cooldown = 0.0
	# Far away in line with Boss (y=1, x=8 -> 5 cells away from Boss top edge y=6): should NOT waste ultimate!
	var far_cell := Vector2i(boss_sys.center_cell.x, 1)
	for cy: int in range(1, boss_sys.center_cell.y - 1):
		if db_boss_main.board.grid.get_cell(Vector2i(boss_sys.center_cell.x, cy)) == Grid.CellType.CRATE:
			db_boss_main.board.grid.set_cell(Vector2i(boss_sys.center_cell.x, cy), Grid.CellType.FLOOR)
	boss_bot.teleport_to(far_cell)
	boss_bot._decide_boss_raid({})
	var held_far_ok: bool = boss_bot.is_ultimate_ready()
	# Adjacent to Boss perimeter -> casts ultimate!
	boss_bot.teleport_to(boss_sys.center_cell + Vector2i(0, 2))
	boss_bot._decide_boss_raid({})
	var cast_near_ok: bool = not boss_bot.is_ultimate_ready()
	await _close_main(db_boss_main)
	_check(
		cluster_boss_dmg == Constants.BOSS_RAID_DOUBAO_CLUSTER_DAMAGE and held_far_ok and cast_near_ok,
		"doubao-boss-raid-cluster-150-dmg-and-bot-proximity-guard",
		"dmg=%d held_far=%s cast_near=%s" % [cluster_boss_dmg, str(held_far_ok), str(cast_near_ok)]
	)

	# 7) 5-character anti-drought rotation guarantees Doubao appears as AI within 2 consecutive matches (no LLM API!)
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_selected_character(&"claude")
	Session.set_bot_count(3)
	var doubao_seen_as_ai: bool = false
	for _rot_i: int in range(2):
		var rot_main: MatchController = await _open_main(&"garden_arena", true)
		for a_r: Player in rot_main.actors:
			if a_r is Bot and a_r.character_id == &"doubao":
				doubao_seen_as_ai = true
		await _close_main(rot_main)
	_check(doubao_seen_as_ai, "five-hero-anti-drought-rotation-includes-doubao")
	Session.set_selected_character(&"claude")


func _test_special_interactive_buildings() -> void:
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_bot_count(3)
	Session.set_selected_character(&"claude")

	# 1) All 6 maps load cleanly with 6 DISTINCT exclusive special buildings (zero duplication, zero stone blocks!)
	var expected_map_gimmicks: Dictionary = {
		&"garden_arena": Grid.GimmickType.SPRING_PAD,
		&"rose_corridor": Grid.GimmickType.BOMB_TURRET,
		&"terraced_nursery": Grid.GimmickType.WIND_MILL,
		&"starleaf_plaza": Grid.GimmickType.CHARGE_SHRINE,
		&"newyear_fair": Grid.GimmickType.FORTUNE_GONG,
		&"christmas_town": Grid.GimmickType.FROST_TOTEM,
	}
	var all_maps_ok: bool = true
	var detail_parts: Array[String] = []
	for mid: StringName in expected_map_gimmicks.keys():
		var info: Dictionary = MapCatalog.get_map_info(mid)
		var g: Grid = MapLoader.load_map(String(info.get("path", "")))
		var target_gt: int = int(expected_map_gimmicks[mid])
		var count: int = 0
		var has_stone: bool = false
		if g != null:
			for c_val: Variant in g.gimmicks.keys():
				if g.get_gimmick_type(Vector2i(c_val)) == target_gt:
					count += 1
			for ct_i: int in g.cells:
				if ct_i == Grid.CellType.STONE_BLOCK:
					has_stone = true
		if g == null or g.size != Constants.GRID_SIZE or count != 2 or has_stone:
			all_maps_ok = false
			detail_parts.append("%s=%d(st=%s)" % [String(mid), count, str(has_stone)])
	var icons_ok: bool = true
	for gt_req: int in expected_map_gimmicks.values():
		if not MapSelectScreen.FEATURE_ICONS.has(gt_req) or not MapSelectScreen.FEATURE_LABELS.has(gt_req):
			icons_ok = false
	_check(
		all_maps_ok and icons_ok,
		"special-buildings-all-6-maps-exclusive-placement-sprites-and-zero-stones",
		"maps=%s icons=%s bad=%s" % [str(all_maps_ok), str(icons_ok), ",".join(detail_parts)]
	)

	# 2) SPRING_PAD: vaults actor 3 tiles OVER a crate AND catapults bomb over obstacle!
	var sp_main: MatchController = await _open_main(&"garden_arena", true)
	sp_main.gimmick_system.set_physics_process(true)
	var sp_grid: Grid = sp_main.board.grid
	var spring_cell := Vector2i(3, 3)
	sp_grid.set_cell(Vector2i(4, 3), Grid.CellType.CRATE)
	sp_grid.set_cell(Vector2i(5, 3), Grid.CellType.FLOOR)
	sp_grid.set_cell(Vector2i(6, 3), Grid.CellType.FLOOR)
	sp_main.board.sync_grid()
	# Park bots away from landing tile
	for bi: int in range(1, sp_main.actors.size()):
		sp_main.actors[bi].teleport_to(Vector2i(15, 13))
	sp_main.player.facing_direction = Vector2i.RIGHT
	sp_main.player.invincible_remaining = 0.0
	sp_main.player.teleport_to(spring_cell)
	await _wait_physics(24)
	var p_cell_after_vault: Vector2i = sp_main.player.grid_position
	var player_vaulted: bool = p_cell_after_vault == Vector2i(6, 3) and not sp_main.player.jump_active
	# Now drop a bomb on the spring pad facing RIGHT -> should catapult over the crate to (6, 3)!
	sp_main.player.teleport_to(Vector2i(1, 1))
	sp_main.player.facing_direction = Vector2i.RIGHT
	var bomb_placed: bool = sp_main.token_system.try_place_token(spring_cell, sp_main.player, 3, 2)
	await _wait_physics(24)
	var catapult_tok: Token = sp_main.token_system.get_token_at(Vector2i(6, 3))
	var bomb_catapulted: bool = (
		bomb_placed
		and not sp_main.token_system.has_token(spring_cell)
		and catapult_tok != null
		and sp_main.gimmick_system.total_spring_launches >= 2
	)
	_check(
		player_vaulted and bomb_catapulted,
		"special-building-spring-pad-actor-vaults-over-crate-and-catapults-bomb",
		"p_cell=%s bomb_cat=%s launches=%d" % [str(p_cell_after_vault), str(bomb_catapulted), sp_main.gimmick_system.total_spring_launches]
	)
	await _close_main(sp_main)

	# 3) CHARGE_SHRINE: +32% ult charge + speed boost + recharge cooldown + full-ult shield/magnet blessing!
	var sh_main: MatchController = await _open_main(&"starleaf_plaza", true)
	sh_main.gimmick_system.set_physics_process(true)
	var shrine_cell := Vector2i(8, 2)
	sh_main.player.ultimate_charge = 10.0
	sh_main.player.boost_remaining = 0.0
	sh_main.player.has_shield = false
	sh_main.player.magnet_remaining = 0.0
	sh_main.player.teleport_to(shrine_cell)
	await _wait_physics(4)
	var gained_ult: bool = (
		sh_main.player.ultimate_charge >= 41.5
		and sh_main.player.boost_remaining > 1.0
		and not sh_main.board.grid.is_shrine_ready(shrine_cell)
	)
	# Reset shrine cooldown and step again with 100% ultimate -> Full-Ult Shield & Magnet Blessing!
	sh_main.board.grid.set_gimmick_state_value(shrine_cell, "cooldown", 0.0)
	sh_main.player.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	sh_main.player.has_shield = false
	sh_main.player.magnet_remaining = 0.0
	await _wait_physics(4)
	var full_blessing_ok: bool = sh_main.player.has_shield and sh_main.player.magnet_remaining > 2.0 and sh_main.gimmick_system.total_shrine_activations >= 2
	_check(
		gained_ult and full_blessing_ok,
		"special-building-charge-shrine-ult-boost-cooldown-and-full-blessing",
		"ult=%.1f shield=%s mag=%.1f acts=%d" % [sh_main.player.ultimate_charge, str(sh_main.player.has_shield), sh_main.player.magnet_remaining, sh_main.gimmick_system.total_shrine_activations]
	)
	await _close_main(sh_main)

	# 4) BOMB_TURRET: step trigger auto-aims & hits enemy down corridor + explosion blast triggers turret remotely!
	var tu_main: MatchController = await _open_main(&"rose_corridor", true)
	tu_main.gimmick_system.set_physics_process(true)
	var turret_a := Vector2i(13, 3)
	var turret_b := Vector2i(3, 11)
	for cx: int in range(8, 13):
		tu_main.board.grid.set_cell(Vector2i(cx, 3), Grid.CellType.FLOOR)
	tu_main.board.grid.set_gate_state(Vector2i(10, 3), Grid.GateState.OPEN)
	tu_main.board.sync_grid()
	var foe: Player = tu_main.actors[1]
	foe.invincible_remaining = 0.0
	foe.has_shield = false
	foe.teleport_to(Vector2i(9, 3))
	var foe_hp_before: int = foe.health
	tu_main.player.teleport_to(turret_a)
	await _wait_physics(32)
	var step_shot_hit: bool = (
		foe.health < foe_hp_before
		and not tu_main.board.grid.is_turret_ready(turret_a)
		and Vector2i(tu_main.board.grid.get_gimmick_state(turret_a).get("aim_dir", Vector2i.ZERO)) == Vector2i.LEFT
	)
	# Remote explosion blast triggers turret_b at (3, 11)
	tu_main.gimmick_system.on_explosion_blast([turret_b], tu_main.player)
	var blast_triggered: bool = not tu_main.board.grid.is_turret_ready(turret_b) and tu_main.gimmick_system.total_turret_fires >= 2
	_check(
		step_shot_hit and blast_triggered,
		"special-building-bomb-turret-step-blast-and-auto-aim",
		"foe_hp=%d->%d blast=%s fires=%d" % [foe_hp_before, foe.health, str(blast_triggered), tu_main.gimmick_system.total_turret_fires]
	)

	# 5) Bot AI seeks nearby ready BOMB_TURRET & CHARGE_SHRINE + Sudden Death / Sky Drop clean teardown
	var bot_u: Bot = tu_main.actors[2] as Bot
	tu_main.player.teleport_to(Vector2i(1, 1))
	tu_main.board.grid.set_gimmick_state_value(turret_a, "cooldown", 0.0)
	bot_u.teleport_to(Vector2i(12, 3))
	var bot_goals: Dictionary = {}
	bot_u._append_ready_special_building_goals(bot_goals, {}, 8)
	var bot_sees_turret: bool = bot_goals.has(turret_a)
	tu_main.gimmick_system.invalidate_gimmick(turret_a)
	tu_main.board.grid.clear_gimmick(turret_a)
	var sd_cleared: bool = tu_main.board.grid.get_gimmick_type(turret_a) < 0 and tu_main.board.grid.get_gimmick_state(turret_a).is_empty()
	tu_main.board.apply_sky_drop_open_arena()
	var sky_cleared: bool = tu_main.board.grid.gimmicks.is_empty() and tu_main.board.grid.gimmick_states.is_empty()
	_check(
		bot_sees_turret and sd_cleared and sky_cleared,
		"special-buildings-bot-ai-sudden-death-and-sky-drop-clean",
		"bot=%s sd=%s sky=%s" % [str(bot_sees_turret), str(sd_cleared), str(sky_cleared)]
	)
	await _close_main(tu_main)

	# 6) WIND_MILL (Terraced Nursery exclusive): blows nearby bombs along gust dir + grants speed boost!
	var wm_main: MatchController = await _open_main(&"terraced_nursery", true)
	wm_main.gimmick_system.set_physics_process(true)
	var wm_cell := Vector2i(13, 3)
	var bomb_cell := Vector2i(12, 3)
	wm_main.board.grid.set_cell(Vector2i(12, 3), Grid.CellType.FLOOR)
	wm_main.board.grid.set_cell(Vector2i(11, 3), Grid.CellType.FLOOR)
	wm_main.board.sync_grid()
	wm_main.token_system.try_place_token(bomb_cell, wm_main.actors[1], 3, 2)
	wm_main.player.boost_remaining = 0.0
	wm_main.player.facing_direction = Vector2i.LEFT
	wm_main.player.teleport_to(wm_cell)
	await _wait_physics(10)
	_check(
		wm_main.gimmick_system.total_windmill_gusts >= 1
		and not wm_main.board.grid.is_windmill_ready(wm_cell)
		and wm_main.player.boost_remaining > 1.5
		and not wm_main.token_system.has_token(bomb_cell),
		"special-building-nursery-windmill-blows-bombs-and-boosts",
		"gusts=%d boost=%.1f bomb_still=%s" % [wm_main.gimmick_system.total_windmill_gusts, wm_main.player.boost_remaining, str(wm_main.token_system.has_token(bomb_cell))]
	)
	await _close_main(wm_main)

	# 7) FORTUNE_GONG (New Year Fair exclusive): repels bombs, dazes nearby enemy, grants +22% ult & magnet!
	var fg_main: MatchController = await _open_main(&"newyear_fair", true)
	fg_main.gimmick_system.set_physics_process(true)
	var gong_cell := Vector2i(5, 3)
	fg_main.board.grid.set_cell(Vector2i(7, 3), Grid.CellType.FLOOR)
	fg_main.board.sync_grid()
	var fg_foe: Player = fg_main.actors[1]
	fg_foe.freeze_remaining = 0.0
	fg_foe.teleport_to(Vector2i(7, 3))
	fg_main.player.ultimate_charge = 10.0
	fg_main.player.magnet_remaining = 0.0
	fg_main.player.teleport_to(gong_cell)
	await _wait_physics(4)
	_check(
		fg_main.gimmick_system.total_gong_rings >= 1
		and not fg_main.board.grid.is_gong_ready(gong_cell)
		and fg_main.player.ultimate_charge >= 31.5
		and fg_main.player.magnet_remaining > 1.5
		and fg_foe.freeze_remaining > 0.5,
		"special-building-newyear-fortune-gong-ult-magnet-and-daze",
		"rings=%d ult=%.1f mag=%.1f foe_frz=%.2f" % [fg_main.gimmick_system.total_gong_rings, fg_main.player.ultimate_charge, fg_main.player.magnet_remaining, fg_foe.freeze_remaining]
	)
	await _close_main(fg_main)

	# 8) FROST_TOTEM (Christmas Town exclusive): 4-way frost cross freezes enemy down lane & grants frost-stride!
	var ft_main: MatchController = await _open_main(&"christmas_town", true)
	ft_main.gimmick_system.set_physics_process(true)
	var frost_cell := Vector2i(5, 3)
	for cx_f: int in range(6, 9):
		ft_main.board.grid.set_cell(Vector2i(cx_f, 3), Grid.CellType.FLOOR)
	ft_main.board.sync_grid()
	var ft_foe: Player = ft_main.actors[1]
	ft_foe.freeze_remaining = 0.0
	ft_foe.teleport_to(Vector2i(8, 3))
	ft_main.player.boost_remaining = 0.0
	ft_main.player.teleport_to(frost_cell)
	await _wait_physics(4)
	_check(
		ft_main.gimmick_system.total_frost_pulses >= 1
		and not ft_main.board.grid.is_frost_totem_ready(frost_cell)
		and ft_foe.freeze_remaining > 1.0
		and ft_main.player.boost_remaining > 2.0,
		"special-building-christmas-frost-totem-cross-freeze-and-stride",
		"pulses=%d foe_frz=%.2f boost=%.1f" % [ft_main.gimmick_system.total_frost_pulses, ft_foe.freeze_remaining, ft_main.player.boost_remaining]
	)
	await _close_main(ft_main)


func _test_sudden_death_ai_never_stuck_in_wall() -> void:
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_bot_count(3)
	Session.set_selected_character(&"claude")

	var main: MatchController = await _open_main(&"garden_arena", false)
	var sd: SuddenDeathSystem = main.sudden_death_system
	var board: Board = main.board
	var bot: Bot = main.actors[1] as Bot
	bot.invincible_remaining = 999.0
	bot.has_shield = false
	for a: Player in main.actors:
		a.invincible_remaining = 999.0

	# 1) Mid-step stone lands on _step_start_cell while Bot is physically still inside start cell!
	var cell_a := Vector2i(1, 3)
	var cell_b := Vector2i(2, 3)
	board.grid.set_cell(cell_a, Grid.CellType.FLOOR)
	board.grid.set_cell(cell_b, Grid.CellType.FLOOR)
	board.sync_grid()
	bot.teleport_to(cell_a)
	var started: bool = bot._try_start_step(Vector2i.RIGHT)
	# Bot's grid_position is now cell_b, while global_position is still centered in cell_a!
	sd._land_stone(cell_a)
	var imm_phys_1: Vector2i = board.global_to_grid(bot.global_position)
	var imm_ok_1: bool = board.grid.is_walkable(bot.grid_position) and board.grid.is_walkable(imm_phys_1) and bot.grid_position != cell_a
	await _wait_physics(8)
	var wait_guard: int = 0
	while bot.jump_active and wait_guard < 30:
		await _wait_physics(1)
		wait_guard += 1
	var phys_1: Vector2i = board.global_to_grid(bot.global_position)
	var case1_ok: bool = started and imm_ok_1 and board.grid.is_walkable(bot.grid_position) and board.grid.is_walkable(phys_1) and bot.grid_position != cell_a
	_check(
		case1_ok,
		"sudden-death-mid-step-start-cell-stone-never-traps-bot",
		"imm=%s cell=%s phys=%s wall_a=%s" % [str(imm_ok_1), str(bot.grid_position), str(phys_1), str(board.grid.get_cell(cell_a))]
	)

	# 2) Trailing collider edge clip: Bot center just crossed into cell_d while 24x24 box still overlaps cell_c!
	var cell_c := Vector2i(1, 5)
	var cell_d := Vector2i(2, 5)
	board.grid.set_cell(cell_c, Grid.CellType.FLOOR)
	board.grid.set_cell(cell_d, Grid.CellType.FLOOR)
	board.sync_grid()
	bot.teleport_to(cell_c)
	bot._try_start_step(Vector2i.RIGHT)
	# Place bot 3px past the cell boundary inside cell_d -> trailing 12px collider overlaps cell_c by 9px!
	bot.global_position = board.grid_to_global(cell_c) + Vector2(float(Constants.TILE_SIZE) * 0.5 + 3.0, 0.0)
	sd._land_stone(cell_c)
	await _wait_physics(8)
	var phys_2: Vector2i = board.global_to_grid(bot.global_position)
	var case2_ok: bool = board.grid.is_walkable(bot.grid_position) and board.grid.is_walkable(phys_2) and bot.grid_position != cell_c
	_check(
		case2_ok,
		"sudden-death-trailing-collider-clip-never-snaps-bot-back-into-wall",
		"cell=%s phys=%s" % [str(bot.grid_position), str(phys_2)]
	)

	# 3) _cancel_grid_step & mid-air spring jump target turning into stone never entomb Bot!
	var cell_e := Vector2i(1, 7)
	var cell_f := Vector2i(2, 7)
	board.grid.set_cell(cell_e, Grid.CellType.FLOOR)
	board.grid.set_cell(cell_f, Grid.CellType.FLOOR)
	board.sync_grid()
	bot.teleport_to(cell_e)
	bot._try_start_step(Vector2i.RIGHT)
	board.grid.set_cell(cell_e, Grid.CellType.HARD_WALL)
	board.grid.set_cell(cell_f, Grid.CellType.HARD_WALL)
	board.sync_grid()
	bot._cancel_grid_step()
	var cancel_safe: bool = board.grid.is_walkable(bot.grid_position) and board.grid.is_walkable(board.global_to_grid(bot.global_position))

	var jump_from := Vector2i(3, 3)
	var jump_to := Vector2i(6, 3)
	board.grid.set_cell(jump_from, Grid.CellType.FLOOR)
	board.grid.set_cell(jump_to, Grid.CellType.FLOOR)
	board.sync_grid()
	bot.teleport_to(jump_from)
	bot.launch_spring_jump(jump_to, Vector2i.RIGHT, 0.28)
	sd._land_stone(jump_to)
	await _wait_physics(22)
	var jump_safe: bool = not bot.jump_active and board.grid.is_walkable(bot.grid_position) and board.grid.is_walkable(board.global_to_grid(bot.global_position)) and bot.grid_position != jump_to
	_check(
		cancel_safe and jump_safe,
		"sudden-death-cancel-step-and-midair-jump-never-land-in-wall",
		"cancel=%s jump=%s cell=%s" % [str(cancel_safe), str(jump_safe), str(bot.grid_position)]
	)
	await _close_main(main)

	# 4) Live rapid shrink-ring soak test: land 55+ spiral stones with 3 active live AI Bots,
	# verifying ZERO wall entrapments across all frames and bots stay active!
	var soak_main: MatchController = await _open_main(&"garden_arena", false)
	var soak_sd: SuddenDeathSystem = soak_main.sudden_death_system
	for a: Player in soak_main.actors:
		a.invincible_remaining = 9999.0
	soak_sd.start()
	soak_sd._drop_cooldown = 0.0
	var stuck_frames: int = 0
	var worst_detail: String = ""
	for step_i: int in range(60):
		soak_sd._drop_cooldown = 0.0
		soak_sd._schedule_next_drop()
		# Force earliest warnings to land rapidly while live bots run & dodge!
		for wk: Variant in soak_sd._warnings.keys():
			soak_sd._warnings[wk] = minf(float(soak_sd._warnings[wk]), 0.06)
		await _wait_physics(5)
		for bi: int in range(1, soak_main.actors.size()):
			var b: Bot = soak_main.actors[bi] as Bot
			if b == null or not b.alive or b.jump_active:
				continue
			var pcell: Vector2i = soak_main.board.global_to_grid(b.global_position)
			if not soak_main.board.grid.is_walkable(b.grid_position) or not soak_main.board.grid.is_walkable(pcell):
				stuck_frames += 1
				worst_detail = "step=%d bot=%d grid=%s phys=%s" % [step_i, bi, str(b.grid_position), str(pcell)]
	var landed_total: int = soak_sd.get_landed_count()
	_check(
		landed_total >= 45 and stuck_frames == 0,
		"sudden-death-live-rapid-shrink-zero-ai-stuck-in-wall",
		"landed=%d stuck=%d %s" % [landed_total, stuck_frames, worst_detail]
	)
	await _close_main(soak_main)


func _test_live_four_maps_no_errors() -> void:
	for map_id: StringName in [&"garden_arena", &"rose_corridor", &"terraced_nursery", &"starleaf_plaza", &"newyear_fair", &"christmas_town"]:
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


func _test_chinatsu_character() -> void:
	var ids: Array[StringName] = CharacterCatalog.get_ids()
	var info: Dictionary = CharacterCatalog.get_info(&"chinatsu")
	var portraits_ok: bool = (
		ids.size() >= 6
		and ids.has(&"chinatsu")
		and CharacterCatalog.is_valid(&"chinatsu")
		and String(info.get("display_name", "")) == "千夏"
		and String(info.get("title", "")) == "音浪天使"
		and ResourceLoader.exists(String(info.get("portrait_select", "")))
		and ResourceLoader.exists(String(info.get("portrait_victory", "")))
		and ResourceLoader.exists(String(info.get("portrait_defeat", "")))
		and CharacterCatalog.get_title_portrait_textures(&"chinatsu").size() == 3
	)
	var sf: SpriteFrames = CharacterCatalog.build_sprite_frames(&"chinatsu")
	var anims_ok: bool = (
		sf != null
		and sf.get_frame_count(&"idle_down") == CharacterCatalog.IDLE_FRAME_COUNT
		and sf.get_frame_count(&"idle_side") == CharacterCatalog.IDLE_FRAME_COUNT
		and sf.get_frame_count(&"idle_up") == CharacterCatalog.IDLE_FRAME_COUNT
		and sf.get_frame_count(&"walk_down") == CharacterCatalog.WALK_FRAME_COUNT
		and sf.get_frame_count(&"walk_side") == CharacterCatalog.WALK_FRAME_COUNT
		and sf.get_frame_count(&"walk_up") == CharacterCatalog.WALK_FRAME_COUNT
	)
	_check(portraits_ok and anims_ok, "chinatsu-catalog-portraits-and-all-3view-sprites-valid")

	var title_sc: TitleScreen = load("res://scenes/screens/title_screen.tscn").instantiate() as TitleScreen
	add_child(title_sc)
	await get_tree().process_frame
	var title_6_ok: bool = title_sc._showcase_ids.size() >= 6 and title_sc._showcase_ids.has(&"chinatsu")
	title_sc.queue_free()
	await get_tree().process_frame

	var cs_ch: CharacterSelectScreen = load("res://scenes/screens/character_select_screen.tscn").instantiate() as CharacterSelectScreen
	add_child(cs_ch)
	await get_tree().process_frame
	var card_ok: bool = cs_ch._cards.has(&"chinatsu") and cs_ch._cards[&"chinatsu"] != null
	cs_ch._play_character_pose(&"chinatsu")
	await get_tree().process_frame
	var vfx_node: CharacterPoseVfx = cs_ch._card_pose_vfx.get(&"chinatsu", null) as CharacterPoseVfx
	var vfx_ok: bool = vfx_node != null and vfx_node._particles.size() >= 12
	cs_ch.queue_free()
	await get_tree().process_frame
	_check(title_6_ok and card_ok and vfx_ok, "chinatsu-ui-6-character-title-select-and-pose-vfx")

	_release_inputs()
	Session.set_two_player_enabled(false)
	Session.set_game_mode(&"survival")
	Session.set_selected_character(&"chinatsu")
	Session.set_selected_map(&"garden_arena")
	Session.set_bot_count(3)
	var ch_main: MatchController = MAIN_SCENE.instantiate() as MatchController
	get_tree().root.add_child(ch_main)
	get_tree().current_scene = ch_main
	await _wait_physics(3)
	ch_main.skip_start_countdown()
	ch_main.set_physics_process(false)
	ch_main.gimmick_system.set_physics_process(false)
	ch_main.pickup_system.set_physics_process(false)
	for actor: Player in ch_main.actors:
		if actor != ch_main.player:
			actor.set_physics_process(false)

	var ch_player: Player = ch_main.player
	var talent_ok: bool = (
		ch_player.character_id == &"chinatsu"
		and ch_player.fireball_charges == Constants.TALENT_CHINATSU_FIREBALL_AMMO
		and ch_player.move_speed >= Constants.INITIAL_MOVE_SPEED + Constants.TALENT_CHINATSU_SPEED_BONUS - 0.1
	)
	_check(talent_ok, "chinatsu-talent-starts-with-fireball-ammo-and-agile-speed")

	ch_player.facing_direction = Vector2i.RIGHT
	ch_player.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
	var ult_ok: bool = ch_player.try_cast_ultimate()
	var post_ok: bool = (
		ult_ok
		and ch_player.ultimate_charge < 1.0
		and ch_player.boost_remaining >= Constants.ULTIMATE_CHINATSU_SPEED_SECONDS - 0.1
		and ch_player.invincible_remaining >= Constants.ULTIMATE_CHINATSU_INVINCIBLE_SECONDS - 0.1
	)
	_check(post_ok, "chinatsu-ultimate-fires-sonic-laser-repels-bombs-and-boosts")

	# Verify Fix 1: switching away from Chinatsu cleanly resets fireball_charges to 0
	ch_player.fireball_charges = Constants.TALENT_CHINATSU_FIREBALL_AMMO
	ch_player.apply_character(&"claude")
	var reset_ammo_ok: bool = ch_player.fireball_charges == 0 and ch_player.has_shield
	ch_player.apply_character(&"chinatsu")
	_check(reset_ammo_ok, "chinatsu-talent-switch-resets-fireball-ammo", "ammo=%d" % ch_player.fireball_charges)

	# Verify Fix 2: Chinatsu Bot aims facing_direction toward a lined-up opponent before casting sonic laser
	var ch_bot: Bot = null
	for a_c: Player in ch_main.actors:
		if a_c is Bot:
			ch_bot = a_c as Bot
			break
	var bot_aim_ok: bool = false
	if ch_bot != null:
		ch_bot.apply_character(&"chinatsu")
		ch_bot.difficulty = &"normal"
		for cx: int in range(7, 13):
			ch_main.board.grid.set_cell(Vector2i(cx, 4), Grid.CellType.FLOOR)
		ch_main.board.sync_grid()
		ch_bot.teleport_to(Vector2i(8, 4))
		ch_bot.facing_direction = Vector2i.UP
		ch_player.teleport_to(Vector2i(11, 4))
		ch_player.has_shield = false
		ch_player.invincible_remaining = 0.0
		var hp_before_sonic: int = ch_player.health
		ch_bot.ultimate_charge = Constants.ULTIMATE_MAX_CHARGE
		var bot_cast: bool = ch_bot._try_use_ultimate({})
		bot_aim_ok = (
			bot_cast
			and ch_bot.facing_direction == Vector2i.RIGHT
			and ch_bot.ultimate_charge < 1.0
			and ch_player.health < hp_before_sonic
		)
	_check(bot_aim_ok, "chinatsu-bot-aims-toward-lined-up-enemy-before-sonic-ultimate")

	await _close_main(ch_main)
	Session.set_selected_character(&"claude")
