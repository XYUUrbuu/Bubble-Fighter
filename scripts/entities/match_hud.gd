class_name MatchHud extends Control

signal restart_requested
signal random_map_restart_requested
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
var _player2: Player = null
var _actors: Array[Player] = []
var _gold_rush: GoldRushSystem = null
var _king_system: KingOfGardenSystem = null
var _sky_drop: SkyDropSystem = null
var _boss_raid: BossRaidSystem = null
var _boss_bar_panel: PanelContainer = null
var _boss_name_label: Label = null
var _boss_phase_label: Label = null
var _boss_hp_label: Label = null
var _boss_hp_bg: Panel = null
var _boss_hp_trail: Panel = null
var _boss_hp_fill: Panel = null
var _boss_hp_fill_style: StyleBoxFlat = null
var _boss_trail_ratio: float = 1.0
var _sky_drop_factions: Array[StringName] = []
var _player_faction_id: StringName = FALLBACK_CHARACTER_ID
var _result_layer: CanvasLayer = null
var _result_title: Label = null
var _result_message: Label = null
var _result_stats: Label = null
var _result_leaderboard: VBoxContainer = null
var _result_portrait: TextureRect = null
var _actor_card_slot_ys: Array[float] = []
var _actor_rank_badges: Array[PanelContainer] = []
var _actor_rank_labels: Array[Label] = []
var _actor_mini_stats: Array[Label] = []
var _top_right_pill: PanelContainer = null
var _theme_dot: Panel = null
var _fullscreen_button: Button = null
var _loadout_card: Panel = null
var _loadout_stat_captions: Array[Label] = []
var _controls_pill: Panel = null
var _controls_hint_label: Label = null
var _dash_status_label: Label = null
var _ult_status_label: Label = null
var _ult_bar: Panel = null
var _ult_bar_fill: Panel = null
var _ult_bar_fill_style: StyleBoxFlat = null
var _damage_vignette: Control = null
var _damage_flash_alpha: float = 0.0
var _pause_fullscreen_check: CheckBox = null
var _theme_accent_color: Color = Color(0.46, 0.76, 0.44, 1.0)
var _restart_button: Button = null
var _random_restart_button: Button = null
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
	_build_modern_floating_layout()
	_polish_hud_chrome()
	_cache_actor_card_slots()
	_build_result_layer()
	_build_pause_layer()
	_build_sudden_death_banner()
	_build_boss_hp_bar()
	_build_event_status_pill()
	_build_countdown_overlay()
	_build_damage_vignette()
	if not Session.fullscreen_changed.is_connected(_on_fullscreen_changed):
		Session.fullscreen_changed.connect(_on_fullscreen_changed)
	_sync_fullscreen_ui()
	set_elapsed_time(0.0, false)
	_refresh_player_state()


func _exit_tree() -> void:
	if Session.fullscreen_changed.is_connected(_on_fullscreen_changed):
		Session.fullscreen_changed.disconnect(_on_fullscreen_changed)


func _build_modern_floating_layout() -> void:
	# 隐藏旧版深色厚重四边框，切换为类似预览视频的清新现代左侧悬浮卡片 + 右上浮空胶囊布局。
	for legacy_name: String in ["TopBar", "BottomBar", "RightPanel"]:
		var legacy_node: Control = get_node_or_null(legacy_name) as Control
		if legacy_node != null:
			legacy_node.visible = false

	var left_panel: Panel = get_node_or_null("LeftPanel") as Panel
	if left_panel != null:
		left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
		left_panel.offset_left = 12.0
		left_panel.offset_top = 10.0
		left_panel.offset_right = 230.0
		left_panel.offset_bottom = -10.0
		var transparent_bg := StyleBoxEmpty.new()
		left_panel.add_theme_stylebox_override("panel", transparent_bg)

	var heading: Label = get_node_or_null("LeftPanel/PlayersHeading") as Label
	if heading != null:
		heading.position = Vector2(8.0, 2.0)
		heading.size = Vector2(204.0, 22.0)
		heading.add_theme_font_override("font", FONT_BOLD)
		heading.add_theme_font_size_override("font_size", 12)
		heading.add_theme_color_override("font_color", Color(0.28, 0.34, 0.34, 0.88))

	var old_footer: Control = get_node_or_null("LeftPanel/Footer") as Control
	if old_footer != null:
		old_footer.visible = false

	# 统一重排 4 张悬浮圆角角色名片（等高 104px，确保淘金战实时排行顺滑换位绝不重叠）
	_actor_mini_stats.clear()
	var slot_start_y: float = 28.0
	var card_h: float = 104.0
	var card_gap: float = 10.0
	var card_w: float = 212.0
	for i: int in range(actor_cards.size()):
		var card: Panel = actor_cards[i]
		card.position = Vector2(2.0, slot_start_y + float(i) * (card_h + card_gap))
		card.size = Vector2(card_w, card_h)

		# 头像柔和衬底框
		var avatar_bg := Panel.new()
		avatar_bg.name = "AvatarFrame"
		avatar_bg.position = Vector2(10.0, 10.0)
		avatar_bg.size = Vector2(56.0, 56.0)
		avatar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var av_style := StyleBoxFlat.new()
		av_style.bg_color = Color(0.99, 0.95, 0.88, 1.0) if i == 0 else Color(0.94, 0.96, 0.98, 1.0)
		av_style.set_corner_radius_all(12)
		av_style.set_border_width_all(1)
		av_style.border_color = Color(0.90, 0.78, 0.56, 0.65) if i == 0 else Color(0.84, 0.88, 0.92, 0.85)
		avatar_bg.add_theme_stylebox_override("panel", av_style)
		card.add_child(avatar_bg)
		card.move_child(avatar_bg, 0)

		var portrait: TextureRect = actor_portraits[i]
		portrait.position = Vector2(12.0, 11.0)
		portrait.size = Vector2(52.0, 52.0)

		var name_lbl: Label = actor_names[i]
		name_lbl.position = Vector2(74.0, 8.0)
		name_lbl.size = Vector2(104.0, 24.0)
		name_lbl.add_theme_font_override("font", FONT_BOLD)
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.add_theme_color_override("font_color", Color(0.18, 0.20, 0.22, 1.0))

		if i == 0:
			var you_badge: Panel = card.get_node_or_null("YouBadge") as Panel
			if you_badge != null:
				you_badge.position = Vector2(46.0, 48.0)
				you_badge.size = Vector2(24.0, 19.0)
				var yb_style := StyleBoxFlat.new()
				yb_style.bg_color = Color(0.42, 0.26, 0.28, 0.96)
				yb_style.set_corner_radius_all(7)
				you_badge.add_theme_stylebox_override("panel", yb_style)
				var you_lbl: Label = you_badge.get_node_or_null("YouLabel") as Label
				if you_lbl != null:
					you_lbl.position = Vector2.ZERO
					you_lbl.size = Vector2(24.0, 19.0)
					you_lbl.text = "你"
					you_lbl.add_theme_font_override("font", FONT_BOLD)
					you_lbl.add_theme_font_size_override("font_size", 11)
					you_lbl.add_theme_color_override("font_color", Color(1.0, 0.98, 0.94, 1.0))
				card.move_child(you_badge, card.get_child_count() - 1)
		else:
			var ai_lbl: Label = card.get_node_or_null("AiLabel") as Label
			if ai_lbl != null:
				ai_lbl.visible = false

		var hearts: Array = actor_hearts[i]
		# 补齐第 4 颗心形图标（用于落板求生 4 人阵营成员存活指示，常规 1~3 命模式自动隐藏）
		if hearts.size() < 4:
			var h4 := TextureRect.new()
			h4.name = "Heart4"
			h4.texture = HEART_FULL
			h4.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			h4.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			h4.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h4.visible = false
			card.add_child(h4)
			hearts.append(h4)
		for h_idx: int in range(hearts.size()):
			var h_rect: TextureRect = hearts[h_idx] as TextureRect
			h_rect.position = Vector2(74.0 + float(h_idx) * 20.0, 34.0)
			h_rect.size = Vector2(17.0, 17.0)

		var status_lbl: Label = actor_statuses[i]
		status_lbl.position = Vector2(72.0, 53.0)
		status_lbl.size = Vector2(134.0, 18.0)
		status_lbl.clip_text = true
		status_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		status_lbl.add_theme_font_size_override("font_size", 11)
		status_lbl.add_theme_color_override("font_color", Color(0.42, 0.48, 0.46, 1.0))

		# 名片底部紧凑属性条（参照预览视频每张卡片底部展示实时炸弹/范围/移速）
		var mini_bg := Panel.new()
		mini_bg.name = "MiniStatsBg"
		mini_bg.position = Vector2(10.0, 75.0)
		mini_bg.size = Vector2(card_w - 20.0, 21.0)
		mini_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mb_style := StyleBoxFlat.new()
		mb_style.bg_color = Color(0.97, 0.93, 0.84, 0.85) if i == 0 else Color(0.94, 0.96, 0.98, 0.92)
		mb_style.set_corner_radius_all(8)
		mini_bg.add_theme_stylebox_override("panel", mb_style)
		card.add_child(mini_bg)

		var mini_lbl := Label.new()
		mini_lbl.name = "MiniStatsLabel"
		mini_lbl.position = Vector2(14.0, 75.0)
		mini_lbl.size = Vector2(card_w - 28.0, 21.0)
		mini_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mini_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mini_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mini_lbl.add_theme_font_size_override("font_size", 11)
		mini_lbl.add_theme_color_override("font_color", Color(0.28, 0.32, 0.34, 1.0))
		mini_lbl.text = "弹 1  ·  焰 3  ·  速 152"
		card.add_child(mini_lbl)
		_actor_mini_stats.append(mini_lbl)

	# 玩家详细属性悬浮卡（紧跟 4 张选手卡片下方，完全不占用右侧空间）
	if left_panel != null:
		_loadout_card = Panel.new()
		_loadout_card.name = "FloatingLoadoutCard"
		_loadout_card.position = Vector2(2.0, 488.0)
		_loadout_card.size = Vector2(card_w, 174.0)
		_loadout_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left_panel.add_child(_loadout_card)

		var l_title := Label.new()
		l_title.text = "你的属性"
		l_title.position = Vector2(14.0, 10.0)
		l_title.size = Vector2(96.0, 22.0)
		l_title.add_theme_font_override("font", FONT_BOLD)
		l_title.add_theme_font_size_override("font_size", 13)
		l_title.add_theme_color_override("font_color", Color(0.22, 0.26, 0.28, 1.0))
		_loadout_card.add_child(l_title)

		_reparent_stat_value(health_value, _loadout_card, Vector2(116.0, 8.0), Vector2(82.0, 26.0), 16)

		var stat_rows: Array[Array] = [
			["可用 Token", capacity_value, 40.0],
			["爆炸范围", blast_range_value, 72.0],
			["移动速度", move_speed_value, 104.0],
		]
		_loadout_stat_captions.clear()
		for row_item: Array in stat_rows:
			var cap := Label.new()
			cap.text = String(row_item[0])
			cap.position = Vector2(14.0, float(row_item[2]))
			cap.size = Vector2(108.0, 24.0)
			cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cap.add_theme_font_size_override("font_size", 13)
			cap.add_theme_color_override("font_color", Color(0.40, 0.45, 0.46, 1.0))
			_loadout_card.add_child(cap)
			_loadout_stat_captions.append(cap)
			var val_lbl: Label = row_item[1] as Label
			_reparent_stat_value(val_lbl, _loadout_card, Vector2(124.0, float(row_item[2]) - 1.0), Vector2(74.0, 26.0), 17)

		var sep := ColorRect.new()
		sep.position = Vector2(14.0, 134.0)
		sep.size = Vector2(card_w - 28.0, 1.0)
		sep.color = Color(0.86, 0.84, 0.78, 0.85)
		sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_loadout_card.add_child(sep)

		if right_footer != null:
			right_footer.get_parent().remove_child(right_footer)
			_loadout_card.add_child(right_footer)
			right_footer.position = Vector2(10.0, 141.0)
			right_footer.size = Vector2(card_w - 20.0, 24.0)
			right_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			right_footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			right_footer.add_theme_font_override("font", FONT_BOLD)
			right_footer.add_theme_font_size_override("font_size", 11)

		# 紧凑技能与按键胶囊卡（终极技充能条 + 冲刺冷却 + 主技能提示）
		_controls_pill = Panel.new()
		_controls_pill.name = "FloatingControlsPill"
		_controls_pill.position = Vector2(2.0, 668.0)
		_controls_pill.size = Vector2(card_w, 108.0)
		_controls_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		left_panel.add_child(_controls_pill)

		_ult_status_label = Label.new()
		_ult_status_label.name = "UltimateStatusLabel"
		_ult_status_label.text = "★ 终极技 [E] 0%"
		_ult_status_label.position = Vector2(8.0, 5.0)
		_ult_status_label.size = Vector2(card_w - 16.0, 18.0)
		_ult_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ult_status_label.add_theme_font_override("font", FONT_BOLD)
		_ult_status_label.add_theme_font_size_override("font_size", 11)
		_ult_status_label.add_theme_color_override("font_color", Color(0.54, 0.36, 0.16, 1.0))
		_controls_pill.add_child(_ult_status_label)

		_ult_bar = Panel.new()
		_ult_bar.name = "UltimateChargeBar"
		_ult_bar.position = Vector2(14.0, 26.0)
		_ult_bar.size = Vector2(card_w - 28.0, 8.0)
		_ult_bar.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		_ult_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ubg := StyleBoxFlat.new()
		ubg.bg_color = Color(0.91, 0.89, 0.82, 0.96)
		ubg.set_corner_radius_all(4)
		_ult_bar.add_theme_stylebox_override("panel", ubg)
		_controls_pill.add_child(_ult_bar)

		_ult_bar_fill = Panel.new()
		_ult_bar_fill.name = "UltimateChargeFill"
		_ult_bar_fill.position = Vector2.ZERO
		_ult_bar_fill.size = Vector2(0.0, 8.0)
		_ult_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ult_bar_fill_style = StyleBoxFlat.new()
		_ult_bar_fill_style.bg_color = Color(0.95, 0.72, 0.22, 1.0)
		_ult_bar_fill_style.set_corner_radius_all(4)
		_ult_bar_fill.add_theme_stylebox_override("panel", _ult_bar_fill_style)
		_ult_bar.add_child(_ult_bar_fill)

		_dash_status_label = Label.new()
		_dash_status_label.name = "DashStatusLabel"
		_dash_status_label.text = "⚡ 冲刺 [Shift] 就绪"
		_dash_status_label.position = Vector2(8.0, 39.0)
		_dash_status_label.size = Vector2(card_w - 16.0, 18.0)
		_dash_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_dash_status_label.add_theme_font_override("font", FONT_BOLD)
		_dash_status_label.add_theme_font_size_override("font_size", 12)
		_dash_status_label.add_theme_color_override("font_color", Color(0.16, 0.56, 0.34, 1.0))
		_controls_pill.add_child(_dash_status_label)

		var hint_top := Label.new()
		hint_top.text = "WASD 移动 · Q 遥控 · F11 全屏"
		hint_top.position = Vector2(6.0, 61.0)
		hint_top.size = Vector2(card_w - 12.0, 17.0)
		hint_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hint_top.add_theme_font_size_override("font_size", 10)
		hint_top.add_theme_color_override("font_color", Color(0.42, 0.48, 0.48, 1.0))
		_controls_pill.add_child(hint_top)
		_controls_hint_label = hint_top

		if place_control_label != null:
			place_control_label.get_parent().remove_child(place_control_label)
			_controls_pill.add_child(place_control_label)
			place_control_label.position = Vector2(8.0, 81.0)
			place_control_label.size = Vector2(card_w - 16.0, 22.0)
			place_control_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			place_control_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			place_control_label.add_theme_font_override("font", FONT_BOLD)
			place_control_label.add_theme_font_size_override("font_size", 12)
			place_control_label.add_theme_color_override("font_color", Color(0.18, 0.24, 0.24, 1.0))

	# 右上角响应式浮空玻璃信息胶囊（地图名 + 计时 + 一键全屏按钮，自适应任何全屏宽屏比例）
	_top_right_pill = PanelContainer.new()
	_top_right_pill.name = "TopRightPill"
	_top_right_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_top_right_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_top_right_pill.offset_top = 14.0
	_top_right_pill.offset_right = -16.0
	_top_right_pill.offset_left = -336.0
	_top_right_pill.offset_bottom = 56.0
	_top_right_pill.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_top_right_pill)

	var pill_margin := MarginContainer.new()
	pill_margin.mouse_filter = Control.MOUSE_FILTER_PASS
	pill_margin.add_theme_constant_override("margin_left", 14)
	pill_margin.add_theme_constant_override("margin_right", 10)
	pill_margin.add_theme_constant_override("margin_top", 5)
	pill_margin.add_theme_constant_override("margin_bottom", 5)
	_top_right_pill.add_child(pill_margin)

	var pill_row := HBoxContainer.new()
	pill_row.mouse_filter = Control.MOUSE_FILTER_PASS
	pill_row.alignment = BoxContainer.ALIGNMENT_CENTER
	pill_row.add_theme_constant_override("separation", 10)
	pill_margin.add_child(pill_row)

	_theme_dot = Panel.new()
	_theme_dot.custom_minimum_size = Vector2(10.0, 10.0)
	_theme_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_theme_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_child(_theme_dot)

	if mode_label != null:
		mode_label.get_parent().remove_child(mode_label)
		pill_row.add_child(mode_label)
		mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		mode_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mode_label.add_theme_font_override("font", FONT_BOLD)
		mode_label.add_theme_font_size_override("font_size", 14)
		mode_label.add_theme_color_override("font_color", Color(0.18, 0.22, 0.24, 1.0))

	var div1 := ColorRect.new()
	div1.custom_minimum_size = Vector2(1.0, 18.0)
	div1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div1.color = Color(0.80, 0.84, 0.86, 0.90)
	div1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_child(div1)

	if time_value != null:
		time_value.get_parent().remove_child(time_value)
		pill_row.add_child(time_value)
		time_value.custom_minimum_size = Vector2(58.0, 26.0)
		time_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		time_value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		time_value.add_theme_font_override("font", FONT_BOLD)
		time_value.add_theme_font_size_override("font_size", 18)
		time_value.add_theme_color_override("font_color", Color(0.16, 0.20, 0.22, 1.0))

	var div2 := ColorRect.new()
	div2.custom_minimum_size = Vector2(1.0, 18.0)
	div2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	div2.color = Color(0.80, 0.84, 0.86, 0.90)
	div2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill_row.add_child(div2)

	_fullscreen_button = Button.new()
	_fullscreen_button.name = "FullscreenButton"
	_fullscreen_button.text = "全屏"
	_fullscreen_button.focus_mode = Control.FOCUS_NONE
	_fullscreen_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fullscreen_button.custom_minimum_size = Vector2(54.0, 28.0)
	_fullscreen_button.add_theme_font_override("font", FONT_BOLD)
	_fullscreen_button.add_theme_font_size_override("font_size", 12)
	_fullscreen_button.add_theme_color_override("font_color", Color(0.20, 0.26, 0.28, 1.0))
	_fullscreen_button.add_theme_color_override("font_hover_color", Color(0.12, 0.18, 0.20, 1.0))
	_fullscreen_button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
	_fullscreen_button.add_theme_stylebox_override("normal", _make_style(Color(0.92, 0.95, 0.96, 1.0), 10))
	_fullscreen_button.add_theme_stylebox_override("hover", _make_style(Color(0.86, 0.92, 0.94, 1.0), 10))
	_fullscreen_button.add_theme_stylebox_override("pressed", _make_style(Color(0.32, 0.56, 0.48, 1.0), 10))
	_fullscreen_button.pressed.connect(_on_fullscreen_button_pressed)
	_connect_button_sounds(_fullscreen_button)
	pill_row.add_child(_fullscreen_button)


func _reparent_stat_value(lbl: Label, target_parent: Control, pos: Vector2, sz: Vector2, font_sz: int) -> void:
	if lbl == null:
		return
	if lbl.get_parent() != null:
		lbl.get_parent().remove_child(lbl)
	target_parent.add_child(lbl)
	lbl.position = pos
	lbl.size = sz
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", FONT_BOLD)
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_color_override("font_color", Color(0.16, 0.20, 0.22, 1.0))


func _make_floating_card_style(bg: Color, border: Color, border_w: int = 1, radius: int = 16, shadow_sz: int = 7) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.18, 0.22, 0.26, 0.12)
	s.shadow_size = shadow_sz
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s


func _polish_hud_chrome(
	_bar_color: Color = Color(0.24, 0.28, 0.19, 1.0),
	trim_color: Color = Color(0.46, 0.76, 0.44, 1.0)
) -> void:
	_theme_accent_color = trim_color
	# 1. 选手卡片：玩家卡暖奶金描边高亮，其余对手卡纯净白浮雕圆角卡（复刻预览视频现代清爽画风）
	for i: int in range(actor_cards.size()):
		if i == 0:
			actor_cards[i].add_theme_stylebox_override(
				"panel",
				_make_floating_card_style(
					Color(1.0, 0.986, 0.942, 0.97),
					Color(0.88, 0.72, 0.44, 0.96),
					2,
					16,
					8
				)
			)
		else:
			actor_cards[i].add_theme_stylebox_override(
				"panel",
				_make_floating_card_style(
					Color(1.0, 1.0, 1.0, 0.95),
					Color(0.84, 0.88, 0.92, 0.95),
					1,
					16,
					6
				)
			)
	# 2. 玩家属性悬浮卡与按键胶囊
	if _loadout_card != null:
		_loadout_card.add_theme_stylebox_override(
			"panel",
			_make_floating_card_style(
				Color(1.0, 0.992, 0.968, 0.96),
				Color(trim_color.r, trim_color.g, trim_color.b, 0.58),
				2,
				16,
				7
			)
		)
	if _controls_pill != null:
		_controls_pill.add_theme_stylebox_override(
			"panel",
			_make_floating_card_style(
				Color(1.0, 1.0, 1.0, 0.86),
				Color(0.84, 0.88, 0.92, 0.85),
				1,
				14,
				4
			)
		)
	# 3. 右上浮空玻璃胶囊与主题小圆点
	if _top_right_pill != null:
		_top_right_pill.add_theme_stylebox_override(
			"panel",
			_make_floating_card_style(
				Color(1.0, 0.996, 0.988, 0.94),
				Color(trim_color.r, trim_color.g, trim_color.b, 0.55),
				2,
				18,
				8
			)
		)
	if _theme_dot != null:
		_theme_dot.add_theme_stylebox_override("panel", _make_style(trim_color, 5))


func _on_fullscreen_button_pressed() -> void:
	Session.toggle_fullscreen()


func _on_fullscreen_changed(_enabled: bool) -> void:
	_sync_fullscreen_ui()


func _sync_fullscreen_ui() -> void:
	var fs: bool = Session.is_fullscreen()
	if _fullscreen_button != null:
		_fullscreen_button.text = "窗口" if fs else "全屏"
	if _pause_fullscreen_check != null:
		_pause_fullscreen_check.set_pressed_no_signal(fs)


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
		badge.position = Vector2(170.0, 9.0)
		badge.custom_minimum_size = Vector2(32.0, 21.0)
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
	for index: int in range(actor_cards.size()):
		actor_cards[index].visible = index < _actors.size()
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
	_sync_ranking_heading()
	_refresh_player_state(1.0)


func set_king_of_garden_system(king_sys: KingOfGardenSystem) -> void:
	_king_system = king_sys
	_sync_ranking_heading()
	_refresh_player_state(1.0)


func rebind_active_player(new_player: Player) -> void:
	if new_player == null:
		return
	_player = new_player
	_refresh_player_state(1.0)


func set_player2(p2: Player) -> void:
	_player2 = p2
	if _player2 != null and actor_cards.size() >= 2:
		var card2: Panel = actor_cards[1]
		var badge2: Label = card2.get_node_or_null("Player2Tag") as Label
		if badge2 == null:
			badge2 = Label.new()
			badge2.name = "Player2Tag"
			badge2.text = "2P"
			badge2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge2.position = Vector2(158.0, 8.0)
			badge2.size = Vector2(34.0, 20.0)
			badge2.add_theme_font_override("font", FONT_BOLD)
			badge2.add_theme_font_size_override("font_size", 12)
			badge2.add_theme_color_override("font_color", Color(1.0, 0.99, 0.95, 1.0))
			var b2_st := StyleBoxFlat.new()
			b2_st.bg_color = Color(0.18, 0.56, 0.90, 0.96)
			b2_st.set_corner_radius_all(8)
			badge2.add_theme_stylebox_override("normal", b2_st)
			card2.add_child(badge2)
		badge2.visible = true
		if _controls_hint_label != null:
			_controls_hint_label.text = (
				"1P: WASD+空格  |  2P: 方向键+回车"
				if _sky_drop != null
				else "1P: WASD+E/Q  |  2P: 方向键+回车+O/P"
			)
	_refresh_player_state(1.0)


func set_boss_raid_system(boss_sys: BossRaidSystem) -> void:
	_boss_raid = boss_sys
	_boss_trail_ratio = 1.0
	if _boss_bar_panel != null:
		_boss_bar_panel.visible = _boss_raid != null and _boss_raid.is_active()
	_sync_ranking_heading()
	_refresh_boss_hp_bar(0.0)
	_refresh_player_state(1.0)


func _build_boss_hp_bar() -> void:
	_boss_bar_panel = PanelContainer.new()
	_boss_bar_panel.name = "BossHpBarPanel"
	_boss_bar_panel.visible = false
	_boss_bar_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_bar_panel.offset_left = 258.0
	_boss_bar_panel.offset_right = -396.0
	_boss_bar_panel.offset_top = 10.0
	_boss_bar_panel.offset_bottom = 66.0
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.975, 0.93, 0.96)
	st.border_color = Color(0.84, 0.26, 0.24, 0.96)
	st.set_border_width_all(2)
	st.set_corner_radius_all(16)
	st.shadow_color = Color(0.24, 0.10, 0.08, 0.22)
	st.shadow_size = 10
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 7
	_boss_bar_panel.add_theme_stylebox_override("panel", st)
	add_child(_boss_bar_panel)

	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 4)
	_boss_bar_panel.add_child(vbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	vbox.add_child(top_row)

	_boss_name_label = Label.new()
	_boss_name_label.name = "BossNameLabel"
	_boss_name_label.text = "BOSS"
	_boss_name_label.add_theme_font_override("font", FONT_BOLD)
	_boss_name_label.add_theme_font_size_override("font_size", 15)
	_boss_name_label.add_theme_color_override("font_color", Color(0.56, 0.12, 0.12, 1.0))
	top_row.add_child(_boss_name_label)

	_boss_phase_label = Label.new()
	_boss_phase_label.name = "BossPhaseLabel"
	_boss_phase_label.text = "第一阶段"
	_boss_phase_label.add_theme_font_override("font", FONT_BOLD)
	_boss_phase_label.add_theme_font_size_override("font_size", 12)
	_boss_phase_label.add_theme_color_override("font_color", Color(0.82, 0.36, 0.12, 1.0))
	top_row.add_child(_boss_phase_label)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(sp)

	_boss_hp_label = Label.new()
	_boss_hp_label.name = "BossHpLabel"
	_boss_hp_label.text = "%d / %d" % [Constants.BOSS_RAID_MAX_HP, Constants.BOSS_RAID_MAX_HP]
	_boss_hp_label.add_theme_font_override("font", FONT_BOLD)
	_boss_hp_label.add_theme_font_size_override("font_size", 14)
	_boss_hp_label.add_theme_color_override("font_color", Color(0.24, 0.16, 0.12, 1.0))
	top_row.add_child(_boss_hp_label)

	_boss_hp_bg = Panel.new()
	_boss_hp_bg.name = "BossHpBarBg"
	_boss_hp_bg.custom_minimum_size = Vector2(200.0, 14.0)
	_boss_hp_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_st := StyleBoxFlat.new()
	bg_st.bg_color = Color(0.24, 0.14, 0.14, 0.88)
	bg_st.set_corner_radius_all(7)
	_boss_hp_bg.add_theme_stylebox_override("panel", bg_st)
	vbox.add_child(_boss_hp_bg)

	_boss_hp_trail = Panel.new()
	_boss_hp_trail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hp_trail.add_theme_stylebox_override("panel", _make_style(Color(1.0, 0.86, 0.42, 0.92), 7))
	_boss_hp_bg.add_child(_boss_hp_trail)

	_boss_hp_fill = Panel.new()
	_boss_hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_hp_fill_style = _make_style(Color(0.92, 0.26, 0.24, 1.0), 7)
	_boss_hp_fill.add_theme_stylebox_override("panel", _boss_hp_fill_style)
	_boss_hp_bg.add_child(_boss_hp_fill)


func _refresh_boss_hp_bar(delta: float) -> void:
	if _boss_bar_panel == null or _boss_raid == null or not _boss_raid.is_active():
		if _boss_bar_panel != null:
			_boss_bar_panel.visible = false
		return
	_boss_bar_panel.visible = true
	var ratio: float = _boss_raid.get_hp_ratio()
	if delta > 0.0:
		_boss_trail_ratio = lerpf(_boss_trail_ratio, ratio, clampf(delta * 4.5, 0.0, 1.0))
		if _boss_trail_ratio < ratio:
			_boss_trail_ratio = ratio
	else:
		_boss_trail_ratio = ratio
	if _boss_name_label != null:
		_boss_name_label.text = "★ " + _boss_raid.boss_name
	if _boss_phase_label != null:
		_boss_phase_label.text = _boss_raid.get_phase_label()
	if _boss_hp_label != null:
		_boss_hp_label.text = "%d / %d" % [_boss_raid.current_hp, _boss_raid.max_hp]
	if _boss_hp_bg != null and _boss_hp_fill != null and _boss_hp_trail != null:
		var bw: float = _boss_hp_bg.size.x
		var bh: float = _boss_hp_bg.size.y
		_boss_hp_trail.size = Vector2(bw * _boss_trail_ratio, bh)
		_boss_hp_fill.size = Vector2(bw * ratio, bh)
		if _boss_hp_fill_style != null:
			_boss_hp_fill_style.bg_color = (
				Color(0.92, 0.26, 0.24, 1.0)
				if _boss_raid.phase == 1
				else (Color(0.96, 0.48, 0.16, 1.0) if _boss_raid.phase == 2 else Color(0.84, 0.16, 0.42, 1.0))
			)


func set_sky_drop_system(
	sky_drop: SkyDropSystem,
	factions: Array[StringName] = [],
	player_faction: StringName = &""
) -> void:
	_sky_drop = sky_drop
	_sky_drop_factions = factions.duplicate()
	if _sky_drop_factions.is_empty():
		for i: int in range(mini(_actors.size(), actor_cards.size())):
			var fid: StringName = _actors[i].character_id
			if not _sky_drop_factions.has(fid):
				_sky_drop_factions.append(fid)
	_player_faction_id = player_faction if player_faction != &"" else (_player.character_id if _player != null else FALLBACK_CHARACTER_ID)
	if _sky_drop != null and _loadout_stat_captions.size() >= 2:
		_loadout_stat_captions[0].text = "阵营存活"
		_loadout_stat_captions[1].text = "下波倒计时"
	if _sky_drop != null and _controls_hint_label != null:
		_controls_hint_label.text = "WASD 移动 · 空格跨空跳 · F11 全屏"
	_sync_ranking_heading()
	_refresh_player_state(1.0)


func _count_faction_alive(faction_id: StringName) -> int:
	var count: int = 0
	for a: Player in _actors:
		if a != null and is_instance_valid(a) and a.alive and a.character_id == faction_id:
			count += 1
	return count


func _sync_ranking_heading() -> void:
	var heading: Label = get_node_or_null("LeftPanel/PlayersHeading") as Label
	if heading != null:
		if _sky_drop != null:
			heading.text = "阵营存活  /  FACTIONS"
		elif _boss_raid != null:
			heading.text = "讨伐小队  /  RAID SQUAD"
		elif _gold_rush != null or _king_system != null:
			heading.text = "实时排行  /  RANKING"
		else:
			heading.text = "选手  /  PLAYERS"


func _build_damage_vignette() -> void:
	_damage_vignette = Control.new()
	_damage_vignette.name = "DamageVignette"
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.z_index = 40
	_damage_vignette.draw.connect(_draw_damage_vignette)
	add_child(_damage_vignette)


func flash_damage_vignette() -> void:
	_damage_flash_alpha = 0.42
	if _damage_vignette != null:
		_damage_vignette.queue_redraw()


func _draw_damage_vignette() -> void:
	if _damage_vignette == null or _damage_flash_alpha <= 0.005:
		return
	var sz: Vector2 = _damage_vignette.size
	var band: float = 28.0
	var col := Color(0.95, 0.24, 0.24, _damage_flash_alpha)
	_damage_vignette.draw_rect(Rect2(0.0, 0.0, sz.x, band), col, true)
	_damage_vignette.draw_rect(Rect2(0.0, sz.y - band, sz.x, band), col, true)
	_damage_vignette.draw_rect(Rect2(0.0, band, band, sz.y - band * 2.0), col, true)
	_damage_vignette.draw_rect(Rect2(sz.x - band, band, band, sz.y - band * 2.0), col, true)


func set_map_info(info: Dictionary) -> void:
	var english_name: String = str(info.get("english_name", "")).strip_edges()
	var display_name: String = str(info.get("display_name", "")).strip_edges()
	if english_name.is_empty() or display_name.is_empty():
		return
	arena_label.text = english_name.to_upper()
	if _boss_raid != null:
		if _actors.size() == 1:
			mode_label.text = "%s · 单挑Boss" % display_name
		elif _actors.size() < 4:
			mode_label.text = "%s · %d人Boss" % [display_name, _actors.size()]
		else:
			mode_label.text = "%s · Boss突袭" % display_name
	elif _gold_rush != null:
		mode_label.text = "%s · 双人淘金" % display_name if (_player2 != null and _actors.size() == 2) else "%s · 淘金战" % display_name
	elif _king_system != null:
		mode_label.text = "%s · 双人王座" % display_name if (_player2 != null and _actors.size() == 2) else "%s · 王座战" % display_name
	elif _sky_drop != null:
		mode_label.text = "%s · 落板求生" % display_name
	else:
		if _player2 != null and _actors.size() == 2:
			mode_label.text = "%s · 双人1v1" % display_name
		elif _player2 != null:
			mode_label.text = "%s · 双人%d人战" % [display_name, _actors.size()]
		elif _actors.size() < 4:
			mode_label.text = "%s · %d人战" % [display_name, _actors.size()]
		else:
			mode_label.text = display_name
	var bar_val: Variant = info.get("hud_bar_color")
	var trim_val: Variant = info.get("hud_trim_color")
	if bar_val is Color and trim_val is Color:
		_polish_hud_chrome(bar_val as Color, trim_val as Color)


func set_remaining_time(seconds: float) -> void:
	var whole_seconds: int = maxi(0, ceili(seconds))
	var minutes: int = floori(whole_seconds / 60.0)
	var remainder: int = whole_seconds % 60
	time_value.text = "%02d:%02d" % [minutes, remainder]
	if seconds <= Constants.SUDDEN_DEATH_START_SECONDS:
		time_value.add_theme_color_override("font_color", Color(0.86, 0.28, 0.20, 1.0))
	else:
		time_value.add_theme_color_override("font_color", Color(0.16, 0.20, 0.22, 1.0))


func set_elapsed_time(seconds: float, sudden_death_active: bool = false) -> void:
	var whole_seconds: int = maxi(0, floori(seconds))
	var minutes: int = floori(whole_seconds / 60.0)
	var remainder: int = whole_seconds % 60
	time_value.text = "%02d:%02d" % [minutes, remainder]
	if sudden_death_active:
		time_value.add_theme_color_override("font_color", Color(0.86, 0.28, 0.20, 1.0))
	else:
		time_value.add_theme_color_override("font_color", Color(0.16, 0.20, 0.22, 1.0))


func show_sudden_death_banner() -> void:
	show_event_banner("决战时刻 · 落石缩圈！", Color(0.96, 0.56, 0.42, 0.94))


func show_event_banner(text: String, bg_color: Color = Color(0.96, 0.56, 0.42, 0.94)) -> void:
	if _sudden_death_banner == null:
		return
	var banner_label: Label = _sudden_death_banner.get_node_or_null("Margin/BannerLabel") as Label
	if banner_label != null:
		banner_label.text = text
	var top_y: float = 72.0 if (_sky_drop != null or _boss_raid != null) else 18.0
	_sudden_death_banner.offset_top = top_y
	_sudden_death_banner.offset_bottom = top_y + 44.0
	_sudden_death_banner.offset_left = -90.0 if _sky_drop != null else -80.0
	_sudden_death_banner.offset_right = 310.0 if _sky_drop != null else 300.0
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
	_event_status_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_event_status_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_event_status_pill.offset_top = 64.0
	_event_status_pill.offset_right = -16.0
	_event_status_pill.offset_left = -256.0
	_event_status_pill.offset_bottom = 96.0
	_event_status_pill.custom_minimum_size = Vector2(210.0, 32.0)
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
	_countdown_panel.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_panel.custom_minimum_size = Vector2(220.0, 108.0)
	_countdown_panel.offset_left = 10.0
	_countdown_panel.offset_right = 230.0
	_countdown_panel.offset_top = -54.0
	_countdown_panel.offset_bottom = 54.0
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
	_sudden_death_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_sudden_death_banner.offset_left = -80.0
	_sudden_death_banner.offset_right = 300.0
	_sudden_death_banner.offset_top = 18.0
	_sudden_death_banner.offset_bottom = 62.0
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
	var score_sys: Node = _gold_rush if _gold_rush != null else (_king_system if _king_system != null else _boss_raid)
	if score_sys == null:
		_result_leaderboard.visible = false
		if _result_portrait != null:
			_result_portrait.custom_minimum_size = Vector2(190.0, 190.0)
		return

	_result_leaderboard.visible = true
	if _result_portrait != null:
		_result_portrait.custom_minimum_size = Vector2(116.0, 116.0)

	var ranked: Array[Player] = (
		_boss_raid.get_ranked_heroes()
		if _boss_raid != null
		else (_gold_rush.get_ranked_actors() if _gold_rush != null else _king_system.get_ranked_actors())
	)
	for rank_idx: int in range(ranked.size()):
		var actor: Player = ranked[rank_idx]
		var info: Dictionary = CharacterCatalog.get_info(actor.character_id)
		var display_name: String = str(info.get("display_name", String(actor.character_id)))
		var is_player_row: bool = actor == _player or actor == _player2
		var score_val: int = (
			_boss_raid.get_damage_for(actor)
			if _boss_raid != null
			else (_gold_rush.get_score(actor) if _gold_rush != null else _king_system.get_score(actor))
		)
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
		var tag_suffix: String = (
			"（1P）" if (actor == _player and _player2 != null)
			else ("（2P）" if (actor == _player2 and _player2 != null) else ("（你）" if actor == _player else ""))
		)
		name_lbl.text = display_name + tag_suffix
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
		if _boss_raid != null:
			var r_cnt: int = _boss_raid.get_rescues_for(actor)
			score_lbl.text = "%d 伤害%s" % [score_val, " · 救%d" % r_cnt if r_cnt > 0 else ""]
		else:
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
	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = maxf(_damage_flash_alpha - delta * 1.45, 0.0)
		if _damage_vignette != null:
			_damage_vignette.queue_redraw()
	if result_visible and _result_focus_delay > 0.0:
		_result_focus_delay = maxf(_result_focus_delay - delta, 0.0)
		if _result_focus_delay == 0.0 and _restart_button != null:
			_restart_button.grab_focus()
	_refresh_boss_hp_bar(delta)
	_refresh_player_state(delta)


func _refresh_player_state(delta: float = 0.0) -> void:
	if _player == null:
		return
	if _sky_drop != null:
		var my_alive: int = _count_faction_alive(_player_faction_id)
		health_value.text = "%d / %d" % [_player.health, _player.max_health]
		capacity_value.text = "%d / %d" % [my_alive, Constants.SKY_DROP_SQUAD_SIZE]
		blast_range_value.text = "%.1fs" % _sky_drop.next_wave_in
		move_speed_value.text = str(roundi(_player.get_current_speed()))
		if right_footer != null:
			right_footer.text = (
				"✦ 操控 #%d · 倒计时瞬隐 1/3 浮板" % _player.squad_index
				if my_alive > 0
				else "✦ 本方阵营已全员阵亡"
			)
			right_footer.add_theme_color_override("font_color", Color(0.18, 0.48, 0.72, 1.0))
		if _ult_bar != null and _ult_bar_fill != null and _ult_status_label != null:
			var solid_ratio: float = clampf(float(_sky_drop.get_solid_cells().size()) / 195.0, 0.0, 1.0)
			_ult_bar_fill.size = Vector2(_ult_bar.size.x * solid_ratio, _ult_bar.size.y)
			_ult_status_label.text = "✦ 剩余浮板 %d / 195" % _sky_drop.get_solid_cells().size()
			_ult_status_label.add_theme_color_override("font_color", Color(0.16, 0.44, 0.68, 1.0))
			if _ult_bar_fill_style != null:
				_ult_bar_fill_style.bg_color = Color(0.32, 0.72, 0.96, 1.0)
		if _dash_status_label != null:
			if my_alive <= 0 or not _player.alive:
				_dash_status_label.text = "⚡ 阵营全灭"
				_dash_status_label.add_theme_color_override("font_color", Color(0.56, 0.58, 0.58, 1.0))
			elif _player.jump_active:
				_dash_status_label.text = "★ 跨空跳跃中!"
				_dash_status_label.add_theme_color_override("font_color", Color(0.12, 0.64, 0.48, 1.0))
			elif _player.jump_cooldown_remaining > 0.05:
				_dash_status_label.text = "★ 跨空跳跃 %.1fs" % _player.jump_cooldown_remaining
				_dash_status_label.add_theme_color_override("font_color", Color(0.76, 0.46, 0.20, 1.0))
			else:
				_dash_status_label.text = "★ 跨空跳跃 [Space] 就绪"
				_dash_status_label.add_theme_color_override("font_color", Color(0.14, 0.56, 0.72, 1.0))
		if place_control_label != null:
			place_control_label.text = "SPACE 跨空跳跃  ESC 暂停"
		_refresh_actor_cards(delta)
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
		if _player.magnet_remaining > 0.0:
			badges.append("磁吸")
		if _player.remote_charges > 0:
			badges.append("遥控×%d[Q]" % _player.remote_charges)
		if not badges.is_empty():
			right_footer.text = "★ " + " · ".join(badges)
			right_footer.add_theme_color_override("font_color", Color(0.76, 0.28, 0.48, 1.0))
		else:
			right_footer.text = "盲盒 / 遥控 / 摊位特惠 / 激光·寒冰·炎爆"
			right_footer.add_theme_color_override("font_color", Color(0.42, 0.5, 0.41, 1.0))
	if _ult_bar != null and _ult_bar_fill != null and _ult_status_label != null:
		var ratio: float = clampf(_player.get_ultimate_ratio(), 0.0, 1.0)
		var pct: int = clampi(roundi(ratio * 100.0), 0, 100)
		_ult_bar_fill.size = Vector2(_ult_bar.size.x * ratio, _ult_bar.size.y)
		var p_info: Dictionary = CharacterCatalog.get_info(_player.character_id)
		var ult_name: String = String(p_info.get("ultimate_name", "终极技"))
		if _player.is_ultimate_ready():
			_ult_status_label.text = "★ [E] %s 就绪!" % ult_name
			_ult_status_label.add_theme_color_override("font_color", Color(0.78, 0.36, 0.10, 1.0))
			if _ult_bar_fill_style != null:
				_ult_bar_fill_style.bg_color = Color(0.98, 0.62, 0.18, 1.0)
		else:
			_ult_status_label.text = "★ %s [E] %d%%" % [ult_name, pct]
			_ult_status_label.add_theme_color_override("font_color", Color(0.46, 0.40, 0.32, 1.0))
			if _ult_bar_fill_style != null:
				_ult_bar_fill_style.bg_color = Color(0.92, 0.76, 0.34, 1.0)
	if _dash_status_label != null:
		if not _player.alive:
			_dash_status_label.text = "⚡ 冲刺 待复活"
			_dash_status_label.add_theme_color_override("font_color", Color(0.56, 0.58, 0.58, 1.0))
		elif _player.dash_cooldown_remaining > 0.05:
			_dash_status_label.text = "⚡ 冲刺 [Shift] %.1fs" % _player.dash_cooldown_remaining
			_dash_status_label.add_theme_color_override("font_color", Color(0.76, 0.46, 0.20, 1.0))
		else:
			_dash_status_label.text = "⚡ 冲刺 [Shift] 就绪"
			_dash_status_label.add_theme_color_override("font_color", Color(0.16, 0.56, 0.34, 1.0))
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
	if _sky_drop != null and not _sky_drop_factions.is_empty():
		var f_count: int = mini(_sky_drop_factions.size(), actor_cards.size())
		for c_i: int in range(actor_cards.size()):
			actor_cards[c_i].visible = c_i < f_count
		var squad_sz: int = Constants.SKY_DROP_SQUAD_SIZE
		for index: int in range(f_count):
			var fid: StringName = _sky_drop_factions[index]
			var alive_cnt: int = _count_faction_alive(fid)
			var is_player_faction: bool = fid == _player_faction_id
			if alive_cnt <= 0:
				actor_cards[index].modulate = Color(1.0, 1.0, 1.0, 0.45)
			elif is_player_faction and _player != null and _player.invincible_remaining > 0.0 and int(_player.invincible_remaining * 10.0) % 2 == 0:
				actor_cards[index].modulate = Color(1.0, 0.94, 0.76, 0.85)
			else:
				actor_cards[index].modulate = Color.WHITE
			if alive_cnt <= 0:
				actor_statuses[index].text = "全员阵亡 · 阵营出局"
			elif is_player_faction:
				actor_statuses[index].text = (
					"接管保护 · 操控 #%d" % _player.squad_index
					if (_player != null and _player.invincible_remaining > 0.0)
					else "你的阵营 · 操控 #%d" % (_player.squad_index if _player != null else 1)
				)
			elif LlmBrain.is_slot_api_ready(fid):
				actor_statuses[index].text = "🧠 " + LlmBrain.get_slot_short_model_label(fid)
			else:
				actor_statuses[index].text = "AI 阵营（%s）" % Session.get_bot_difficulty_label()
			var hearts: Array = actor_hearts[index]
			for heart_index: int in range(hearts.size()):
				var heart: TextureRect = hearts[heart_index] as TextureRect
				heart.visible = heart_index < squad_sz
				heart.texture = HEART_FULL if heart_index < alive_cnt else HEART_EMPTY
			if index < _actor_mini_stats.size():
				var mini_lbl: Label = _actor_mini_stats[index]
				if alive_cnt <= 0:
					mini_lbl.text = "存活 0 / %d · 已淘汰" % squad_sz
				else:
					mini_lbl.text = "存活 %d / %d 人 · 1命制" % [alive_cnt, squad_sz]
			if index < _actor_rank_badges.size():
				_actor_rank_badges[index].visible = false
			if index < _actor_card_slot_ys.size():
				actor_cards[index].position.y = _actor_card_slot_ys[index]
		return

	var ranked_order: Array[Player] = []
	if _gold_rush != null:
		ranked_order = _gold_rush.get_ranked_actors()
	elif _king_system != null:
		ranked_order = _king_system.get_ranked_actors()
	var card_count: int = mini(_actors.size(), actor_cards.size())
	for c_i: int in range(actor_cards.size()):
		actor_cards[c_i].visible = c_i < card_count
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
		elif _king_system != null:
			var kpts: int = _king_system.get_score(actor)
			var kmult: String = " ×2" if _king_system.double_points_active else ""
			if not actor.alive:
				var kr_sec: int = maxi(1, ceili(_king_system.get_respawn_remaining(actor)))
				actor_statuses[index].text = "复活 %ds · %d 分" % [kr_sec, kpts]
			else:
				var lead_icon: String = "👑 " if _king_system.get_leader() == actor else "王座 "
				actor_statuses[index].text = "%s%d 分%s" % [lead_icon, kpts, kmult]
		elif _boss_raid != null:
			var dmg_val: int = _boss_raid.get_damage_for(actor)
			if _boss_raid.is_actor_downed(actor):
				var down_s: float = _boss_raid.get_downed_remaining(actor)
				actor_statuses[index].text = "倒地待救 %.1fs" % down_s
			elif actor == _player2:
				actor_statuses[index].text = "2P 队友 · %d 伤害" % dmg_val
			elif index == 0:
				actor_statuses[index].text = "1P 队长 · %d 伤害" % dmg_val if _player2 != null else "合作讨伐 · %d 伤害" % dmg_val
			elif actor is Bot and (actor as Bot).llm_active:
				actor_statuses[index].text = "🧠 %s · %d" % [(actor as Bot).llm_model_label, dmg_val]
			else:
				actor_statuses[index].text = "AI 队友 · %d 伤害" % dmg_val
		elif not actor.alive:
			actor_statuses[index].text = "幽灵复仇中" if actor.is_ghost else "已淘汰"
		elif index == 0:
			actor_statuses[index].text = ("1P 无敌保护中" if actor.invincible_remaining > 0.0 else "1P 对战中") if _player2 != null else ("无敌保护中" if actor.invincible_remaining > 0.0 else "已加入对局")
		elif actor == _player2:
			actor_statuses[index].text = "2P 无敌保护中" if actor.invincible_remaining > 0.0 else "2P 玩家对局中"
		elif actor is Bot and (actor as Bot).llm_active:
			actor_statuses[index].text = (actor as Bot).get_llm_hud_label()
		else:
			actor_statuses[index].text = "AI（%s）· 对局中" % Session.get_bot_difficulty_label()
		var is_llm_line: bool = actor_statuses[index].text.begins_with("🧠")
		actor_statuses[index].add_theme_font_size_override("font_size", 10 if is_llm_line else 11)
		actor_statuses[index].add_theme_color_override(
			"font_color",
			Color(0.14, 0.46, 0.76, 1.0) if is_llm_line else Color(0.42, 0.48, 0.46, 1.0)
		)
		var hearts: Array = actor_hearts[index]
		for heart_index: int in range(hearts.size()):
			var heart: TextureRect = hearts[heart_index] as TextureRect
			heart.visible = heart_index < actor.max_health
			heart.texture = HEART_FULL if heart_index < actor.health else HEART_EMPTY
		if index < _actor_mini_stats.size():
			var mini_lbl: Label = _actor_mini_stats[index]
			if not actor.alive:
				mini_lbl.text = "幽灵巡游中" if actor.is_ghost else "本局已退场"
			elif _sky_drop != null:
				mini_lbl.text = "剩余 %d 命  ·  速 %d" % [
					actor.health,
					roundi(actor.get_current_speed()),
				]
			else:
				mini_lbl.text = "弹 %d  ·  焰 %d  ·  速 %d" % [
					actor.token_capacity,
					actor.blast_range,
					roundi(actor.get_current_speed()),
				]

		# 积分模式实时排行：谁积分高，名片平滑滑移到更靠上的名次槽位并展示金/银/铜徽章。
		if index < _actor_card_slot_ys.size():
			var rank_slot: int = index
			if (_gold_rush != null or _king_system != null) and not ranked_order.is_empty():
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
	_result_layer.layer = 25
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

	var restart_row := HBoxContainer.new()
	restart_row.name = "RestartButtonRow"
	restart_row.alignment = BoxContainer.ALIGNMENT_CENTER
	restart_row.add_theme_constant_override("separation", 14)
	content.add_child(restart_row)

	_restart_button = Button.new()
	_restart_button.name = "RestartButton"
	_restart_button.text = "再来一局"
	_restart_button.custom_minimum_size = Vector2(184.0, 52.0)
	_restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_restart_button.add_theme_font_size_override("font_size", 19)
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
	restart_row.add_child(_restart_button)

	_random_restart_button = Button.new()
	_random_restart_button.name = "RandomRestartButton"
	_random_restart_button.text = "✦ 随机地图再来一局"
	_random_restart_button.custom_minimum_size = Vector2(246.0, 52.0)
	_random_restart_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_random_restart_button.add_theme_font_size_override("font_size", 19)
	_random_restart_button.add_theme_color_override("font_color", Color(0.28, 0.16, 0.04))
	_random_restart_button.add_theme_color_override("font_hover_color", Color(0.28, 0.16, 0.04))
	_random_restart_button.add_theme_color_override("font_focus_color", Color(0.28, 0.16, 0.04))
	_random_restart_button.add_theme_color_override("font_pressed_color", Color(1.0, 0.98, 0.90))
	_random_restart_button.add_theme_stylebox_override("normal", _make_style(Color(0.96, 0.79, 0.36), 10))
	_random_restart_button.add_theme_stylebox_override("hover", _make_style(Color(0.99, 0.86, 0.52), 10))
	_random_restart_button.add_theme_stylebox_override("pressed", _make_style(Color(0.62, 0.38, 0.08), 10))
	_random_restart_button.add_theme_stylebox_override("focus", _make_style(Color(1.0, 0.91, 0.66), 10))
	_random_restart_button.pressed.connect(_on_random_map_restart_button_pressed)
	_connect_button_sounds(_random_restart_button)
	restart_row.add_child(_random_restart_button)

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
	_pause_layer.layer = 20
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

	var toggle_row := HBoxContainer.new()
	toggle_row.alignment = BoxContainer.ALIGNMENT_CENTER
	toggle_row.add_theme_constant_override("separation", 36)
	content.add_child(toggle_row)

	_mute_check = CheckBox.new()
	_mute_check.name = "MuteCheck"
	_mute_check.text = "静音"
	_mute_check.button_pressed = Session.muted
	_mute_check.add_theme_font_size_override("font_size", 18)
	_mute_check.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	_mute_check.toggled.connect(_on_mute_toggled)
	_connect_button_sounds(_mute_check)
	toggle_row.add_child(_mute_check)

	_pause_fullscreen_check = CheckBox.new()
	_pause_fullscreen_check.name = "FullscreenCheck"
	_pause_fullscreen_check.text = "全屏（F11）"
	_pause_fullscreen_check.button_pressed = Session.is_fullscreen()
	_pause_fullscreen_check.add_theme_font_size_override("font_size", 18)
	_pause_fullscreen_check.add_theme_color_override("font_color", Color(0.12, 0.27, 0.2))
	_pause_fullscreen_check.toggled.connect(_on_pause_fullscreen_toggled)
	_connect_button_sounds(_pause_fullscreen_check)
	toggle_row.add_child(_pause_fullscreen_check)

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
	if _pause_fullscreen_check != null:
		_pause_fullscreen_check.set_pressed_no_signal(Session.is_fullscreen())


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


func _on_pause_fullscreen_toggled(value: bool) -> void:
	Session.set_fullscreen(value)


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


func _on_random_map_restart_button_pressed() -> void:
	if _return_requested:
		return
	_return_requested = true
	set_pause_visible(false)
	random_map_restart_requested.emit()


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