class_name MatchHud extends Control

signal restart_requested
signal return_to_maps_requested
signal return_to_title_requested

enum Result { VICTORY, DEFEAT, DRAW }

const FALLBACK_CHARACTER_ID: StringName = &"claude"

const HEART_FULL: Texture2D = preload("res://art/ui/ui_heart_full.png")
const HEART_EMPTY: Texture2D = preload("res://art/ui/ui_heart_empty.png")

@onready var time_value: Label = %TimeValue
@onready var health_value: Label = %HealthValue
@onready var capacity_value: Label = %CapacityValue
@onready var blast_range_value: Label = %BlastRangeValue
@onready var move_speed_value: Label = %MoveSpeedValue
@onready var arena_label: Label = $TopBar/Arena
@onready var mode_label: Label = $BottomBar/Mode
@onready var actor_cards: Array[Panel] = [
	$LeftPanel/PlayerCard,
	$LeftPanel/GptCard,
	$LeftPanel/GrokCard,
	$LeftPanel/DeepseekCard,
]
@onready var actor_statuses: Array[Label] = [
	$LeftPanel/PlayerCard/Status,
	$LeftPanel/GptCard/Status,
	$LeftPanel/GrokCard/Status,
	$LeftPanel/DeepseekCard/Status,
]
@onready var actor_names: Array[Label] = [
	$LeftPanel/PlayerCard/Name,
	$LeftPanel/GptCard/Name,
	$LeftPanel/GrokCard/Name,
	$LeftPanel/DeepseekCard/Name,
]
@onready var actor_portraits: Array[TextureRect] = [
	$LeftPanel/PlayerCard/Portrait,
	$LeftPanel/GptCard/Portrait,
	$LeftPanel/GrokCard/Portrait,
	$LeftPanel/DeepseekCard/Portrait,
]
@onready var profile_portrait: TextureRect = $RightPanel/ProfileCard/Portrait
@onready var profile_name: Label = $RightPanel/ProfileCard/Name
@onready var profile_role: Label = $RightPanel/ProfileCard/Role
@onready var right_footer: Label = $RightPanel/RightFooter
@onready var place_control_label: Label = $RightPanel/ControlsCard/PlaceControl
@onready var ai_labels: Array[Label] = [
	$LeftPanel/GptCard/AiLabel,
	$LeftPanel/GrokCard/AiLabel,
	$LeftPanel/DeepseekCard/AiLabel,
]
@onready var actor_hearts: Array = [
	[%PlayerHeart1, %PlayerHeart2, %PlayerHeart3],
	[
		$LeftPanel/GptCard/Heart1,
		$LeftPanel/GptCard/Heart2,
		$LeftPanel/GptCard/Heart3,
	],
	[
		$LeftPanel/GrokCard/Heart1,
		$LeftPanel/GrokCard/Heart2,
		$LeftPanel/GrokCard/Heart3,
	],
	[
		$LeftPanel/DeepseekCard/Heart1,
		$LeftPanel/DeepseekCard/Heart2,
		$LeftPanel/DeepseekCard/Heart3,
	],
]

var result_visible: bool = false
var pause_visible: bool = false

var _player: Player = null
var _actors: Array[Player] = []
var _result_layer: CanvasLayer = null
var _result_title: Label = null
var _result_message: Label = null
var _result_portrait: TextureRect = null
var _restart_button: Button = null
var _return_to_maps_button: Button = null
var _pause_layer: CanvasLayer = null
var _pause_sliders: Dictionary = {}
var _mute_check: CheckBox = null
var _continue_button: Button = null
var _return_to_title_button: Button = null
var _return_requested: bool = false
var _result_focus_delay: float = 0.0
var _sudden_death_banner: PanelContainer = null
var _sudden_death_banner_tween: Tween = null
var _countdown_panel: PanelContainer = null
var _countdown_label: Label = null
var _countdown_tween: Tween = null


func _ready() -> void:
	z_index = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_result_layer()
	_build_pause_layer()
	_build_sudden_death_banner()
	_build_countdown_overlay()
	set_elapsed_time(0.0, false)
	_refresh_player_state()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	set_pause_visible(not pause_visible)


func set_pause_visible(value: bool) -> void:
	if value and result_visible:
		return
	pause_visible = value
	get_tree().paused = value
	if _pause_layer != null:
		_pause_layer.visible = value
	if value:
		_sync_pause_settings()
		_continue_button.grab_focus()


func setup(player: Player, actors: Array = []) -> void:
	_player = player
	_actors.clear()
	if actors.is_empty():
		_actors.append(player)
	else:
		for actor: Variant in actors:
			var typed_actor: Player = actor as Player
			if typed_actor != null:
				_actors.append(typed_actor)
	_refresh_actor_identities()
	_refresh_player_state()


func _refresh_actor_identities() -> void:
	if _player == null:
		return
	for index: int in range(mini(_actors.size(), actor_cards.size())):
		var info: Dictionary = CharacterCatalog.get_info(_actors[index].character_id)
		if info.is_empty():
			continue
		actor_names[index].text = str(info.get("display_name", ""))
		var portrait: Texture2D = _portrait_texture(info, &"portrait_select")
		if portrait != null:
			actor_portraits[index].texture = portrait
	for ai_index: int in range(ai_labels.size()):
		var actor_index: int = ai_index + 1
		if actor_index >= _actors.size():
			continue
		var ai_info: Dictionary = CharacterCatalog.get_info(_actors[actor_index].character_id)
		if ai_info.is_empty():
			continue
		ai_labels[ai_index].text = str(ai_info.get("title", ""))
	var player_info: Dictionary = _get_player_info()
	if player_info.is_empty():
		return
	profile_name.text = str(player_info.get("display_name", ""))
	profile_role.text = str(player_info.get("title", ""))
	var profile_texture: Texture2D = _portrait_texture(player_info, &"portrait_select")
	if profile_texture != null:
		profile_portrait.texture = profile_texture


func _get_player_info() -> Dictionary:
	if _player == null:
		return CharacterCatalog.get_info(FALLBACK_CHARACTER_ID)
	var info: Dictionary = CharacterCatalog.get_info(_player.character_id)
	if info.is_empty():
		return CharacterCatalog.get_info(FALLBACK_CHARACTER_ID)
	return info


func _portrait_texture(info: Dictionary, key: StringName) -> Texture2D:
	var value: Variant = info.get(key)
	if value is Texture2D:
		return value as Texture2D
	if value is String or value is StringName:
		var path: String = str(value)
		if path.is_empty():
			return null
		var loaded: Resource = load(path)
		if loaded is Texture2D:
			return loaded as Texture2D
		push_error("MatchHud 无法加载角色立绘：%s" % path)
	return null


func set_map_info(info: Dictionary) -> void:
	var english_name: String = str(info.get("english_name", "")).strip_edges()
	var display_name: String = str(info.get("display_name", "")).strip_edges()
	if english_name.is_empty() or display_name.is_empty():
		return
	arena_label.text = english_name.to_upper()
	mode_label.text = display_name


func set_remaining_time(seconds: float) -> void:
	var whole_seconds: int = maxi(0, ceili(seconds))
	var minutes: int = floori(whole_seconds / 60.0)
	var remainder: int = whole_seconds % 60
	time_value.text = "%02d:%02d" % [minutes, remainder]
	if seconds <= Constants.SUDDEN_DEATH_START_SECONDS:
		time_value.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45, 1.0))
	else:
		time_value.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88, 1.0))


func set_elapsed_time(seconds: float, sudden_death_active: bool = false) -> void:
	var whole_seconds: int = maxi(0, floori(seconds))
	var minutes: int = floori(whole_seconds / 60.0)
	var remainder: int = whole_seconds % 60
	time_value.text = "%02d:%02d" % [minutes, remainder]
	if sudden_death_active:
		time_value.add_theme_color_override("font_color", Color(1.0, 0.72, 0.45, 1.0))
	else:
		time_value.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88, 1.0))


func show_sudden_death_banner() -> void:
	if _sudden_death_banner == null:
		return
	if _sudden_death_banner_tween != null and _sudden_death_banner_tween.is_running():
		_sudden_death_banner_tween.kill()
	_sudden_death_banner.visible = true
	_sudden_death_banner.modulate.a = 0.0
	_sudden_death_banner_tween = create_tween()
	_sudden_death_banner_tween.tween_property(_sudden_death_banner, "modulate:a", 1.0, 0.22)
	_sudden_death_banner_tween.tween_interval(2.0)
	_sudden_death_banner_tween.tween_property(_sudden_death_banner, "modulate:a", 0.0, 0.35)
	_sudden_death_banner_tween.tween_callback(_hide_sudden_death_banner)


func _hide_sudden_death_banner() -> void:
	if _sudden_death_banner != null:
		_sudden_death_banner.visible = false


func show_countdown_step(text: String) -> void:
	if _countdown_panel == null or _countdown_label == null:
		return
	if _countdown_tween != null and _countdown_tween.is_running():
		_countdown_tween.kill()
	_countdown_label.text = text
	_countdown_label.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2, 1.0))
	_countdown_panel.visible = true
	_countdown_panel.modulate.a = 1.0
	_countdown_panel.scale = Vector2(0.75, 0.75)
	_countdown_tween = create_tween()
	_countdown_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_countdown_tween.tween_property(_countdown_panel, "scale", Vector2.ONE, 0.18)


func show_countdown_go() -> void:
	if _countdown_panel == null or _countdown_label == null:
		return
	if _countdown_tween != null and _countdown_tween.is_running():
		_countdown_tween.kill()
	_countdown_label.text = "开战！"
	_countdown_label.add_theme_color_override("font_color", Color(0.84, 0.32, 0.24, 1.0))
	_countdown_panel.visible = true
	_countdown_panel.modulate.a = 1.0
	_countdown_panel.scale = Vector2(0.8, 0.8)
	_countdown_tween = create_tween()
	_countdown_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_countdown_tween.tween_property(_countdown_panel, "scale", Vector2(1.08, 1.08), 0.16)
	_countdown_tween.tween_interval(0.22)
	_countdown_tween.tween_property(_countdown_panel, "modulate:a", 0.0, 0.22)
	_countdown_tween.tween_callback(hide_countdown)


func hide_countdown() -> void:
	if _countdown_panel != null:
		_countdown_panel.visible = false


func _build_countdown_overlay() -> void:
	_countdown_panel = PanelContainer.new()
	_countdown_panel.name = "CountdownOverlay"
	_countdown_panel.visible = false
	_countdown_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_panel.custom_minimum_size = Vector2(220.0, 108.0)
	_countdown_panel.position = Vector2(530.0, 346.0)
	_countdown_panel.pivot_offset = Vector2(110.0, 54.0)
	var style: StyleBoxFlat = _make_style(Color(0.98, 0.96, 0.90, 0.94), 24)
	style.set_border_width_all(3)
	style.border_color = Color(0.55, 0.74, 0.38, 1.0)
	style.shadow_color = Color(0.08, 0.18, 0.12, 0.20)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0, 4)
	_countdown_panel.add_theme_stylebox_override("panel", style)
	add_child(_countdown_panel)

	_countdown_label = Label.new()
	_countdown_label.name = "CountdownLabel"
	_countdown_label.text = "3"
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_countdown_label.add_theme_font_size_override("font_size", 48)
	_countdown_label.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2, 1.0))
	_countdown_panel.add_child(_countdown_label)


func _build_sudden_death_banner() -> void:
	_sudden_death_banner = PanelContainer.new()
	_sudden_death_banner.name = "SuddenDeathBanner"
	_sudden_death_banner.visible = false
	_sudden_death_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sudden_death_banner.position = Vector2(450.0, 62.0)
	_sudden_death_banner.custom_minimum_size = Vector2(380.0, 44.0)
	var style: StyleBoxFlat = _make_style(Color(0.96, 0.56, 0.42, 0.94), 14)
	style.set_border_width_all(2)
	style.border_color = Color(0.99, 0.94, 0.84, 1.0)
	_sudden_death_banner.add_theme_stylebox_override("panel", style)
	add_child(_sudden_death_banner)

	var margin: MarginContainer = MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_bottom", 8)
	_sudden_death_banner.add_child(margin)

	var label: Label = Label.new()
	label.name = "BannerLabel"
	label.text = "决战时刻 · 落石缩圈！"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92, 1.0))
	margin.add_child(label)


func show_result(result: int) -> void:
	var player_info: Dictionary = _get_player_info()
	var display_name: String = str(player_info.get("display_name", "玩家"))
	match result:
		Result.VICTORY:
			_result_title.text = "胜利"
			_result_message.text = "所有对手均已淘汰，花园属于你。"
			_set_result_portrait(player_info, &"portrait_victory")
		Result.DEFEAT:
			_result_title.text = "失败"
			_result_message.text = "%s 被淘汰，花园等待你的再次挑战。" % display_name
			_set_result_portrait(player_info, &"portrait_defeat")
		Result.DRAW:
			_result_title.text = "平局"
			_result_message.text = "本局不分胜负，再来一次吧。"
			_set_result_portrait(player_info, &"portrait_select")
		_:
			push_error("MatchHud received an invalid match result.")
			return
	result_visible = true
	set_pause_visible(false)
	_result_layer.visible = true
	# 延迟聚焦防误触，避免受击淘汰瞬间按空格放弹直接跳过结算弹窗。
	_result_focus_delay = Constants.RESULT_FOCUS_DELAY_SECONDS


func _set_result_portrait(info: Dictionary, key: StringName) -> void:
	var texture: Texture2D = _portrait_texture(info, key)
	if texture == null:
		texture = _portrait_texture(CharacterCatalog.get_info(FALLBACK_CHARACTER_ID), key)
	if texture != null:
		_result_portrait.texture = texture


func _process(delta: float) -> void:
	if result_visible and _result_focus_delay > 0.0:
		_result_focus_delay = maxf(_result_focus_delay - delta, 0.0)
		if _result_focus_delay == 0.0 and _restart_button != null:
			_restart_button.grab_focus()
	_refresh_player_state()


func _refresh_player_state() -> void:
	if _player == null:
		return
	health_value.text = "%d / %d" % [_player.health, Constants.INITIAL_HEALTH]
	capacity_value.text = str(_player.token_capacity)
	blast_range_value.text = str(_player.blast_range)
	move_speed_value.text = str(roundi(_player.get_current_speed()))
	if right_footer != null:
		var badges: Array[String] = []
		if _player.laser_charges > 0:
			badges.append("激光×%d" % _player.laser_charges)
		if _player.has_shield:
			badges.append("护盾")
		if _player.can_kick:
			badges.append("踢弹")
		if not badges.is_empty():
			right_footer.text = "★ " + " · ".join(badges)
			right_footer.add_theme_color_override("font_color", Color(0.76, 0.28, 0.48, 1.0))
		else:
			right_footer.text = "拾取手套 / 护盾 / 激光枪"
			right_footer.add_theme_color_override("font_color", Color(0.42, 0.5, 0.41, 1.0))
	if place_control_label != null:
		if _player.laser_charges > 0:
			place_control_label.text = "SPACE 发射激光 (×%d)" % _player.laser_charges
		else:
			place_control_label.text = "SPACE 放置 Token  ESC 暂停"
	_refresh_actor_cards()


func _refresh_actor_cards() -> void:
	for index: int in range(mini(_actors.size(), actor_cards.size())):
		var actor: Player = _actors[index]
		if not actor.alive:
			actor_cards[index].modulate = Color(1.0, 1.0, 1.0, 0.45)
		elif actor.invincible_remaining > 0.0 and int(actor.invincible_remaining * 10.0) % 2 == 0:
			actor_cards[index].modulate = Color(1.0, 0.85, 0.85, 0.72)
		else:
			actor_cards[index].modulate = Color.WHITE
		if not actor.alive:
			actor_statuses[index].text = "已淘汰"
		elif index == 0:
			actor_statuses[index].text = "无敌保护中" if actor.invincible_remaining > 0.0 else "已加入对局"
		else:
			actor_statuses[index].text = "AI（%s）· 对局中" % Session.get_bot_difficulty_label()
		var hearts: Array = actor_hearts[index]
		for heart_index: int in range(hearts.size()):
			var heart: TextureRect = hearts[heart_index] as TextureRect
			heart.texture = HEART_FULL if heart_index < actor.health else HEART_EMPTY


func _build_result_layer() -> void:
	_result_layer = CanvasLayer.new()
	_result_layer.name = "ResultLayer"
	_result_layer.layer = 10
	_result_layer.visible = false
	add_child(_result_layer)

	var dim: ColorRect = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.035, 0.1, 0.08, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_result_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_result_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ResultPanel"
	panel.custom_minimum_size = Vector2(540.0, 560.0)
	var panel_style: StyleBoxFlat = _make_style(Color(0.965, 0.945, 0.885), 22)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.42, 0.61, 0.32)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var content: VBoxContainer = VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 14)
	margin.add_child(content)

	_result_title = Label.new()
	_result_title.name = "ResultTitle"
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_title.add_theme_font_size_override("font_size", 36)
	_result_title.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	content.add_child(_result_title)

	_result_portrait = TextureRect.new()
	_result_portrait.name = "ResultPortrait"
	_result_portrait.custom_minimum_size = Vector2(190.0, 190.0)
	_result_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_result_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_result_portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(_result_portrait)

	_result_message = Label.new()
	_result_message.name = "ResultMessage"
	_result_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_message.add_theme_font_size_override("font_size", 16)
	_result_message.add_theme_color_override("font_color", Color(0.28, 0.4, 0.32))
	content.add_child(_result_message)

	_restart_button = Button.new()
	_restart_button.name = "RestartButton"
	_restart_button.text = "再来一局"
	_restart_button.custom_minimum_size = Vector2(240.0, 52.0)
	_restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restart_button.add_theme_font_size_override("font_size", 20)
	_restart_button.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	_restart_button.add_theme_color_override("font_hover_color", Color(0.12, 0.27, 0.2))
	_restart_button.add_theme_color_override("font_focus_color", Color(0.12, 0.27, 0.2))
	_restart_button.add_theme_color_override("font_pressed_color", Color(0.98, 0.96, 0.88))
	_restart_button.add_theme_stylebox_override("normal", _make_style(Color(0.69, 0.82, 0.46), 10))
	_restart_button.add_theme_stylebox_override("hover", _make_style(Color(0.78, 0.88, 0.58), 10))
	_restart_button.add_theme_stylebox_override("pressed", _make_style(Color(0.16, 0.34, 0.27), 10))
	_restart_button.add_theme_stylebox_override("focus", _make_style(Color(0.89, 0.94, 0.79), 10))
	_restart_button.pressed.connect(_on_restart_button_pressed)
	_connect_button_sounds(_restart_button)
	content.add_child(_restart_button)

	_return_to_maps_button = Button.new()
	_return_to_maps_button.name = "ReturnToMapsButton"
	_return_to_maps_button.text = "返回地图选择"
	_style_result_button(_return_to_maps_button)
	_return_to_maps_button.pressed.connect(_on_return_to_maps_button_pressed)
	_connect_button_sounds(_return_to_maps_button)
	content.add_child(_return_to_maps_button)


func _style_result_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(240.0, 52.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	button.add_theme_color_override("font_hover_color", Color(0.12, 0.27, 0.2))
	button.add_theme_color_override("font_focus_color", Color(0.12, 0.27, 0.2))
	button.add_theme_color_override("font_pressed_color", Color(0.98, 0.96, 0.88))
	button.add_theme_stylebox_override("normal", _make_style(Color(0.78, 0.88, 0.58), 10))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.89, 0.94, 0.79), 10))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.16, 0.34, 0.27), 10))
	button.add_theme_stylebox_override("focus", _make_style(Color(0.69, 0.82, 0.46), 10))


const VOLUME_CONTROLS: Array[Dictionary] = [
	{"bus": &"Master", "label": "主音量", "property": &"master"},
	{"bus": &"Music", "label": "音乐", "property": &"music"},
	{"bus": &"SFX", "label": "音效", "property": &"sfx"},
	{"bus": &"UI", "label": "界面", "property": &"ui"},
]


func _build_pause_layer() -> void:
	_pause_layer = CanvasLayer.new()
	_pause_layer.name = "PauseLayer"
	_pause_layer.layer = 9
	_pause_layer.visible = false
	add_child(_pause_layer)

	var dim: ColorRect = ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.035, 0.1, 0.08, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.name = "Center"
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_layer.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PausePanel"
	panel.custom_minimum_size = Vector2(500.0, 510.0)
	var panel_style: StyleBoxFlat = _make_style(Color(0.965, 0.945, 0.885), 22)
	panel_style.border_width_left = 2
	panel_style.border_width_top = 2
	panel_style.border_width_right = 2
	panel_style.border_width_bottom = 2
	panel_style.border_color = Color(0.42, 0.61, 0.32)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 32)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_bottom", 28)
	panel.add_child(margin)

	var content: VBoxContainer = VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	var title: Label = Label.new()
	title.name = "PauseTitle"
	title.text = "暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	content.add_child(title)

	for control: Dictionary in VOLUME_CONTROLS:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		content.add_child(row)

		var label: Label = Label.new()
		label.text = control["label"]
		label.custom_minimum_size = Vector2(90.0, 32.0)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 18)
		label.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
		row.add_child(label)

		var bus_name: StringName = control["bus"]
		var slider: HSlider = HSlider.new()
		slider.name = "%sSlider" % bus_name
		slider.min_value = 0.0
		slider.max_value = 1.0
		slider.step = 0.01
		slider.value = float(Session.get(control["property"]))
		slider.custom_minimum_size = Vector2(280.0, 32.0)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slider)
		_pause_sliders[bus_name] = slider
		slider.value_changed.connect(_on_volume_changed.bind(bus_name))
		slider.mouse_entered.connect(_play_ui_hover)
		slider.drag_ended.connect(_on_volume_drag_ended)

	_mute_check = CheckBox.new()
	_mute_check.name = "MuteCheck"
	_mute_check.text = "静音"
	_mute_check.button_pressed = Session.muted
	_mute_check.add_theme_font_size_override("font_size", 18)
	_mute_check.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	_mute_check.toggled.connect(_on_mute_toggled)
	_connect_button_sounds(_mute_check)
	content.add_child(_mute_check)

	var button_row: HBoxContainer = HBoxContainer.new()
	button_row.alignment = BoxContainer.ALIGNMENT_CENTER
	button_row.add_theme_constant_override("separation", 16)
	content.add_child(button_row)

	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.text = "继续"
	_style_pause_button(_continue_button)
	_continue_button.pressed.connect(_on_continue_button_pressed)
	_connect_button_sounds(_continue_button)
	button_row.add_child(_continue_button)

	var restart_button: Button = Button.new()
	restart_button.name = "PauseRestartButton"
	restart_button.text = "重新开始"
	_style_pause_button(restart_button)
	restart_button.pressed.connect(_on_restart_button_pressed)
	_connect_button_sounds(restart_button)
	button_row.add_child(restart_button)

	var return_row: HBoxContainer = HBoxContainer.new()
	return_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(return_row)

	_return_to_title_button = Button.new()
	_return_to_title_button.name = "ReturnToTitleButton"
	_return_to_title_button.text = "返回标题"
	_style_pause_button(_return_to_title_button)
	_return_to_title_button.pressed.connect(_on_return_to_title_button_pressed)
	_connect_button_sounds(_return_to_title_button)
	return_row.add_child(_return_to_title_button)


func _style_pause_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(190.0, 50.0)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	button.add_theme_color_override("font_hover_color", Color(0.12, 0.27, 0.2))
	button.add_theme_color_override("font_focus_color", Color(0.12, 0.27, 0.2))
	button.add_theme_color_override("font_pressed_color", Color(0.98, 0.96, 0.88))
	button.add_theme_stylebox_override("normal", _make_style(Color(0.69, 0.82, 0.46), 10))
	button.add_theme_stylebox_override("hover", _make_style(Color(0.78, 0.88, 0.58), 10))
	button.add_theme_stylebox_override("pressed", _make_style(Color(0.16, 0.34, 0.27), 10))
	button.add_theme_stylebox_override("focus", _make_style(Color(0.89, 0.94, 0.79), 10))


func _sync_pause_settings() -> void:
	for control: Dictionary in VOLUME_CONTROLS:
		var slider: HSlider = _pause_sliders.get(control["bus"]) as HSlider
		if slider != null:
			slider.set_value_no_signal(float(Session.get(control["property"])))
	if _mute_check != null:
		_mute_check.set_pressed_no_signal(Session.muted)


func _connect_button_sounds(button: Button) -> void:
	button.mouse_entered.connect(_play_ui_hover)
	button.pressed.connect(_play_ui_confirm)


func _play_ui_hover() -> void:
	Audio.play_sfx(&"ui_hover")


func _play_ui_confirm() -> void:
	Audio.play_sfx(&"ui_confirm")


func _on_volume_changed(value: float, bus_name: StringName) -> void:
	Session.set_volume(bus_name, value)


func _on_volume_drag_ended(value_changed: bool) -> void:
	if value_changed:
		_play_ui_confirm()


func _on_mute_toggled(value: bool) -> void:
	Session.set_muted(value)


func _on_continue_button_pressed() -> void:
	set_pause_visible(false)


func _make_style(color: Color, corner_radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	return style


func _on_restart_button_pressed() -> void:
	set_pause_visible(false)
	restart_requested.emit()


func _on_return_to_maps_button_pressed() -> void:
	if _return_requested:
		return
	_return_requested = true
	set_pause_visible(false)
	return_to_maps_requested.emit()


func _on_return_to_title_button_pressed() -> void:
	if _return_requested:
		return
	_return_requested = true
	set_pause_visible(false)
	return_to_title_requested.emit()