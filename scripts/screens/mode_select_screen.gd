class_name ModeSelectScreen
extends Control

const TITLE_SCENE_PATH: String = "res://scenes/screens/title_screen.tscn"
const CHARACTER_SCENE_PATH: String = "res://scenes/screens/character_select_screen.tscn"

const INK: Color = Color(1.0, 0.98, 0.93, 1.0)
const TEXT_BRIGHT: Color = Color(0.18, 0.14, 0.11, 1.0)
const TEXT_MINT: Color = Color(0.38, 0.32, 0.27, 1.0)
const TEXT_MUTED: Color = Color(0.48, 0.42, 0.36, 1.0)
const CARD_CREAM: Color = Color(1.0, 0.992, 0.972, 0.96)
const CARD_BORDER_IDLE: Color = Color(0.86, 0.79, 0.67, 0.92)
const CTA_BURGUNDY: Color = Color(0.71, 0.27, 0.21, 1.0)
const CTA_BURGUNDY_HOVER: Color = Color(0.80, 0.33, 0.25, 1.0)
const GRASS: Color = Color(0.32, 0.68, 0.42, 1.0)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const TEX_BOMB: Texture2D = preload("res://art/bombs/token_black_01.png")
const TEX_COIN: Texture2D = preload("res://art/pickups/token_coin.png")
const TEX_SLAB: Texture2D = preload("res://art/tiles/sky_slab_01.png")
const TEX_CRACK: Texture2D = preload("res://art/gimmicks/sky_crack_heavy.png")
const TEX_CROWN_STAR: Texture2D = preload("res://art/pickups/pickup_mystery.png")
const TEX_BOSS_BEHEMOTH: Texture2D = preload("res://art/bosses/boss_compute_behemoth.png")

const MODE_DEFS: Array[Dictionary] = [
	{
		"id": &"survival",
		"title": "经典生存战",
		"badge": "2~4人混战 · 经典规则",
		"tags": ["放置炸弹", "终极技", "幽灵复仇"],
		"description": "经典 Token 花园炸弹对战，拆箱拾取强力道具与角色专属大招，淘汰全部对手笑到最后。",
		"accent": Color(0.28, 0.68, 0.42, 1.0),
		"accent_secondary": Color(0.24, 0.78, 0.84, 1.0),
		"cta_hint": "下一步：选择角色  →",
		"highlight_tag": "",
	},
	{
		"id": &"gold_rush",
		"title": "淘金狂欢 90s",
		"badge": "90秒限时 · 积分冲榜",
		"tags": ["1命速战", "3s复活", "双倍冲刺"],
		"description": "炸箱夺金币、淘汰抢赏分！节奏紧凑不怕出局，最后 20 秒全图双倍积分冲刺决出金王。",
		"accent": Color(0.86, 0.58, 0.16, 1.0),
		"accent_secondary": Color(0.98, 0.78, 0.26, 1.0),
		"cta_hint": "下一步：选择角色  →",
		"highlight_tag": "",
	},
	{
		"id": &"king_of_garden",
		"title": "王座争夺 90s",
		"badge": "90秒限时 · 占点连霸",
		"tags": ["王座轮换", "占点得分", "斩首赏金"],
		"description": "抢占发光花园王座区域稳收连霸积分，击败领跑者触发高额赏金，正面硬碰硬团战抢点！",
		"accent": Color(0.56, 0.34, 0.78, 1.0),
		"accent_secondary": Color(0.84, 0.44, 0.74, 1.0),
		"cta_hint": "下一步：选择角色  →",
		"highlight_tag": "",
	},
	{
		"id": &"sky_drop",
		"title": "落板求生 · 16人阵营战",
		"badge": "16人 4大阵营 · 每形象4人",
		"tags": ["1命零炸弹", "倒计时瞬隐1/3", "空格跨空跳跃"],
		"description": "16人全开阔浮空大逃杀！从五位伙伴中集结 4 大阵营各派 4 人，倒计时归零瞬间永久消失现存 1/3 地板，无路按空格跨越；阵亡随机接管同形象队友！",
		"accent": Color(0.20, 0.56, 0.88, 1.0),
		"accent_secondary": Color(0.32, 0.82, 0.94, 1.0),
		"cta_hint": "下一步：选择阵营  →",
		"highlight_tag": "★ 热门派对",
	},
	{
		"id": &"boss_raid",
		"title": "Boss 合作突袭 · 强化PVE",
		"badge": "1~4人自选阵容 · 高压讨伐巨型 Boss",
		"tags": ["无友伤可救援", "多波弹幕与狙击矩阵", "踢弹合体与大招破甲"],
		"description": "单人硬核或联手好友/AI（可自选机器人数量）对抗地图中央强化巨型 Boss（失控算力巨兽 / 愤怒雪人王）！躲避连环螺旋弹幕、狙击扇射与双环震荡，齐心破甲通关！",
		"accent": Color(0.82, 0.24, 0.28, 1.0),
		"accent_secondary": Color(0.98, 0.62, 0.22, 1.0),
		"cta_hint": "下一步：组建讨伐小队  →",
		"highlight_tag": "★ 高压 PVE",
	},
]

var _selected_id: StringName = Session.DEFAULT_GAME_MODE
var _hovered_id: StringName = &""
var _navigating: bool = false
var _backdrop: PastelGardenBackdrop = null
var _mode_cards: Dictionary = {}
var _mode_buttons: Dictionary = {}
var _card_holos: Dictionary = {}
var _card_selected_labels: Dictionary = {}
var _p1_mode_button: Button = null
var _p2_mode_button: Button = null
var _back_button: Button = null
var _next_button: Button = null
var _summary_label: Label = null
var _next_hovered: bool = false


func _ready() -> void:
	_selected_id = Session.game_mode if Session.is_valid_game_mode(Session.game_mode) else Session.DEFAULT_GAME_MODE
	_mount_backdrop()
	_build_ui()
	_refresh_cards(false)
	if _next_button != null:
		_next_button.grab_focus()


func _process(delta: float) -> void:
	var lerp_t: float = clampf(delta * 10.0, 0.0, 1.0)
	for def: Dictionary in MODE_DEFS:
		var id: StringName = def["id"] as StringName
		var card: PanelContainer = _mode_cards.get(id) as PanelContainer
		if card == null:
			continue
		card.pivot_offset = card.size * 0.5
		var is_sel: bool = id == _selected_id
		var is_hov: bool = id == _hovered_id
		var tgt_scale: Vector2 = Vector2(1.018, 1.018) if is_sel else (Vector2(1.010, 1.010) if is_hov else Vector2.ONE)
		card.scale = card.scale.lerp(tgt_scale, lerp_t)
	if _next_button != null:
		_next_button.pivot_offset = _next_button.size * 0.5
		_next_button.scale = _next_button.scale.lerp(
			Vector2(1.04, 1.04) if _next_hovered else Vector2.ONE,
			lerp_t
		)


func _unhandled_input(event: InputEvent) -> void:
	if _navigating:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()
		return
	var idx: int = _get_mode_index(_selected_id)
	if event.is_action_pressed(&"ui_right"):
		_select_mode(MODE_DEFS[(idx + 1) % MODE_DEFS.size()]["id"] as StringName)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_left"):
		_select_mode(MODE_DEFS[(idx - 1 + MODE_DEFS.size()) % MODE_DEFS.size()]["id"] as StringName)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_up"):
		_select_mode(MODE_DEFS[(idx + 2) % MODE_DEFS.size()]["id"] as StringName)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_on_next_pressed()
		get_viewport().set_input_as_handled()


func _get_mode_index(id: StringName) -> int:
	for i: int in range(MODE_DEFS.size()):
		if MODE_DEFS[i]["id"] == id:
			return i
	return 0


func _get_mode_def(id: StringName) -> Dictionary:
	for def: Dictionary in MODE_DEFS:
		if def["id"] == id:
			return def
	return MODE_DEFS[0]


func _mount_backdrop() -> void:
	_backdrop = PastelGardenBackdrop.new()
	_backdrop.name = "PastelGardenBackdrop"
	add_child(_backdrop)
	move_child(_backdrop, 0)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.name = "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.name = "Layout"
	layout.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_theme_constant_override("separation", 18)
	margin.add_child(layout)

	# 顶部标题区
	var header := VBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 4)
	layout.add_child(header)

	var crumb := Label.new()
	crumb.name = "Crumb"
	crumb.text = "✦  TOKEN 花园  /  模式选择  ·  方向键或鼠标切换  ✦"
	crumb.add_theme_font_override("font", FONT_BOLD)
	crumb.add_theme_font_size_override("font_size", 14)
	crumb.add_theme_color_override("font_color", Color(0.64, 0.34, 0.22, 1.0))
	header.add_child(crumb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 16)
	header.add_child(title_row)

	var title := Label.new()
	title.name = "Title"
	title.text = "选择游玩模式"
	title.add_theme_font_override("font", FONT_BOLD)
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.11, 0.31, 0.21, 1.0))
	title.add_theme_color_override("font_shadow_color", Color(1.0, 0.99, 0.94, 0.85))
	title.add_theme_constant_override("shadow_offset_y", 2)
	title_row.add_child(title)

	var step_pill := PanelContainer.new()
	step_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sp_st := StyleBoxFlat.new()
	sp_st.bg_color = Color(1.0, 0.99, 0.95, 0.92)
	sp_st.border_color = Color(0.84, 0.76, 0.62, 0.90)
	sp_st.set_border_width_all(1)
	sp_st.set_corner_radius_all(14)
	sp_st.content_margin_left = 14
	sp_st.content_margin_right = 14
	sp_st.content_margin_top = 6
	sp_st.content_margin_bottom = 6
	step_pill.add_theme_stylebox_override("panel", sp_st)
	var step_lbl := Label.new()
	step_lbl.text = "步骤 1 / 3  ·  选模式  →  选角色/阵营  →  选地图"
	step_lbl.add_theme_font_override("font", FONT_BOLD)
	step_lbl.add_theme_font_size_override("font_size", 13)
	step_lbl.add_theme_color_override("font_color", TEXT_MINT)
	step_pill.add_child(step_lbl)
	title_row.add_child(step_pill)

	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(header_spacer)

	# 顶部右侧：单人 1P / 双人同屏 2P 一键切换胶囊
	var player_toggle_box := PanelContainer.new()
	player_toggle_box.name = "PlayerCountToggle"
	player_toggle_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pt_st := StyleBoxFlat.new()
	pt_st.bg_color = Color(1.0, 0.99, 0.95, 0.95)
	pt_st.border_color = Color(0.84, 0.76, 0.62, 0.92)
	pt_st.set_border_width_all(2)
	pt_st.set_corner_radius_all(18)
	pt_st.content_margin_left = 6
	pt_st.content_margin_right = 6
	pt_st.content_margin_top = 5
	pt_st.content_margin_bottom = 5
	player_toggle_box.add_theme_stylebox_override("panel", pt_st)
	var pt_row := HBoxContainer.new()
	pt_row.add_theme_constant_override("separation", 6)
	player_toggle_box.add_child(pt_row)

	_p1_mode_button = Button.new()
	_p1_mode_button.name = "SoloModeButton"
	_p1_mode_button.text = "单人 1P"
	_p1_mode_button.custom_minimum_size = Vector2(96.0, 34.0)
	_p1_mode_button.focus_mode = Control.FOCUS_NONE
	_p1_mode_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_p1_mode_button.pressed.connect(_set_two_player.bind(false))
	_p1_mode_button.mouse_entered.connect(_play_hover)
	pt_row.add_child(_p1_mode_button)

	_p2_mode_button = Button.new()
	_p2_mode_button.name = "TwoPlayerModeButton"
	_p2_mode_button.text = "★ 双人同屏 2P"
	_p2_mode_button.custom_minimum_size = Vector2(138.0, 34.0)
	_p2_mode_button.focus_mode = Control.FOCUS_NONE
	_p2_mode_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_p2_mode_button.pressed.connect(_set_two_player.bind(true))
	_p2_mode_button.mouse_entered.connect(_play_hover)
	pt_row.add_child(_p2_mode_button)
	title_row.add_child(player_toggle_box)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = "五大派对玩法全面支持单人 1P / 双人同屏 2P：经典混战、淘金王座、16人落板求生，以及全新 4人 Boss 合作突袭！"
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", TEXT_MINT)
	header.add_child(subtitle)

	# 中部 3+2 平衡模式卡片区（上排 3 张经典/限时，下排 2 张旗舰派对/PVE 宽卡）
	var rows := VBoxContainer.new()
	rows.name = "ModeGrid"
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 16)
	layout.add_child(rows)

	var top_row := HBoxContainer.new()
	top_row.name = "TopModeRow"
	top_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	top_row.size_flags_stretch_ratio = 0.94
	top_row.add_theme_constant_override("separation", 16)
	rows.add_child(top_row)

	var bottom_row := HBoxContainer.new()
	bottom_row.name = "BottomModeRow"
	bottom_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bottom_row.size_flags_stretch_ratio = 1.06
	bottom_row.add_theme_constant_override("separation", 20)
	rows.add_child(bottom_row)

	_mode_cards.clear()
	_mode_buttons.clear()
	_card_holos.clear()
	_card_selected_labels.clear()

	for idx: int in range(MODE_DEFS.size()):
		var def: Dictionary = MODE_DEFS[idx]
		var is_compact: bool = idx < 3
		var card: PanelContainer = _create_mode_card(def, is_compact)
		if is_compact:
			top_row.add_child(card)
		else:
			bottom_row.add_child(card)

	# 底部操作栏
	var actions := HBoxContainer.new()
	actions.name = "Actions"
	actions.add_theme_constant_override("separation", 16)
	layout.add_child(actions)

	_back_button = Button.new()
	_back_button.name = "BackButton"
	_back_button.text = "←  返回主菜单"
	_back_button.custom_minimum_size = Vector2(188.0, 56.0)
	_back_button.focus_mode = Control.FOCUS_NONE
	_back_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_back_button.pressed.connect(_on_back_pressed)
	_back_button.mouse_entered.connect(_play_hover)
	actions.add_child(_back_button)

	_summary_label = Label.new()
	_summary_label.name = "ModeSummaryLabel"
	_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_summary_label.add_theme_font_override("font", FONT_BOLD)
	_summary_label.add_theme_font_size_override("font_size", 15)
	_summary_label.add_theme_color_override("font_color", TEXT_MINT)
	actions.add_child(_summary_label)

	_next_button = Button.new()
	_next_button.name = "NextButton"
	_next_button.text = "下一步：选择角色  →"
	_next_button.custom_minimum_size = Vector2(264.0, 58.0)
	_next_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_next_button.pressed.connect(_on_next_pressed)
	_next_button.mouse_entered.connect(func() -> void:
		_next_hovered = true
		_play_hover()
	)
	_next_button.mouse_exited.connect(func() -> void: _next_hovered = false)
	actions.add_child(_next_button)

	_style_buttons()


func _create_mode_card(def: Dictionary, compact: bool = false) -> PanelContainer:
	var id: StringName = def["id"] as StringName
	var accent: Color = def["accent"] as Color

	var card := PanelContainer.new()
	card.name = "ModeCard_" + String(id)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.mouse_entered.connect(_on_card_hover.bind(id, true))
	card.mouse_exited.connect(_on_card_hover.bind(id, false))
	card.gui_input.connect(_on_card_gui_input.bind(id))

	var inner_margin := MarginContainer.new()
	inner_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_margin.add_theme_constant_override("margin_left", 16 if compact else 22)
	inner_margin.add_theme_constant_override("margin_right", 16 if compact else 22)
	inner_margin.add_theme_constant_override("margin_top", 14 if compact else 16)
	inner_margin.add_theme_constant_override("margin_bottom", 14 if compact else 16)
	card.add_child(inner_margin)

	var body := HBoxContainer.new()
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 14 if compact else 18)
	inner_margin.add_child(body)

	# 左侧模式精致插画徽章框
	var art_box := PanelContainer.new()
	var box_sz: float = 82.0 if compact else 112.0
	art_box.custom_minimum_size = Vector2(box_sz, box_sz)
	art_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art_st := StyleBoxFlat.new()
	art_st.bg_color = Color(0.99, 0.98, 0.94, 0.98).lerp(accent, 0.14)
	art_st.border_color = accent.lightened(0.18)
	art_st.set_border_width_all(2)
	art_st.set_corner_radius_all(18 if compact else 20)
	art_box.add_theme_stylebox_override("panel", art_st)
	body.add_child(art_box)

	var emblem := Control.new()
	var emb_sz: float = 72.0 if compact else 100.0
	emblem.custom_minimum_size = Vector2(emb_sz, emb_sz)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	emblem.draw.connect(_draw_mode_emblem.bind(emblem, id, accent))
	art_box.add_child(emblem)

	# 右侧文字信息栏
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6 if compact else 8)
	body.add_child(col)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_theme_constant_override("separation", 8)
	col.add_child(top_row)

	var name_lbl := Label.new()
	name_lbl.text = String(def["title"])
	name_lbl.add_theme_font_override("font", FONT_BOLD)
	name_lbl.add_theme_font_size_override("font_size", 19 if compact else 22)
	name_lbl.add_theme_color_override("font_color", accent.darkened(0.32) if (id == &"sky_drop" or id == &"boss_raid") else TEXT_BRIGHT)
	name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(name_lbl)

	var hl_tag: String = String(def.get("highlight_tag", ""))
	if not hl_tag.is_empty():
		var hl_pill := PanelContainer.new()
		hl_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hl_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var hs := StyleBoxFlat.new()
		hs.bg_color = accent
		hs.set_corner_radius_all(10)
		hs.content_margin_left = 10
		hs.content_margin_right = 10
		hs.content_margin_top = 3
		hs.content_margin_bottom = 3
		hl_pill.add_theme_stylebox_override("panel", hs)
		var hl_lbl := Label.new()
		hl_lbl.text = hl_tag
		hl_lbl.add_theme_font_override("font", FONT_BOLD)
		hl_lbl.add_theme_font_size_override("font_size", 12)
		hl_lbl.add_theme_color_override("font_color", INK)
		hl_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hl_pill.add_child(hl_lbl)
		top_row.add_child(hl_pill)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(spacer)

	var sel_lbl := Label.new()
	sel_lbl.text = ""
	sel_lbl.add_theme_font_override("font", FONT_BOLD)
	sel_lbl.add_theme_font_size_override("font_size", 14)
	sel_lbl.add_theme_color_override("font_color", accent.darkened(0.24))
	sel_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(sel_lbl)
	_card_selected_labels[id] = sel_lbl

	var badge_lbl := Label.new()
	badge_lbl.text = String(def["badge"])
	badge_lbl.add_theme_font_override("font", FONT_BOLD)
	badge_lbl.add_theme_font_size_override("font_size", 14)
	badge_lbl.add_theme_color_override("font_color", accent.darkened(0.18))
	badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(badge_lbl)

	var desc_lbl := Label.new()
	desc_lbl.text = String(def["description"])
	desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc_lbl.add_theme_font_size_override("font_size", 14)
	desc_lbl.add_theme_color_override("font_color", TEXT_MINT)
	desc_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(desc_lbl)

	# 底部规则标签胶囊行
	var tag_row := HBoxContainer.new()
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_theme_constant_override("separation", 8)
	col.add_child(tag_row)

	for tag_str: String in (def["tags"] as Array):
		var tag_pill := PanelContainer.new()
		tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ts := StyleBoxFlat.new()
		ts.bg_color = Color(0.97, 0.95, 0.90, 0.96).lerp(accent, 0.08)
		ts.border_color = accent.lightened(0.32)
		ts.set_border_width_all(1)
		ts.set_corner_radius_all(9)
		ts.content_margin_left = 9
		ts.content_margin_right = 9
		ts.content_margin_top = 3
		ts.content_margin_bottom = 3
		tag_pill.add_theme_stylebox_override("panel", ts)
		var tl := Label.new()
		tl.text = "· " + tag_str
		tl.add_theme_font_override("font", FONT_BOLD)
		tl.add_theme_font_size_override("font_size", 12)
		tl.add_theme_color_override("font_color", TEXT_BRIGHT)
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.add_child(tl)
		tag_row.add_child(tag_pill)

	# 隐藏语义按钮，供键盘/自动化测试触发一致的 pressed 信号
	var hidden_btn := Button.new()
	hidden_btn.name = "ModeButton_" + String(id)
	hidden_btn.visible = false
	hidden_btn.pressed.connect(_select_mode.bind(id))
	card.add_child(hidden_btn)
	_mode_buttons[id] = hidden_btn

	# 全息柔光边框层
	var holo := HoloCardFx.new()
	holo.name = "HoloCardFx"
	holo.accent_color = accent
	card.add_child(holo)
	_card_holos[id] = holo
	_mode_cards[id] = card
	return card


func _draw_mode_emblem(canvas: Control, mode_id: StringName, accent: Color) -> void:
	var c: Vector2 = canvas.size * 0.5
	var sc: float = clampf(minf(canvas.size.x, canvas.size.y) / 100.0, 0.62, 1.0)
	canvas.draw_set_transform(c, 0.0, Vector2(sc, sc))
	c = Vector2.ZERO
	match mode_id:
		&"survival":
			canvas.draw_circle(c, 42.0, Color(accent.r, accent.g, accent.b, 0.16))
			canvas.draw_arc(c, 36.0, 0.0, TAU, 28, Color(accent.r, accent.g, accent.b, 0.45), 2.2, true)
			canvas.draw_texture_rect(TEX_BOMB, Rect2(c - Vector2(30.0, 30.0), Vector2(60.0, 60.0)), false)
		&"gold_rush":
			canvas.draw_circle(c, 42.0, Color(1.0, 0.84, 0.30, 0.22))
			canvas.draw_texture_rect(TEX_COIN, Rect2(c - Vector2(30.0, 26.0), Vector2(44.0, 44.0)), false)
			canvas.draw_texture_rect(TEX_COIN, Rect2(c - Vector2(12.0, 14.0), Vector2(48.0, 48.0)), false)
		&"king_of_garden":
			canvas.draw_circle(c, 42.0, Color(accent.r, accent.g, accent.b, 0.18))
			canvas.draw_arc(c, 35.0, 0.0, TAU, 24, Color(0.98, 0.78, 0.26, 0.85), 3.0, true)
			var pts: PackedVector2Array = PackedVector2Array([
				c + Vector2(-24.0, 14.0),
				c + Vector2(-28.0, -14.0),
				c + Vector2(-10.0, -2.0),
				c + Vector2(0.0, -22.0),
				c + Vector2(10.0, -2.0),
				c + Vector2(28.0, -14.0),
				c + Vector2(24.0, 14.0),
			])
			canvas.draw_colored_polygon(pts, Color(0.98, 0.78, 0.24, 1.0))
			canvas.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.64, 0.38, 0.08, 0.95), 2.2, true)
			canvas.draw_circle(c + Vector2(0.0, -24.0), 4.2, Color(1.0, 0.94, 0.56))
		&"sky_drop":
			# 晴空云海 + 断开的浮空石板 + 跨空虚线跳跃弧 + 4大阵营色彩圆点
			canvas.draw_rect(Rect2(c - Vector2(42.0, 42.0), Vector2(84.0, 84.0)), Color(0.56, 0.82, 0.98, 0.42), true)
			var s: float = 32.0
			var r_left := Rect2(c + Vector2(-38.0, -4.0), Vector2(s, s))
			var r_right := Rect2(c + Vector2(6.0, -4.0), Vector2(s, s))
			# 中间云海空洞白雾
			canvas.draw_circle(c + Vector2(0.0, 14.0), 10.0, Color(1.0, 1.0, 1.0, 0.78))
			canvas.draw_circle(c + Vector2(-9.0, 20.0), 7.5, Color(1.0, 1.0, 1.0, 0.65))
			canvas.draw_texture_rect(TEX_SLAB, r_left, false)
			canvas.draw_texture_rect(TEX_SLAB, r_right, false)
			# 跨空跳跃虚线抛物弧 + 对岸落点准星
			var jp0: Vector2 = r_left.get_center()
			var jp1: Vector2 = r_right.get_center()
			var jmid: Vector2 = (jp0 + jp1) * 0.5 + Vector2(0.0, -34.0)
			for di: int in range(1, 7):
				var u: float = float(di) / 7.0
				var dp: Vector2 = jp0.lerp(jmid, u).lerp(jmid.lerp(jp1, u), u)
				canvas.draw_circle(dp, 3.0, Color(0.18, 0.78, 0.54, 0.95))
			canvas.draw_arc(jp1, 8.5, 0.0, TAU, 18, Color(0.18, 0.78, 0.54, 0.95), 2.2, true)
			# 4 阵营代表色徽章点
			var f_cols: Array[Color] = [
				Color(0.95, 0.54, 0.32),
				Color(0.68, 0.50, 0.95),
				Color(0.96, 0.76, 0.24),
				Color(0.28, 0.54, 0.94),
			]
			for i: int in range(4):
				var px: float = c.x - 27.0 + float(i) * 18.0
				canvas.draw_circle(Vector2(px, c.y + 39.0), 5.5, Color(1.0, 1.0, 1.0, 0.92))
				canvas.draw_circle(Vector2(px, c.y + 39.0), 4.0, f_cols[i])
		&"boss_raid":
			# 巨型 Boss 讨伐徽章：红金危险光环 + 失控算力巨兽剪影 + 迷你红血条
			canvas.draw_circle(c, 42.0, Color(0.94, 0.28, 0.24, 0.18))
			canvas.draw_arc(c, 39.0, 0.0, TAU, 28, Color(0.96, 0.56, 0.22, 0.78), 2.6, true)
			canvas.draw_texture_rect(TEX_BOSS_BEHEMOTH, Rect2(c - Vector2(36.0, 40.0), Vector2(72.0, 72.0)), false)
			var hp_bg := Rect2(c + Vector2(-30.0, 32.0), Vector2(60.0, 8.0))
			canvas.draw_rect(hp_bg, Color(0.24, 0.12, 0.10, 0.85), true)
			canvas.draw_rect(Rect2(hp_bg.position + Vector2(1.5, 1.5), Vector2(44.0, 5.0)), Color(0.96, 0.28, 0.24, 1.0), true)


func _on_card_hover(id: StringName, entered: bool) -> void:
	var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
	if entered:
		_hovered_id = id
		_play_hover()
		if holo != null:
			holo.hovered = true
		_apply_backdrop_theme(id)
	else:
		if _hovered_id == id:
			_hovered_id = &""
		if holo != null:
			holo.hovered = false
		_apply_backdrop_theme(_selected_id)


func _on_card_gui_input(event: InputEvent, id: StringName) -> void:
	if _navigating:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if mb.double_click and id == _selected_id:
				_on_next_pressed()
			else:
				_select_mode(id)


func _select_mode(id: StringName) -> void:
	if _navigating or not Session.is_valid_game_mode(id):
		return
	var changed: bool = id != _selected_id
	_selected_id = id
	Session.set_game_mode(_selected_id)
	if changed:
		Audio.play_sfx(&"ui_confirm")
	_refresh_cards(changed)


func _refresh_cards(emit_pulse: bool = true) -> void:
	for def: Dictionary in MODE_DEFS:
		var id: StringName = def["id"] as StringName
		var accent: Color = def["accent"] as Color
		var selected: bool = id == _selected_id
		var card: PanelContainer = _mode_cards.get(id) as PanelContainer
		if card != null:
			card.add_theme_stylebox_override("panel", _make_card_style(accent, selected))
		var sel_lbl: Label = _card_selected_labels.get(id) as Label
		if sel_lbl != null:
			sel_lbl.text = "✦ 已选择" if selected else ""
		var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
		if holo != null:
			holo.active = selected
			holo.accent_color = accent
		if selected and emit_pulse and _backdrop != null and card != null:
			_backdrop.trigger_pulse(card.global_position + card.size * 0.5, accent)

	var active_def: Dictionary = _get_mode_def(_selected_id)
	var player_tag: String = "双人同屏 2P" if Session.two_player_enabled else "单人 1P"
	if _summary_label != null:
		_summary_label.text = "当前模式：%s（%s）  ·  %s" % [String(active_def["title"]), player_tag, String(active_def["badge"])]
	if _next_button != null:
		_next_button.text = String(active_def["cta_hint"])
	_refresh_player_toggle_styles()
	_apply_backdrop_theme(_selected_id)


func _set_two_player(enabled: bool) -> void:
	if _navigating:
		return
	if Session.two_player_enabled != enabled:
		Audio.play_sfx(&"ui_confirm")
	Session.set_two_player_enabled(enabled)
	_refresh_cards(false)


func _refresh_player_toggle_styles() -> void:
	var is_2p: bool = Session.two_player_enabled
	if _p1_mode_button != null:
		_style_toggle_btn(_p1_mode_button, not is_2p, GRASS)
	if _p2_mode_button != null:
		_style_toggle_btn(_p2_mode_button, is_2p, Color(0.18, 0.56, 0.88, 1.0))


func _style_toggle_btn(btn: Button, active: bool, accent: Color) -> void:
	btn.add_theme_font_override("font", FONT_BOLD)
	btn.add_theme_font_size_override("font_size", 14)
	var bg: Color = accent if active else Color(0.95, 0.92, 0.86, 0.92)
	var border: Color = accent.darkened(0.16) if active else Color(0.84, 0.78, 0.68, 0.80)
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(13)
	btn.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = bg.lightened(0.08)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", st)
	var fg: Color = INK if active else TEXT_MINT
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)


func _apply_backdrop_theme(id: StringName) -> void:
	if _backdrop == null:
		return
	var def: Dictionary = _get_mode_def(id)
	_backdrop.set_theme_accent(def["accent"] as Color, def["accent_secondary"] as Color)


func _style_buttons() -> void:
	if _back_button != null:
		_back_button.add_theme_font_override("font", FONT_BOLD)
		_back_button.add_theme_font_size_override("font_size", 19)
		_back_button.add_theme_stylebox_override(
			"normal",
			_make_action_style(CARD_CREAM, CARD_BORDER_IDLE, 20, Color(0.26, 0.20, 0.14, 0.12), 8)
		)
		_back_button.add_theme_stylebox_override(
			"hover",
			_make_action_style(Color(1.0, 0.99, 0.96, 1.0), Color(0.76, 0.52, 0.40, 0.92), 20, Color(0.32, 0.22, 0.14, 0.18), 10)
		)
		_back_button.add_theme_stylebox_override(
			"pressed",
			_make_action_style(Color(0.95, 0.91, 0.85, 1.0), CARD_BORDER_IDLE, 20, Color(0.20, 0.16, 0.12, 0.10), 4)
		)
		_back_button.add_theme_color_override("font_color", TEXT_BRIGHT)
		_back_button.add_theme_color_override("font_hover_color", CTA_BURGUNDY)
		_back_button.add_theme_color_override("font_pressed_color", CTA_BURGUNDY)

	if _next_button != null:
		_next_button.add_theme_font_override("font", FONT_BOLD)
		_next_button.add_theme_font_size_override("font_size", 21)
		_next_button.add_theme_stylebox_override(
			"normal",
			_make_action_style(CTA_BURGUNDY, Color(0.96, 0.85, 0.62, 0.96), 24, Color(0.38, 0.14, 0.10, 0.30), 14)
		)
		_next_button.add_theme_stylebox_override(
			"hover",
			_make_action_style(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 24, Color(0.50, 0.20, 0.14, 0.38), 18)
		)
		_next_button.add_theme_stylebox_override(
			"focus",
			_make_action_style(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 24, Color(0.50, 0.20, 0.14, 0.38), 18)
		)
		_next_button.add_theme_stylebox_override(
			"pressed",
			_make_action_style(CTA_BURGUNDY.darkened(0.12), Color(0.90, 0.76, 0.56, 0.95), 24, Color(0.28, 0.10, 0.08, 0.24), 8)
		)
		_next_button.add_theme_color_override("font_color", INK)
		_next_button.add_theme_color_override("font_hover_color", INK)
		_next_button.add_theme_color_override("font_focus_color", INK)
		_next_button.add_theme_color_override("font_pressed_color", INK)


func _make_action_style(
	bg: Color, border: Color, radius: int, shadow_col: Color, shadow_sz: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	style.shadow_color = shadow_col
	style.shadow_size = shadow_sz
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = true
	return style


func _make_card_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(22)
	style.set_border_width_all(3)
	style.anti_aliasing = true
	if selected:
		style.bg_color = Color(1.0, 0.996, 0.985, 0.99).lerp(accent, 0.07)
		style.border_color = accent.darkened(0.10)
		style.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
		style.shadow_size = 16
		style.shadow_offset = Vector2(0, 5)
	else:
		style.bg_color = CARD_CREAM
		style.border_color = CARD_BORDER_IDLE
		style.shadow_color = Color(0.26, 0.20, 0.14, 0.10)
		style.shadow_size = 6
		style.shadow_offset = Vector2(0, 2)
	return style


func _on_back_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	_change_scene(TITLE_SCENE_PATH)


func _on_next_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	Session.set_game_mode(_selected_id)
	_change_scene(CHARACTER_SCENE_PATH)


func _change_scene(path: String) -> void:
	var error: int = get_tree().change_scene_to_file(path)
	if error != OK:
		_navigating = false
		push_error("场景切换失败：%s（错误码 %d）" % [path, error])


func _play_hover() -> void:
	Audio.play_sfx(&"ui_hover")
