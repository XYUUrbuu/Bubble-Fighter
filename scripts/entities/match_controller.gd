class_name MatchController extends Control

@onready var board: Board = $Board
@onready var player: Player = $Player
@onready var bot_gpt: Bot = $BotGPT
@onready var bot_grok: Bot = $BotGrok
@onready var bot_deepseek: Bot = $BotDeepSeek
@onready var token_system: TokenSystem = $TokenSystem
@onready var gimmick_system: GimmickSystem = $GimmickSystem
@onready var pickup_system: PickupSystem = $PickupSystem
@onready var match_hud: MatchHud = $MatchHud

const FALLBACK_CHARACTER_ID: StringName = &"claude"
const MAP_SELECT_SCENE: String = "res://scenes/screens/map_select_screen.tscn"
const TITLE_SCENE: String = "res://scenes/screens/title_screen.tscn"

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
var _final_30_audio_started: bool = false
var _last_countdown_step: int = -1
var _returning: bool = false
var _camera: Camera2D = null
var _shake_remaining: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0
var _shake_rng := RandomNumberGenerator.new()


func _ready() -> void:
	_apply_lineup()
	token_system.setup(board)
	player.setup(board, token_system)
	bot_gpt.setup(board, token_system)
	bot_grok.setup(board, token_system)
	bot_deepseek.setup(board, token_system)
	actors.assign([player, bot_gpt, bot_grok, bot_deepseek])
	token_system.set_actors(actors)
	gimmick_system.setup(board, token_system, actors)
	pickup_system.setup(board, player, actors, token_system)
	token_system.set_pickup_system(pickup_system)
	sudden_death_system = SuddenDeathSystem.new()
	sudden_death_system.name = "SuddenDeathSystem"
	add_child(sudden_death_system)
	sudden_death_system.setup(board, token_system, pickup_system, actors)
	sudden_death_system.stone_landed.connect(_on_sudden_death_stone_landed)
	token_system.set_extra_danger_provider(sudden_death_system.get_warning_cells)
	if board.grid == null or board.grid.spawn_points.size() < 4:
		push_error("MatchController requires at least four spawn points.")
	else:
		for index: int in range(actors.size()):
			actors[index].teleport_to(board.grid.spawn_points[index])
	bot_gpt.configure_ai(actors, pickup_system, 1001)
	bot_grok.configure_ai(actors, pickup_system, 1002)
	bot_deepseek.configure_ai(actors, pickup_system, 1003)
	bot_gpt.apply_difficulty(Session.bot_difficulty)
	bot_grok.apply_difficulty(Session.bot_difficulty)
	bot_deepseek.apply_difficulty(Session.bot_difficulty)
	match_hud.setup(player, actors)
	match_hud.set_map_info(board.map_info)
	for actor: Player in actors:
		actor.eliminated.connect(_on_actor_eliminated.bind(actor))
	player.damaged.connect(_on_player_damaged)
	token_system.laser_fired.connect(_on_laser_fired)
	if not Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.connect(_on_explosion_resolved)
	if not Events.floating_text_requested.is_connected(_on_floating_text_requested):
		Events.floating_text_requested.connect(_on_floating_text_requested)
	_setup_camera()
	match_hud.restart_requested.connect(_on_restart_requested)
	match_hud.return_to_maps_requested.connect(_on_return_to_maps_requested)
	match_hud.return_to_title_requested.connect(_on_return_to_title_requested)
	if time_limit_enabled:
		match_hud.set_remaining_time(_remaining_time)
	else:
		match_hud.set_elapsed_time(elapsed_time, false)
	Audio.play_music(&"match")
	_begin_start_countdown()


func _begin_start_countdown() -> void:
	countdown_active = true
	countdown_remaining = Constants.MATCH_START_COUNTDOWN_SECONDS
	_last_countdown_step = -1
	for actor: Player in actors:
		actor.controls_enabled = false
	token_system.set_physics_process(false)
	gimmick_system.set_physics_process(false)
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
	match_hud.hide_countdown()


func _apply_lineup() -> void:
	var selected_id: StringName = Session.selected_character_id
	if not CharacterCatalog.is_valid(selected_id):
		push_error("Session 角色无效：%s，回退 Claude。" % selected_id)
		selected_id = FALLBACK_CHARACTER_ID
	if not player.apply_character(selected_id):
		push_error("无法为玩家应用角色：%s" % selected_id)

	var bots: Array[Bot] = [bot_gpt, bot_grok, bot_deepseek]
	var remaining_ids: Array[StringName] = []
	for character_id: StringName in CharacterCatalog.get_ids():
		if character_id != selected_id:
			remaining_ids.append(character_id)
	if remaining_ids.size() < bots.size():
		push_error(
			"角色目录不足以组成四人阵容：需 %d 个机器人角色，仅有 %d 个。"
			% [bots.size(), remaining_ids.size()]
		)
	for index: int in range(mini(remaining_ids.size(), bots.size())):
		if not bots[index].apply_character(remaining_ids[index]):
			push_error("无法为机器人应用角色：%s" % remaining_ids[index])


func _process(delta: float) -> void:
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
	if Events.explosion_resolved.is_connected(_on_explosion_resolved):
		Events.explosion_resolved.disconnect(_on_explosion_resolved)
	if Events.floating_text_requested.is_connected(_on_floating_text_requested):
		Events.floating_text_requested.disconnect(_on_floating_text_requested)


func _on_floating_text_requested(world_position: Vector2, text: String, color: Color) -> void:
	var popup := FloatingText.new()
	add_child(popup)
	popup.setup(text, color, world_position)


func _setup_camera() -> void:
	_shake_rng.randomize()
	_camera = Camera2D.new()
	_camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	_camera.position = Vector2.ZERO
	_camera.enabled = true
	add_child(_camera)


func _trigger_shake(strength: float, duration: float) -> void:
	if match_over or _camera == null:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_remaining = maxf(_shake_remaining, duration)


func _on_explosion_resolved(_cells: Array[Vector2i]) -> void:
	_trigger_shake(2.5, 0.14)


func _on_player_damaged() -> void:
	_trigger_shake(5.0, 0.22)


func _on_laser_fired(_cells: Array[Vector2i]) -> void:
	_trigger_shake(3.5, 0.16)


func _on_sudden_death_stone_landed(_cell: Vector2i) -> void:
	_trigger_shake(2.2, 0.12)


func _physics_process(delta: float) -> void:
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
			Audio.play_sfx(&"round_start")
			match_hud.show_countdown_go()
		else:
			_update_countdown_display()
		return
	elapsed_time += delta
	if time_limit_enabled:
		_remaining_time = maxf(0.0, _remaining_time - delta)
		match_hud.set_remaining_time(_remaining_time)
		if not _final_30_audio_started and _remaining_time <= Constants.SUDDEN_DEATH_START_SECONDS:
			_start_sudden_death()
		if _remaining_time == 0.0:
			var player_is_last_survivor: bool = player.alive and _living_actor_count() == 1
			end_match(MatchHud.Result.VICTORY if player_is_last_survivor else MatchHud.Result.DRAW)
	else:
		if not _final_30_audio_started and elapsed_time >= Constants.SUDDEN_DEATH_ELAPSED_SECONDS:
			_start_sudden_death()
		match_hud.set_elapsed_time(elapsed_time, _final_30_audio_started)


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
	set_physics_process(false)
	match_hud.show_result(result)
	if result == MatchHud.Result.VICTORY:
		Audio.play_music(&"victory")
	else:
		Audio.play_music(&"draw")


func _on_actor_eliminated(_actor: Player) -> void:
	call_deferred("_evaluate_eliminations")


func _evaluate_eliminations() -> void:
	if match_over:
		return
	var living_count: int = _living_actor_count()
	if not player.alive:
		end_match(MatchHud.Result.DRAW if living_count == 0 else MatchHud.Result.DEFEAT)
	elif living_count == 1:
		end_match(MatchHud.Result.VICTORY)


func _living_actor_count() -> int:
	var count: int = 0
	for actor: Player in actors:
		if actor.alive:
			count += 1
	return count


func _on_restart_requested() -> void:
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