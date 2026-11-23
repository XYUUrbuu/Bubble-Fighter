class_name MatchHud extends Control

signal restart_requested
signal return_to_maps_requested
signal return_to_title_requested

enum Result { VICTORY, DEFEAT, DRAW }

const FALLBACK_CHARACTER_ID: StringName = &"claude"

const HEART_FULL: Texture2D = preload("res://art/ui/ui_heart_full.png")
const HEART_EMPTY: Texture2D = preload("res://art/ui/ui_heart_empty.png")
const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const RANK_BADGE_COLORS: Array[Color] = [
	Color(0.95, 0.75, 0.22, 1.0),
	Color(0.68, 0.76, 0.84, 1.0),
	Color(0.84, 0.56, 0.36, 1.0),
	Color(0.64, 0.72, 0.64, 1.0),
]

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
var _gold_rush: GoldRushSystem = null
var _result_layer: CanvasLayer = null
var _result_title: Label = null
var _result_message: Label = null
var _result_stats: Label = null
var _result_leaderboard: VBoxContainer = null
var _result_portrait: TextureRect = null
var _actor_card_slot_ys: Array[float] = []
var _actor_rank_badges: Array[PanelContainer] = []
var _actor_rank_labels: Array[Label] = []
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
var _event_status_pill: PanelContainer = null
var _event_status_label: Label = null
var _countdown_panel: PanelContainer = null
var _countdown_label: Label = null
var _countdown_tween: Tween = null


func _ready() -> void:
	z_index = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_polish_hud_chrome()
	_cache_actor_card_slots()
	_build_result_layer()
	_build_pause_layer()
	_build_sudden_death_banner()
	_build_event_status_pill()
	_build_countdown_overlay()
	set_elapsed_time(0.0, false)
	_refresh_player_state()


func _polish_hud_chrome() -> void:
	var top_bar: Panel = get_node_or_null("TopBar") as Panel
	if top_bar != null:
		var top_style := StyleBoxFlat.new()
		top_style.bg_color = Color(0.075, 0.22, 0.18, 1.0)
		top_style.border_width_bottom = 3
		top_style.border_color = Color(0.69, 0.82, 0.46, 0.85)
		top_bar.add_theme_stylebox_override("panel", top_style)
	var timer_panel: Panel = get_node_or_null("TopBar/TimerPanel") as Panel
	if timer_panel != null:
		var timer_style := StyleBoxFlat.new()
		timer_style.bg_color = Color(0.14, 0.31, 0.25, 1.0)
		timer_style.set_corner_radius_all(12)
		timer_style.set_border_width_all(2)
		timer_style.border_color = Color(0.69, 0.82, 0.46, 0.55)
		timer_panel.add_theme_stylebox_override("panel", timer_style)
	var bottom_bar: Panel = get_node_or_null("BottomBar") as Panel
	if bottom_bar != null:
		var bottom_style := StyleBoxFlat.new()
		bottom_style.bg_color = Color(0.075, 0.22, 0.18, 1.0)
		bottom_style.border_width_top = 2
		bottom_style.border_color = Color(0.69, 0.82, 0.46, 0.50)
		bottom_bar.add_theme_stylebox_override("panel", bottom_style)
	var left_panel: Panel = get_node_or_null("LeftPanel") as Panel
	if left_panel != null:
		var left_style := StyleBoxFlat.new()
		left_style.bg_color = Color(0.965, 0.948, 0.896, 1.0)
		left_style.border_width_right = 2
		left_style.border_color = Color(0.76, 0.82, 0.68, 0.95)
		left_panel.add_theme_stylebox_override("panel", left_style)
	var right_panel: Panel = get_node_or_null("RightPanel") as Panel
	if right_panel != null:
		var right_style := StyleBoxFlat.new()
		right_style.bg_color = Color(0.965, 0.948, 0.896, 1.0)
		right_style.border_width_left = 2
		right_style.border_color = Color(0.76, 0.82, 0.68, 0.95)
		right_panel.add_theme_stylebox_override("panel", right_style)


func _cache_actor_card_slots() -> void:
	_actor_card_slot_ys.clear()
	_actor_rank_badges.clear()
	_actor_rank_labels.clear()
	for card: Panel in actor_cards:
		_actor_card_slot_ys.append(card.position.y)
		var badge := PanelContainer.new()
		badge.name = "RankBadge"
		badge.visible = false
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = Vector2(152.0, 10.0)
		badge.custom_minimum_size = Vector2(32.0, 22.0)
		var lbl := Label.new()
		lbl.name = "RankLabel"
		lbl.text = "#1"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_override("font", FONT_BOLD)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.12, 0.22, 0.16, 1.0))
		badge.add_child(lbl)
		card.add_child(badge)
		_actor_rank_badges.append(badge)
		_actor_rank_labels.append(lbl)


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


func set_gold_rush_system(gold_rush: GoldRushSystem) -> void:
	_gold_rush = gold_rush
	var heading: Label = get_node_or_null("LeftPanel/PlayersHeading") as Label
	if heading != null:
		heading.text = "实时排行  /  RANKING" if _gold_rush != null else "选手  /  PLAYERS"
	_refresh_player_state(1.0)


func set_map_info(info: Dictionary) -> void:
	var english_name: String = str(info.get("english_name", "")).strip_edges()
	var display_name: String = str(info.get("display_name", "")).strip_edges()
	if english_name.is_empty() or display_name.is_empty():
		return
	arena_label.text = english_name.to_upper()
	mode_label.text = "%s · 淘金战" % display_name if _gold_rush != null else display_name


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
	show_event_banner("决战时刻 · 落石缩圈！", Color(0.96, 0.56, 0.42, 0.94))


func show_event_banner(text: String, bg_color: Color = Color(0.96, 0.56, 0.42, 0.94)) -> void:
	if _sudden_death_banner == null:
		return
	var banner_label: Label = _sudden_death_banner.get_node_or_null("Margin/BannerLabel") as Label
	if banner_label != null:
		banner_label.text = text
	var style: StyleBoxFlat = _make_style(bg_color, 14)
	style.set_border_width_all(2)
	style.border_color = Color(0.99, 0.94, 0.84, 1.0)
	_sudden_death_banner.add_theme_stylebox_override("panel", style)
	if _sudden_death_banner_tween != null and _sudden_death_banner_tween.is_running():
		_sudden_death_banner_tween.kill()
	_sudden_death_banner.visible = true
	_sudden_death_banner.modulate.a = 0.0
	_sudden_death_banner_tween = create_tween()
	_sudden_death_banner_tween.tween_property(_sudden_death_banner, "modulate:a", 1.0, 0.22)
	_sudden_death_banner_tween.tween_interval(2.4)
	_sudden_death_banner_tween.tween_property(_sudden_death_banner, "modulate:a", 0.0, 0.35)
	_sudden_death_banner_tween.tween_callback(_hide_sudden_death_banner)


func _hide_sudden_death_banner() -> void:
	if _sudden_death_banner != null:
		_sudden_death_banner.visible = false


func set_garden_event_status(text: String, bg_color: Color) -> void:
	if _event_status_pill == null or _event_status_label == null:
		return
	if text.is_empty():
		_event_status_pill.visible = false
		return
	_event_status_pill.visible = true
	_event_status_label.text = text
	var style: StyleBoxFlat = _make_style(bg_color, 10)
	style.set_border_width_all(1)
	style.border_color = Color(1.0, 0.96, 0.86, 0.85)
	_event_status_pill.add_theme_stylebox_override("panel", style)


func _build_event_status_pill() -> void:
	_event_status_pill = PanelContainer.new()
	_event_status_pill.name = "GardenEventPill"
	_event_status_pill.visible = false
	_event_status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_status_pill.position = Vector2(832.0, 8.0)
	_event_status_pill.custom_minimum_size = Vector2(232.0, 32.0)
	add_child(_event_status_pill)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	_event_status_pill.add_child(margin)

	_event_status_label = Label.new()
	_event_status_label.name = "GardenEventLabel"
	_event_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_event_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event_status_label.add_theme_font_size_override("font_size", 14)
	_event_status_label.add_theme_color_override("font_color", Color(1.0, 0.98, 0.92, 1.0))
	margin.add_child(_event_status_label)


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
	margin.name = "Margin"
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


func show_result(result: int, stats_summary: String = "", custom_message: String = "") -> void:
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
	if not custom_message.is_empty():
		_result_message.text = custom_message
	_populate_result_leaderboard()
	if _result_stats != null:
		_result_stats.text = stats_summary
		_result_stats.visible = not stats_summary.is_empty()
	result_visible = true
	set_pause_visible(false)
	_result_layer.visible = true
	# 延迟聚焦防误触，避免受击淘汰瞬间按空格放弹直接跳过结算弹窗。
	_result_focus_delay = Constants.RESULT_FOCUS_DELAY_SECONDS


func _populate_result_leaderboard() -> void:
	if _result_leaderboard == null:
		return
	for child: Node in _result_leaderboard.get_children():
		child.queue_free()
	if _gold_rush == null:
		_result_leaderboard.visible = false
		if _result_portrait != null:
			_result_portrait.custom_minimum_size = Vector2(190.0, 190.0)
		return

	_result_leaderboard.visible = true
	if _result_portrait != null:
		_result_portrait.custom_minimum_size = Vector2(116.0, 116.0)

	var ranked: Array[Player] = _gold_rush.get_ranked_actors()
	for rank_idx: int in range(ranked.size()):
		var actor: Player = ranked[rank_idx]
		var info: Dictionary = CharacterCatalog.get_info(actor.character_id)
		var display_name: String = str(info.get("display_name", String(actor.character_id)))
		var is_player_row: bool = actor == _player
		var score_val: int = _gold_rush.get_score(actor)
		var badge_col: Color = RANK_BADGE_COLORS[mini(rank_idx, RANK_BADGE_COLORS.size() - 1)]

		var row_card := PanelContainer.new()
		row_card.name = "RankRow_%d" % (rank_idx + 1)
		var row_bg: Color = (
			Color(1.0, 0.96, 0.82, 1.0)
			if rank_idx == 0
			else (Color(0.92, 0.96, 0.86, 1.0) if is_player_row else Color(0.985, 0.975, 0.935, 1.0))
		)
		var row_style: StyleBoxFlat = _make_style(row_bg, 12)
		row_style.set_border_width_all(2 if (rank_idx == 0 or is_player_row) else 1)
		row_style.border_color = badge_col if rank_idx == 0 else (Color(0.42, 0.61, 0.32) if is_player_row else Color(0.84, 0.86, 0.78))
		row_style.content_margin_left = 12
		row_style.content_margin_right = 14
		row_style.content_margin_top = 6
		row_style.content_margin_bottom = 6
		row_card.add_theme_stylebox_override("panel", row_style)
		_result_leaderboard.add_child(row_card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 12)
		row_card.add_child(hbox)

		var medal := PanelContainer.new()
		medal.custom_minimum_size = Vector2(36.0, 32.0)
		medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		medal.add_theme_stylebox_override("panel", _make_style(badge_col, 9))
		var medal_lbl := Label.new()
		medal_lbl.text = "#%d" % (rank_idx + 1)
		medal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		medal_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		medal_lbl.add_theme_font_override("font", FONT_BOLD)
		medal_lbl.add_theme_font_size_override("font_size", 15)
		medal_lbl.add_theme_color_override("font_color", Color(0.12, 0.22, 0.16, 1.0))
		medal.add_child(medal_lbl)
		hbox.add_child(medal)

		var portrait := TextureRect.new()
		portrait.custom_minimum_size = Vector2(34.0, 34.0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		portrait.texture = _portrait_texture(info, &"portrait_select")
		hbox.add_child(portrait)

		var name_lbl := Label.new()
		name_lbl.text = "%s（你）" % display_name if is_player_row else display_name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_override("font", FONT_BOLD)
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2, 1.0))
		hbox.add_child(name_lbl)

		var score_pill := PanelContainer.new()
		score_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var score_style: StyleBoxFlat = _make_style(
			Color(0.96, 0.80, 0.30, 1.0) if rank_idx == 0 else Color(0.89, 0.93, 0.82, 1.0),
			10
		)
		score_style.content_margin_left = 12
		score_style.content_margin_right = 12
		score_style.content_margin_top = 4
		score_style.content_margin_bottom = 4
		score_pill.add_theme_stylebox_override("panel", score_style)
		var score_lbl := Label.new()
		score_lbl.text = "%d 分" % score_val
		score_lbl.add_theme_font_override("font", FONT_BOLD)
		score_lbl.add_theme_font_size_override("font_size", 16)
		score_lbl.add_theme_color_override("font_color", Color(0.16, 0.24, 0.14, 1.0))
		score_pill.add_child(score_lbl)
		hbox.add_child(score_pill)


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
	_refresh_player_state(delta)


func _refresh_player_state(delta: float = 0.0) -> void:
	if _player == null:
		return
	health_value.text = "%d / %d" % [_player.health, _player.max_health]
	capacity_value.text = str(_player.token_capacity)
	blast_range_value.text = str(_player.blast_range)
	move_speed_value.text = str(roundi(_player.get_current_speed()))
	if right_footer != null:
		var badges: Array[String] = []
		if _player.laser_charges > 0:
			badges.append("激光×%d" % _player.laser_charges)
		if _player.freeze_charges > 0:
			badges.append("寒冰×%d" % _player.freeze_charges)
		if _player.fireball_charges > 0:
			badges.append("炎爆×%d" % _player.fireball_charges)
		if _player.has_shield:
			badges.append("护盾")
		if _player.can_kick:
			badges.append("踢弹")
		if not badges.is_empty():
			right_footer.text = "★ " + " · ".join(badges)
			right_footer.add_theme_color_override("font_color", Color(0.76, 0.28, 0.48, 1.0))
		else:
			right_footer.text = "激光 / 寒冰 / 炎爆 / 护盾 / 手套 / 花蜜"
			right_footer.add_theme_color_override("font_color", Color(0.42, 0.5, 0.41, 1.0))
	if place_control_label != null:
		if _player.is_ghost:
			place_control_label.text = "SPACE 抛幽灵雷  WASD 巡游"
		elif _player.laser_charges > 0:
			place_control_label.text = "SPACE 发射激光 (×%d)" % _player.laser_charges
		elif _player.freeze_charges > 0:
			place_control_label.text = "SPACE 寒冰冻结 (×%d)" % _player.freeze_charges
		elif _player.fireball_charges > 0:
			place_control_label.text = "SPACE 三连炎爆 (×%d)" % _player.fireball_charges
		else:
			place_control_label.text = "SPACE 放置 Token  ESC 暂停"
	_refresh_actor_cards(delta)


func _refresh_actor_cards(delta: float = 0.0) -> void:
	var ranked_order: Array[Player] = []
	if _gold_rush != null:
		ranked_order = _gold_rush.get_ranked_actors()
	var card_count: int = mini(_actors.size(), actor_cards.size())
	for index: int in range(card_count):
		var actor: Player = _actors[index]
		if not actor.alive:
			actor_cards[index].modulate = Color(0.86, 0.86, 1.0, 0.72) if actor.is_ghost else Color(1.0, 1.0, 1.0, 0.45)
		elif actor.invincible_remaining > 0.0 and int(actor.invincible_remaining * 10.0) % 2 == 0:
			actor_cards[index].modulate = Color(1.0, 0.85, 0.85, 0.72)
		else:
			actor_cards[index].modulate = Color.WHITE
		if _gold_rush != null:
			var pts: int = _gold_rush.get_score(actor)
			var mult_tag: String = " ×2" if _gold_rush.double_points_active else ""
			if not actor.alive:
				var r_sec: int = maxi(1, ceili(_gold_rush.get_respawn_remaining(actor)))
				actor_statuses[index].text = "复活 %ds · %d 分" % [r_sec, pts]
			else:
				actor_statuses[index].text = "金币 %d 分%s" % [pts, mult_tag]
		elif not actor.alive:
			actor_statuses[index].text = "幽灵复仇中" if actor.is_ghost else "已淘汰"
		elif index == 0:
			actor_statuses[index].text = "无敌保护中" if actor.invincible_remaining > 0.0 else "已加入对局"
		else:
			actor_statuses[index].text = "AI（%s）· 对局中" % Session.get_bot_difficulty_label()
		var hearts: Array = actor_hearts[index]
		for heart_index: int in range(hearts.size()):
			var heart: TextureRect = hearts[heart_index] as TextureRect
			heart.visible = heart_index < actor.max_health
			heart.texture = HEART_FULL if heart_index < actor.health else HEART_EMPTY

		# 淘金战实时排行：谁积分高，名片平滑滑移到更靠上的名次槽位并展示金/银/铜徽章。
		if index < _actor_card_slot_ys.size():
			var rank_slot: int = index
			if _gold_rush != null and not ranked_order.is_empty():
				var found_rank: int = ranked_order.find(actor)
				if found_rank >= 0 and found_rank < _actor_card_slot_ys.size():
					rank_slot = found_rank
				if index < _actor_rank_badges.size():
					_actor_rank_badges[index].visible = true
					_actor_rank_labels[index].text = "#%d" % (rank_slot + 1)
					var badge_col: Color = RANK_BADGE_COLORS[mini(rank_slot, RANK_BADGE_COLORS.size() - 1)]
					_actor_rank_badges[index].add_theme_stylebox_override("panel", _make_style(badge_col, 7))
			elif index < _actor_rank_badges.size():
				_actor_rank_badges[index].visible = false
			var target_y: float = _actor_card_slot_ys[rank_slot]
			if delta <= 0.0 or delta >= 0.5:
				actor_cards[index].position.y = target_y
			else:
				actor_cards[index].position.y = lerpf(
					actor_cards[index].position.y,
					target_y,
					clampf(delta * 10.0, 0.0, 1.0)
				)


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
	_result_message.add_theme_font_size_override("font_size", 15)
	_result_message.add_theme_color_override("font_color", Color(0.28, 0.4, 0.32))
	content.add_child(_result_message)

	_result_leaderboard = VBoxContainer.new()
	_result_leaderboard.name = "ResultLeaderboard"
	_result_leaderboard.add_theme_constant_override("separation", 8)
	_result_leaderboard.visible = false
	content.add_child(_result_leaderboard)

	_result_stats = Label.new()
	_result_stats.name = "ResultStats"
	_result_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_stats.add_theme_font_size_override("font_size", 14)
	_result_stats.add_theme_color_override("font_color", Color(0.40, 0.50, 0.36))
	_result_stats.visible = false
	content.add_child(_result_stats)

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