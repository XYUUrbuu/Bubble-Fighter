class_name MapSelectScreen
extends Control

const MODE_SELECT_SCENE_PATH: String = "res://scenes/screens/mode_select_screen.tscn"
const CHARACTER_SCENE_PATH: String = "res://scenes/screens/character_select_screen.tscn"
const MATCH_SCENE_PATH: String = "res://scenes/main.tscn"

const MAP_IDS: Array[StringName] = [
	&"garden_arena",
	&"rose_corridor",
	&"terraced_nursery",
	&"starleaf_plaza",
	&"newyear_fair",
	&"christmas_town",
]

const INK: Color = Color(1.0, 0.98, 0.93, 1.0)
const TEXT_BRIGHT: Color = Color(0.18, 0.14, 0.11, 1.0)
const TEXT_MINT: Color = Color(0.38, 0.32, 0.27, 1.0)
const TEXT_MUTED: Color = Color(0.48, 0.42, 0.36, 1.0)
const CARD_CREAM: Color = Color(1.0, 0.992, 0.972, 0.96)
const CARD_BORDER_IDLE: Color = Color(0.86, 0.79, 0.67, 0.92)
const CTA_BURGUNDY: Color = Color(0.71, 0.27, 0.21, 1.0)
const CTA_BURGUNDY_HOVER: Color = Color(0.80, 0.33, 0.25, 1.0)
const GRASS: Color = Color(0.32, 0.68, 0.42, 1.0)
const GRASS_HOVER: Color = Color(0.40, 0.76, 0.50, 1.0)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

const FEATURE_ICONS: Dictionary = {
	Grid.GimmickType.PORTAL: preload("res://art/ui/ui_icon_portal.png"),
	Grid.GimmickType.GATE: preload("res://art/ui/ui_icon_gate.png"),
	Grid.GimmickType.CONVEYOR: preload("res://art/ui/ui_icon_conveyor.png"),
	Grid.GimmickType.BOOST_PAD: preload("res://art/ui/ui_icon_boost.png"),
	Grid.GimmickType.SPRING_PAD: preload("res://art/ui/ui_icon_spring.png"),
	Grid.GimmickType.CHARGE_SHRINE: preload("res://art/ui/ui_icon_shrine.png"),
	Grid.GimmickType.BOMB_TURRET: preload("res://art/ui/ui_icon_turret.png"),
	Grid.GimmickType.WIND_MILL: preload("res://art/ui/ui_icon_windmill.png"),
	Grid.GimmickType.FORTUNE_GONG: preload("res://art/ui/ui_icon_gong.png"),
	Grid.GimmickType.FROST_TOTEM: preload("res://art/ui/ui_icon_frost.png"),
}

const FEATURE_LABELS: Dictionary = {
	Grid.GimmickType.PORTAL: "传送门",
	Grid.GimmickType.GATE: "定时滑门",
	Grid.GimmickType.CONVEYOR: "传送带",
	Grid.GimmickType.BOOST_PAD: "加速板",
	Grid.GimmickType.SPRING_PAD: "暖阳弹跳蘑菇台",
	Grid.GimmickType.CHARGE_SHRINE: "星叶灵光充能塔",
	Grid.GimmickType.BOMB_TURRET: "蔷薇花瓣炮台",
	Grid.GimmickType.WIND_MILL: "青瓷清风风车亭",
	Grid.GimmickType.FORTUNE_GONG: "福运金锣鼓楼",
	Grid.GimmickType.FROST_TOTEM: "寒霜雪晶冰塔",
}

const MAP_SHORT_DESCRIPTIONS: Dictionary = {
	&"garden_arena": "专属暖阳弹跳蘑菇台，越障飞跃 3 格或凌空弹射飞弹。",
	&"rose_corridor": "专属蔷薇花瓣炮台配传送滑门，穿门自瞄炮击压制长廊。",
	&"terraced_nursery": "专属青瓷清风风车亭卷风吹弹，接力双线传送带奇袭。",
	&"starleaf_plaza": "专属星叶灵光充能塔秒充大招，满能赐圣盾与磁吸祝福。",
	&"newyear_fair": "专属福运金锣鼓楼音波震弹吸红包，点亮中庭爆竹齐鸣。",
	&"christmas_town": "专属寒霜雪晶冰塔四向冰封波，配 16 格冰道与巨雪球。",
}

const MAP_TAGS: Dictionary = {
	&"garden_arena": "✦ 弹跳奇袭",
	&"rose_corridor": "✦ 炮台滑门",
	&"terraced_nursery": "✦ 清风传带",
	&"starleaf_plaza": "✦ 星晶充能",
	&"newyear_fair": "✦ 金锣爆竹",
	&"christmas_town": "✦ 寒霜雪镇",
}

const MAP_THEME_COLORS: Dictionary = {
	&"garden_arena": [Color(0.38, 0.92, 0.56), Color(0.24, 0.78, 0.84)],
	&"rose_corridor": [Color(0.95, 0.44, 0.68), Color(0.66, 0.36, 0.92)],
	&"terraced_nursery": [Color(0.30, 0.88, 0.78), Color(0.56, 0.92, 0.46)],
	&"starleaf_plaza": [Color(0.48, 0.66, 0.98), Color(0.78, 0.54, 0.98)],
	&"newyear_fair": [Color(0.92, 0.28, 0.22), Color(0.98, 0.74, 0.22)],
	&"christmas_town": [Color(0.26, 0.62, 0.92), Color(0.86, 0.28, 0.32)],
}

@onready var _cards: Dictionary = {
	&"garden_arena": %MapCard_garden_arena,
	&"rose_corridor": %MapCard_rose_corridor,
	&"terraced_nursery": %MapCard_terraced_nursery,
	&"starleaf_plaza": %MapCard_starleaf_plaza,
	&"newyear_fair": %MapCard_newyear_fair,
	&"christmas_town": %MapCard_christmas_town,
}
@onready var _panorama_panel: PanelContainer = %PanoramaPanel
@onready var _panorama_preview_holder: PanelContainer = %PanoramaPreviewHolder
@onready var _panorama_preview: MapPreview = %PanoramaPreview
@onready var _panorama_title: Label = %PanoramaTitle
@onready var _panorama_english: Label = %PanoramaEnglish
@onready var _panorama_tag: Label = %PanoramaTag
@onready var _panorama_landmark: Label = %PanoramaLandmark
@onready var _panorama_feature_row: HBoxContainer = %PanoramaFeatureRow
@onready var _panorama_footer: PanelContainer = %PanoramaFooter
@onready var _panorama_description: Label = %PanoramaDescription
@onready var _panorama_hint: Label = %PanoramaHint
@onready var _character_name: Label = %CharacterName
@onready var _character_portrait: TextureRect = %CharacterPortrait
@onready var _back_button: Button = %BackButton
@onready var _start_button: Button = %StartButton

var _selected_id: StringName = &""
var _navigating: bool = false
var _difficulty_buttons: Dictionary = {}
var _difficulty_group: HBoxContainer = null
var _bot_count_buttons: Dictionary = {}
var _bot_count_group: HBoxContainer = null
var _mode_badge_label: Label = null
var _mode_switch_button: Button = null
var _llm_config_button: Button = null
var _llm_modal: LlmConfigModal = null
var _card_holos: Dictionary = {}
var _map_features_cache: Dictionary = {}
var _backdrop: PastelGardenBackdrop = null
var _start_hovered: bool = false


func _ready() -> void:
	_mount_backdrop()
	_setup_panorama_panel()
	_build_cards()
	_selected_id = _initial_selection()
	_refresh_cards(false)
	_refresh_character()
	_build_bot_count_selector()
	_build_difficulty_selector()
	_build_mode_badge()
	_apply_random_layout_hint()
	_style_buttons()
	_back_button.pressed.connect(_on_back_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	_back_button.mouse_entered.connect(_play_hover)
	_start_button.mouse_entered.connect(func() -> void:
		_start_hovered = true
		_play_hover()
	)
	_start_button.mouse_exited.connect(func() -> void: _start_hovered = false)


func _process(delta: float) -> void:
	_start_button.pivot_offset = _start_button.size * 0.5
	_start_button.scale = _start_button.scale.lerp(
		Vector2(1.04, 1.04) if _start_hovered else Vector2.ONE,
		clampf(delta * 10.0, 0.0, 1.0),
	)


func _mount_backdrop() -> void:
	for legacy_name: String in ["Background", "GreenBlobTopRight", "GreenBlobBottomLeft"]:
		var legacy: Control = get_node_or_null(legacy_name) as Control
		if legacy != null:
			legacy.visible = false

	_backdrop = PastelGardenBackdrop.new()
	_backdrop.name = "PastelGardenBackdrop"
	add_child(_backdrop)
	move_child(_backdrop, 0)

	var title: Label = get_node_or_null("Margin/Layout/Header/HeaderRow/TitleLabel") as Label
	if title != null:
		title.add_theme_font_size_override("font_size", 34)
		title.add_theme_color_override("font_color", Color(0.11, 0.31, 0.21, 1.0))
		title.add_theme_color_override("font_shadow_color", Color(1.0, 0.99, 0.94, 0.85))
		title.add_theme_constant_override("shadow_offset_y", 2)

	var role_caption: Label = get_node_or_null("Margin/Layout/Header/HeaderRow/CharacterBlock/RoleCaption") as Label
	if role_caption != null:
		role_caption.text = "✦ 所属阵营" if Session.is_sky_drop_mode() else "✦ 出战"
		role_caption.add_theme_font_override("font", FONT_BOLD)
		role_caption.add_theme_font_size_override("font_size", 14)
		role_caption.add_theme_color_override("font_color", TEXT_MUTED)


func _apply_random_layout_hint() -> void:
	var crumb: Label = get_node_or_null("Margin/Layout/Header/Crumb") as Label
	if crumb != null:
		if Session.is_sky_drop_mode():
			crumb.text = "✦  TOKEN 花园  /  步骤 3/3 选择场地主题  ·  落板求生 16人4大阵营全开阔浮板  ✦"
			crumb.add_theme_color_override("font_color", Color(0.18, 0.48, 0.76, 1.0))
		elif Session.is_boss_raid_mode():
			crumb.text = "✦  TOKEN 花园  /  步骤 3/3 Boss 突袭场地  ·  圣诞雪镇对战「愤怒雪人王」· 其余场地对战「失控算力巨兽」  ✦"
			crumb.add_theme_color_override("font_color", Color(0.76, 0.20, 0.24, 1.0))
		else:
			crumb.text = "✦  TOKEN 花园  /  步骤 3/3 战场部署  ·  对称花园布局，每局木箱随机变化  ✦"
			crumb.add_theme_color_override("font_color", Color(0.64, 0.34, 0.22, 1.0))
		crumb.add_theme_font_override("font", FONT_BOLD)
		crumb.add_theme_font_size_override("font_size", 14)


func _unhandled_input(event: InputEvent) -> void:
	if _navigating or (_llm_modal != null and _llm_modal.visible):
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()
		return
	var cur_idx: int = MAP_IDS.find(_selected_id)
	if cur_idx < 0:
		cur_idx = 0
	if event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"move_down"):
		_select_map(MAP_IDS[(cur_idx + 1) % MAP_IDS.size()])
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_up") or event.is_action_pressed(&"move_up"):
		_select_map(MAP_IDS[(cur_idx - 1 + MAP_IDS.size()) % MAP_IDS.size()])
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_on_start_pressed()
		get_viewport().set_input_as_handled()


func _setup_panorama_panel() -> void:
	if _panorama_preview != null:
		_panorama_preview.set_panoramic_mode(true, Session.game_mode)
	if _panorama_preview_holder != null:
		var holder_style := StyleBoxFlat.new()
		holder_style.bg_color = Color(0.95, 0.93, 0.87, 0.98)
		holder_style.set_corner_radius_all(14)
		holder_style.set_border_width_all(2)
		holder_style.border_color = Color(0.84, 0.77, 0.65, 0.90)
		_panorama_preview_holder.add_theme_stylebox_override("panel", holder_style)
	if _panorama_footer != null:
		var f_st := StyleBoxFlat.new()
		f_st.bg_color = Color(0.985, 0.975, 0.945, 0.96)
		f_st.border_color = Color(0.86, 0.80, 0.68, 0.82)
		f_st.set_border_width_all(1)
		f_st.set_corner_radius_all(12)
		_panorama_footer.add_theme_stylebox_override("panel", f_st)


func _extract_map_features(id: StringName, info: Dictionary) -> Array[int]:
	if _map_features_cache.has(id):
		return _map_features_cache[id] as Array[int]
	var features: Array[int] = []
	var path: String = String(info.get("path", ""))
	if not path.is_empty():
		var grid: Grid = MapLoader.load_map(path)
		if grid != null:
			for cell: Vector2i in grid.gimmicks:
				var g_type: int = grid.get_gimmick_type(cell)
				if g_type >= 0 and not features.has(g_type):
					features.append(g_type)
	_map_features_cache[id] = features
	return features


func _build_cards() -> void:
	_card_holos.clear()
	_map_features_cache.clear()
	for id: StringName in MAP_IDS:
		var card: PanelContainer = _cards.get(id)
		if card == null:
			push_error("地图选择界面缺少卡片：%s" % String(id))
			continue

		var info: Dictionary = MapCatalog.get_map_info(id)
		if info.is_empty():
			push_error("地图选择界面缺少地图信息：%s" % String(id))
			card.visible = false
			continue

		var accent: Color = _get_map_accent(id, info)

		card.mouse_entered.connect(_on_card_hover.bind(id, true))
		card.mouse_exited.connect(_on_card_hover.bind(id, false))
		card.gui_input.connect(_on_card_gui_input.bind(id))
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var accent_bar: Panel = card.get_node_or_null("Margin/Body/AccentBar") as Panel
		if accent_bar != null:
			var bar_st := StyleBoxFlat.new()
			bar_st.bg_color = accent
			bar_st.set_corner_radius_all(3)
			accent_bar.add_theme_stylebox_override("panel", bar_st)

		var name_label: Label = card.get_node("Margin/Body/Column/Name")
		var description_label: Label = card.get_node("Margin/Body/Column/Description")
		var selected_label: Label = card.get_node("Margin/Body/Column/Footer/Selected")
		selected_label.custom_minimum_size = Vector2(72.0, 20.0)
		selected_label.add_theme_font_override("font", FONT_BOLD)
		name_label.text = String(info.get("display_name", String(id)))
		if id == &"newyear_fair":
			name_label.text = "新春庙会  ·  ✦ 节日特色"
			name_label.add_theme_color_override("font_color", Color(0.66, 0.14, 0.12, 1.0))
		elif id == &"christmas_town":
			name_label.text = "圣诞雪镇  ·  ✦ 冰雪新图"
			name_label.add_theme_color_override("font_color", Color(0.14, 0.42, 0.72, 1.0))
		else:
			name_label.add_theme_color_override("font_color", TEXT_BRIGHT)
		description_label.text = String(MAP_SHORT_DESCRIPTIONS.get(id, info.get("description", "")))
		description_label.add_theme_color_override("font_color", TEXT_MINT)

		var feature_row: HBoxContainer = card.get_node(
			"Margin/Body/Column/Footer/FeatureRow"
		)
		var features: Array[int] = _extract_map_features(id, info)
		_populate_feature_row(feature_row, features, false)

		# 零位移全息特效层（PRESET_FULL_RECT + MOUSE_FILTER_IGNORE，不影响任何布局矩形）
		var holo := HoloCardFx.new()
		holo.name = "HoloCardFx"
		holo.accent_color = accent
		card.add_child(holo)
		_card_holos[id] = holo


func _on_card_hover(id: StringName, entered: bool) -> void:
	var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
	if entered:
		_play_hover()
		if holo != null:
			holo.hovered = true
	else:
		if holo != null:
			holo.hovered = false


func _get_map_accent(id: StringName, info: Dictionary) -> Color:
	if MAP_THEME_COLORS.has(id):
		var pair: Array = MAP_THEME_COLORS[id]
		return pair[0] as Color
	var accent_value: Variant = info.get("accent_color")
	if accent_value is Color:
		return accent_value as Color
	return GRASS


func _apply_backdrop_theme(id: StringName) -> void:
	if _backdrop == null:
		return
	if MAP_THEME_COLORS.has(id):
		var pair: Array = MAP_THEME_COLORS[id]
		_backdrop.set_theme_accent(pair[0] as Color, pair[1] as Color)
	else:
		_backdrop.set_theme_accent(GRASS)


func _populate_feature_row(row: HBoxContainer, features: Array[int], with_labels: bool = false) -> void:
	for child: Node in row.get_children():
		child.queue_free()

	for feature: int in features:
		var texture: Texture2D = FEATURE_ICONS.get(feature)
		if texture == null:
			continue
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color(0.97, 0.95, 0.90, 0.96)
		bs.border_color = Color(0.84, 0.77, 0.66, 0.85)
		bs.set_border_width_all(1)
		bs.set_corner_radius_all(8)
		bs.content_margin_left = 6 if with_labels else 2
		bs.content_margin_right = 7 if with_labels else 2
		bs.content_margin_top = 3 if with_labels else 2
		bs.content_margin_bottom = 3 if with_labels else 2
		badge.add_theme_stylebox_override("panel", bs)

		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 4)
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(inner)

		var icon := TextureRect.new()
		icon.texture = texture
		var icon_sz: float = 20.0 if with_labels else 18.0
		icon.custom_minimum_size = Vector2(icon_sz, icon_sz)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		inner.add_child(icon)

		if with_labels and FEATURE_LABELS.has(feature):
			var flbl := Label.new()
			flbl.text = String(FEATURE_LABELS[feature])
			flbl.add_theme_font_override("font", FONT_BOLD)
			flbl.add_theme_font_size_override("font_size", 12)
			flbl.add_theme_color_override("font_color", TEXT_BRIGHT)
			flbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			inner.add_child(flbl)

		row.add_child(badge)


func _add_text_feature_chip(row: HBoxContainer, text_val: String, accent: Color) -> void:
	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(1.0, 0.99, 0.96, 0.96).lerp(accent, 0.14)
	bs.border_color = Color(accent.r, accent.g, accent.b, 0.68)
	bs.set_border_width_all(1)
	bs.set_corner_radius_all(8)
	bs.content_margin_left = 8
	bs.content_margin_right = 8
	bs.content_margin_top = 3
	bs.content_margin_bottom = 3
	badge.add_theme_stylebox_override("panel", bs)
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_override("font", FONT_BOLD)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", accent.darkened(0.32))
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(lbl)
	row.add_child(badge)


func _initial_selection() -> StringName:
	# 每次打开选择地图界面默认选中第一张地图（花园竞技场），右侧即时展示全景！
	return MAP_IDS[0]


func _refresh_cards(emit_pulse: bool = true) -> void:
	for id: StringName in MAP_IDS:
		var card: PanelContainer = _cards.get(id)
		if card == null or not card.visible:
			continue

		var info: Dictionary = MapCatalog.get_map_info(id)
		var accent: Color = _get_map_accent(id, info)
		var selected: bool = id == _selected_id

		card.add_theme_stylebox_override("panel", _make_card_style(accent, selected))
		var selected_label: Label = card.get_node("Margin/Body/Column/Footer/Selected")
		selected_label.text = "✦ 全景展示中" if selected else ""
		selected_label.add_theme_color_override("font_color", accent.darkened(0.32))

		var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
		if holo != null:
			holo.active = selected
			holo.accent_color = accent

		if selected and emit_pulse and _backdrop != null:
			_backdrop.trigger_pulse(card.global_position + card.size * 0.5, accent)

	_refresh_panorama()
	_apply_backdrop_theme(_selected_id)


func _refresh_panorama() -> void:
	var info: Dictionary = MapCatalog.get_map_info(_selected_id)
	if info.is_empty():
		return
	var accent: Color = _get_map_accent(_selected_id, info)

	if _panorama_panel != null:
		var pst := StyleBoxFlat.new()
		pst.bg_color = Color(1.0, 0.996, 0.982, 0.98).lerp(accent, 0.04)
		pst.border_color = accent.darkened(0.10)
		pst.set_border_width_all(3)
		pst.set_corner_radius_all(22)
		pst.shadow_color = Color(accent.r, accent.g, accent.b, 0.24)
		pst.shadow_size = 18
		pst.shadow_offset = Vector2(0, 6)
		pst.anti_aliasing = true
		_panorama_panel.add_theme_stylebox_override("panel", pst)

	if _panorama_preview != null:
		_panorama_preview.set_panoramic_mode(true, Session.game_mode)
		_panorama_preview.set_map_id(_selected_id)
		_panorama_preview.set_highlighted(true)

	if _panorama_title != null:
		_panorama_title.text = String(info.get("display_name", String(_selected_id)))
		if _selected_id == &"newyear_fair":
			_panorama_title.add_theme_color_override("font_color", Color(0.66, 0.14, 0.12, 1.0))
		elif _selected_id == &"christmas_town":
			_panorama_title.add_theme_color_override("font_color", Color(0.14, 0.40, 0.70, 1.0))
		else:
			_panorama_title.add_theme_color_override("font_color", Color(0.11, 0.31, 0.21, 1.0))
	if _panorama_english != null:
		_panorama_english.text = String(info.get("english_name", ""))
	if _panorama_tag != null:
		_panorama_tag.text = String(MAP_TAGS.get(_selected_id, "✦ 主题地图"))
		_panorama_tag.add_theme_color_override("font_color", accent.darkened(0.28))

	if _panorama_landmark != null:
		var lm_name: String = String(info.get("landmark_name", "花园地标"))
		if Session.is_sky_drop_mode():
			_panorama_landmark.text = "☁ 落板求生全景：16 人 4 阵营全开阔浮空石板 · 每波瞬隐 1/3 地板"
			_panorama_landmark.add_theme_color_override("font_color", Color(0.16, 0.48, 0.78, 1.0))
		elif Session.is_boss_raid_mode():
			var boss_label: String = "愤怒雪人王 · 霜冠暴君" if _selected_id == &"christmas_town" else "失控算力巨兽 · 过载机甲"
			_panorama_landmark.text = "🔥 Boss 突袭全景：中央镇守「%s」 · 5×5 环绕攻坚区" % boss_label
			_panorama_landmark.add_theme_color_override("font_color", Color(0.78, 0.20, 0.22, 1.0))
		else:
			_panorama_landmark.text = "✦ 中央 3×3 地标：%s  ·  两翼市集特惠摊位  ·  17×15 对称全景" % lm_name
			_panorama_landmark.add_theme_color_override("font_color", TEXT_MINT)

	if _panorama_feature_row != null:
		if Session.is_sky_drop_mode():
			_populate_feature_row(_panorama_feature_row, [], true)
			_add_text_feature_chip(_panorama_feature_row, "☁ 云海浮板", Color(0.20, 0.56, 0.88))
			_add_text_feature_chip(_panorama_feature_row, "✦ 空格跨跳", Color(0.24, 0.68, 0.46))
		else:
			var features: Array[int] = _extract_map_features(_selected_id, info)
			_populate_feature_row(_panorama_feature_row, features, true)
			if _selected_id == &"christmas_town":
				_add_text_feature_chip(_panorama_feature_row, "❄ 16格冰道", Color(0.22, 0.58, 0.88))
			elif _selected_id == &"newyear_fair":
				_add_text_feature_chip(_panorama_feature_row, "🧨 爆竹红包雨", Color(0.88, 0.28, 0.22))
			elif features.is_empty():
				_add_text_feature_chip(_panorama_feature_row, "✦ 经典开阔", accent)

	if _panorama_description != null:
		_panorama_description.text = String(info.get("description", ""))
	if _panorama_hint != null:
		var idx: int = MAP_IDS.find(_selected_id) + 1
		_panorama_hint.text = "地图 %d / %d  ·  ↑/↓ 或点击切换" % [idx, MAP_IDS.size()]


func _refresh_character() -> void:
	var character_id: StringName = Session.selected_character_id
	if not CharacterCatalog.is_valid(character_id):
		character_id = Session.DEFAULT_CHARACTER_ID

	var info: Dictionary = CharacterCatalog.get_info(character_id)
	if info.is_empty():
		push_error("地图选择界面缺少出战角色信息：%s" % String(character_id))
		return

	var p1_label: String = String(info.get("display_name", String(character_id)))
	if Session.two_player_enabled:
		var p2_info: Dictionary = CharacterCatalog.get_info(Session.selected_p2_character_id)
		var p2_label: String = String(p2_info.get("display_name", String(Session.selected_p2_character_id)))
		_character_name.text = "%s & %s" % [p1_label, p2_label]
		_character_name.add_theme_font_size_override("font_size", 20)
	else:
		_character_name.text = p1_label
		_character_name.add_theme_font_size_override("font_size", 24)

	var accent: Color = GRASS
	var accent_value: Variant = info.get("accent_color")
	if accent_value is Color:
		accent = accent_value
	_character_name.add_theme_color_override("font_color", accent.darkened(0.28))

	var path: String = String(info.get("portrait_select", ""))
	if path.is_empty():
		push_error("出战角色缺少立绘路径：%s" % String(character_id))
		_character_portrait.texture = null
	elif ResourceLoader.exists(path):
		_character_portrait.texture = ResourceLoader.load(path) as Texture2D
	else:
		push_error("出战角色立绘缺失：%s" % path)
		_character_portrait.texture = null


func _build_bot_count_selector() -> void:
	_bot_count_buttons.clear()
	_bot_count_group = null
	if not Session.is_bot_count_configurable():
		return
	var header_row: HBoxContainer = get_node_or_null("Margin/Layout/Header/HeaderRow") as HBoxContainer
	var char_block: Node = get_node_or_null("Margin/Layout/Header/HeaderRow/CharacterBlock")
	if header_row == null or char_block == null:
		return
	var group := HBoxContainer.new()
	group.name = "BotCountSelector"
	group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	group.add_theme_constant_override("separation", 6)
	header_row.add_child(group)
	header_row.move_child(group, char_block.get_index())
	_bot_count_group = group

	var caption := Label.new()
	caption.text = "机器人数量"
	caption.add_theme_font_override("font", FONT_BOLD)
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", TEXT_MUTED)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(caption)

	for count_val: int in Session.get_allowed_bot_counts():
		var btn := Button.new()
		btn.name = "BotCountButton_%d" % count_val
		btn.text = "%d" % count_val
		btn.custom_minimum_size = Vector2(38.0, 34.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.mouse_entered.connect(_play_hover)
		btn.pressed.connect(_on_bot_count_selected.bind(count_val))
		group.add_child(btn)
		_bot_count_buttons[count_val] = btn
	_refresh_bot_count_buttons()


func _on_bot_count_selected(count_val: int) -> void:
	if _navigating:
		return
	var prev: int = Session.get_effective_bot_count()
	if prev == count_val:
		return
	Session.set_bot_count(count_val)
	Audio.play_sfx(&"ui_confirm")
	_refresh_bot_count_buttons()
	_refresh_difficulty_buttons()
	_refresh_mode_badge_text()


func _refresh_bot_count_buttons() -> void:
	var effective: int = Session.get_effective_bot_count()
	for count_key: Variant in _bot_count_buttons.keys():
		var count_val: int = int(count_key)
		var btn: Button = _bot_count_buttons[count_val] as Button
		if btn == null:
			continue
		var active: bool = count_val == effective
		var active_col: Color = Color(0.20, 0.56, 0.88, 1.0) if count_val == 0 else GRASS
		var bg: Color = active_col if active else CARD_CREAM
		var hover_bg: Color = active_col.lightened(0.10) if active else Color(0.99, 0.96, 0.90, 1.0)
		var fg: Color = INK if active else TEXT_BRIGHT
		btn.add_theme_font_override("font", FONT_BOLD)
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_stylebox_override(
			"normal",
			_make_pill_style(bg, 10, active_col.lightened(0.26) if active else CARD_BORDER_IDLE, active, active_col),
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_pill_style(hover_bg, 10, active_col.lightened(0.18), true, active_col),
		)
		btn.add_theme_stylebox_override(
			"pressed",
			_make_pill_style(active_col.darkened(0.10), 10, active_col.lightened(0.20), true, active_col),
		)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", INK if active else TEXT_BRIGHT)
		btn.add_theme_color_override("font_pressed_color", INK)


func _build_difficulty_selector() -> void:
	var header_row: HBoxContainer = get_node_or_null("Margin/Layout/Header/HeaderRow") as HBoxContainer
	var char_block: Node = get_node_or_null("Margin/Layout/Header/HeaderRow/CharacterBlock")
	if header_row == null or char_block == null:
		return
	var group := HBoxContainer.new()
	group.name = "DifficultySelector"
	group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	group.add_theme_constant_override("separation", 6)
	header_row.add_child(group)
	header_row.move_child(group, char_block.get_index())
	_difficulty_group = group

	var caption := Label.new()
	caption.text = "AI难度"
	caption.add_theme_font_override("font", FONT_BOLD)
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", TEXT_MUTED)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(caption)

	for diff_id: StringName in Session.VALID_BOT_DIFFICULTIES:
		var btn := Button.new()
		btn.name = "DifficultyButton_" + String(diff_id)
		btn.text = Session.get_bot_difficulty_label(diff_id)
		btn.custom_minimum_size = Vector2(58.0, 34.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.mouse_entered.connect(_play_hover)
		btn.pressed.connect(_on_difficulty_selected.bind(diff_id))
		group.add_child(btn)
		_difficulty_buttons[diff_id] = btn
	_refresh_difficulty_buttons()


func _on_difficulty_selected(difficulty_id: StringName) -> void:
	if _navigating or Session.bot_difficulty == difficulty_id:
		return
	Session.set_bot_difficulty(difficulty_id)
	Audio.play_sfx(&"ui_confirm")
	_refresh_difficulty_buttons()


func _refresh_difficulty_buttons() -> void:
	var has_bots: bool = (not Session.is_bot_count_configurable()) or Session.get_effective_bot_count() > 0
	if _difficulty_group != null:
		_difficulty_group.modulate.a = 1.0 if has_bots else 0.48
	for diff_id: StringName in _difficulty_buttons.keys():
		var btn: Button = _difficulty_buttons[diff_id] as Button
		if btn == null:
			continue
		var active: bool = diff_id == Session.bot_difficulty
		var active_col: Color = GRASS if diff_id != &"hard" else CTA_BURGUNDY
		var bg: Color = active_col if active else CARD_CREAM
		var hover_bg: Color = active_col.lightened(0.10) if active else Color(0.99, 0.96, 0.90, 1.0)
		var fg: Color = INK if active else TEXT_BRIGHT
		btn.add_theme_font_override("font", FONT_BOLD)
		btn.add_theme_font_size_override("font_size", 14)
		btn.add_theme_stylebox_override(
			"normal",
			_make_pill_style(bg, 10, active_col.lightened(0.26) if active else CARD_BORDER_IDLE, active, active_col),
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_pill_style(hover_bg, 10, active_col.lightened(0.18), true, active_col),
		)
		btn.add_theme_stylebox_override(
			"pressed",
			_make_pill_style(active_col.darkened(0.10), 10, active_col.lightened(0.20), true, active_col),
		)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", INK if active else TEXT_BRIGHT)
		btn.add_theme_color_override("font_pressed_color", INK)


func _build_mode_badge() -> void:
	var actions: HBoxContainer = get_node_or_null("Margin/Layout/Actions") as HBoxContainer
	if actions == null:
		return
	var group := HBoxContainer.new()
	group.name = "ModeBadgeGroup"
	group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	group.add_theme_constant_override("separation", 12)

	var mode_id: StringName = Session.game_mode
	var accent: Color = GRASS
	if mode_id == &"gold_rush":
		accent = Color(0.84, 0.58, 0.16)
	elif mode_id == &"king_of_garden":
		accent = Color(0.58, 0.34, 0.78)
	elif mode_id == &"sky_drop":
		accent = Color(0.20, 0.56, 0.88)
	elif mode_id == &"boss_raid":
		accent = Color(0.82, 0.24, 0.28)

	var badge := PanelContainer.new()
	badge.name = "CurrentModeBadge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(1.0, 0.992, 0.972, 0.96).lerp(accent, 0.10)
	bs.border_color = accent
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(14)
	bs.content_margin_left = 16
	bs.content_margin_right = 16
	bs.content_margin_top = 8
	bs.content_margin_bottom = 8
	badge.add_theme_stylebox_override("panel", bs)

	_mode_badge_label = Label.new()
	_mode_badge_label.add_theme_font_override("font", FONT_BOLD)
	_mode_badge_label.add_theme_font_size_override("font_size", 15)
	_mode_badge_label.add_theme_color_override("font_color", accent.darkened(0.26))
	badge.add_child(_mode_badge_label)
	_refresh_mode_badge_text()
	group.add_child(badge)

	_mode_switch_button = Button.new()
	_mode_switch_button.name = "ModeSwitchButton"
	_mode_switch_button.text = "切换模式"
	_mode_switch_button.custom_minimum_size = Vector2(104.0, 42.0)
	_mode_switch_button.focus_mode = Control.FOCUS_NONE
	_mode_switch_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_mode_switch_button.add_theme_font_override("font", FONT_BOLD)
	_mode_switch_button.add_theme_font_size_override("font_size", 14)
	_mode_switch_button.add_theme_stylebox_override(
		"normal",
		_make_pill_style(CARD_CREAM, 12, CARD_BORDER_IDLE, false, accent)
	)
	_mode_switch_button.add_theme_stylebox_override(
		"hover",
		_make_pill_style(Color(1.0, 0.99, 0.96, 1.0), 12, accent, true, accent)
	)
	_mode_switch_button.add_theme_stylebox_override(
		"pressed",
		_make_pill_style(accent, 12, accent.lightened(0.20), true, accent)
	)
	_mode_switch_button.add_theme_color_override("font_color", TEXT_BRIGHT)
	_mode_switch_button.add_theme_color_override("font_hover_color", accent.darkened(0.24))
	_mode_switch_button.add_theme_color_override("font_pressed_color", INK)
	_mode_switch_button.mouse_entered.connect(_play_hover)
	_mode_switch_button.pressed.connect(_on_switch_mode_pressed)
	group.add_child(_mode_switch_button)

	_llm_config_button = Button.new()
	_llm_config_button.name = "MapLlmConfigButton"
	_llm_config_button.text = "🧠 AI 模型"
	_llm_config_button.custom_minimum_size = Vector2(118.0, 42.0)
	_llm_config_button.focus_mode = Control.FOCUS_NONE
	_llm_config_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_llm_config_button.add_theme_font_override("font", FONT_BOLD)
	_llm_config_button.add_theme_font_size_override("font_size", 14)
	_llm_config_button.mouse_entered.connect(_play_hover)
	_llm_config_button.pressed.connect(func() -> void:
		Audio.play_sfx(&"ui_confirm")
		if _llm_modal != null:
			_llm_modal.open_modal(Session.selected_character_id)
	)
	group.add_child(_llm_config_button)

	_llm_modal = LlmConfigModal.new()
	_llm_modal.closed.connect(_refresh_llm_button)
	add_child(_llm_modal)
	_refresh_llm_button()

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(group)
	actions.add_child(right_spacer)
	var start_idx: int = _start_button.get_index()
	actions.move_child(group, start_idx)
	actions.move_child(right_spacer, start_idx + 1)


func _refresh_mode_badge_text() -> void:
	if _mode_badge_label == null:
		return
	var mode_id: StringName = Session.game_mode
	var label_name: String = Session.get_game_mode_label(mode_id)
	if mode_id == &"sky_drop":
		var p_tag: String = "双人2P" if Session.two_player_enabled else "单人1P"
		_mode_badge_label.text = "✦ %s · 16人4大阵营（%s）" % [label_name, p_tag]
		return
	var bots: int = Session.get_effective_bot_count()
	if Session.two_player_enabled:
		if bots == 0:
			var duo_tag: String = "双人合作 (0 AI)" if mode_id == &"boss_raid" else "双人1v1单挑 (0 AI)"
			_mode_badge_label.text = "✦ %s · %s" % [label_name, duo_tag]
		else:
			_mode_badge_label.text = "✦ %s · 2P+%dAI（共%d人）" % [label_name, bots, 2 + bots]
	else:
		if bots == 0:
			_mode_badge_label.text = "✦ %s · 单人硬核单挑 (0 AI)" % label_name
		else:
			_mode_badge_label.text = "✦ %s · 1P+%dAI（共%d人）" % [label_name, bots, 1 + bots]


func _on_switch_mode_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	_change_scene(MODE_SELECT_SCENE_PATH)


func _refresh_llm_button() -> void:
	if _llm_config_button == null:
		return
	var active_n: int = LlmBrain.get_configured_api_slot_count()
	var blue := Color(0.18, 0.54, 0.88, 1.0)
	_llm_config_button.text = "🧠 AI 模型 (%d)" % active_n if active_n > 0 else "🧠 AI 模型"
	_llm_config_button.add_theme_stylebox_override(
		"normal",
		_make_pill_style(blue if active_n > 0 else CARD_CREAM, 12, blue if active_n > 0 else Color(0.46, 0.72, 0.92, 0.90), active_n > 0, blue)
	)
	_llm_config_button.add_theme_stylebox_override(
		"hover",
		_make_pill_style(blue.lightened(0.08) if active_n > 0 else Color(0.94, 0.98, 1.0, 1.0), 12, blue, true, blue)
	)
	_llm_config_button.add_theme_stylebox_override(
		"pressed",
		_make_pill_style(blue, 12, blue.lightened(0.18), true, blue)
	)
	var fg: Color = INK if active_n > 0 else Color(0.14, 0.42, 0.72, 1.0)
	_llm_config_button.add_theme_color_override("font_color", fg)
	_llm_config_button.add_theme_color_override("font_hover_color", INK if active_n > 0 else blue.darkened(0.18))
	_llm_config_button.add_theme_color_override("font_pressed_color", INK)


func _style_buttons() -> void:
	_back_button.text = "←  重选阵营" if Session.is_sky_drop_mode() else "←  重选角色"
	_back_button.add_theme_font_override("font", FONT_BOLD)
	_back_button.add_theme_font_size_override("font_size", 19)
	_back_button.add_theme_stylebox_override(
		"normal",
		_make_action_style(CARD_CREAM, CARD_BORDER_IDLE, 20, Color(0.26, 0.20, 0.14, 0.12), 8),
	)
	_back_button.add_theme_stylebox_override(
		"hover",
		_make_action_style(Color(1.0, 0.99, 0.96, 1.0), Color(0.76, 0.52, 0.40, 0.92), 20, Color(0.32, 0.22, 0.14, 0.18), 10),
	)
	_back_button.add_theme_stylebox_override(
		"pressed",
		_make_action_style(Color(0.95, 0.91, 0.85, 1.0), CARD_BORDER_IDLE, 20, Color(0.20, 0.16, 0.12, 0.10), 4),
	)
	_back_button.add_theme_color_override("font_color", TEXT_BRIGHT)
	_back_button.add_theme_color_override("font_hover_color", CTA_BURGUNDY)
	_back_button.add_theme_color_override("font_pressed_color", CTA_BURGUNDY)

	_start_button.text = "进入战场  →"
	_start_button.add_theme_font_override("font", FONT_BOLD)
	_start_button.add_theme_font_size_override("font_size", 22)
	_start_button.add_theme_stylebox_override(
		"normal",
		_make_action_style(CTA_BURGUNDY, Color(0.96, 0.85, 0.62, 0.96), 24, Color(0.38, 0.14, 0.10, 0.30), 14),
	)
	_start_button.add_theme_stylebox_override(
		"hover",
		_make_action_style(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 24, Color(0.50, 0.20, 0.14, 0.38), 18),
	)
	_start_button.add_theme_stylebox_override(
		"focus",
		_make_action_style(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 24, Color(0.50, 0.20, 0.14, 0.38), 18),
	)
	_start_button.add_theme_stylebox_override(
		"pressed",
		_make_action_style(CTA_BURGUNDY.darkened(0.12), Color(0.90, 0.76, 0.56, 0.95), 24, Color(0.28, 0.10, 0.08, 0.24), 8),
	)
	_start_button.add_theme_color_override("font_color", INK)
	_start_button.add_theme_color_override("font_hover_color", INK)
	_start_button.add_theme_color_override("font_focus_color", INK)
	_start_button.add_theme_color_override("font_pressed_color", INK)


func _make_action_style(
	bg: Color, border: Color, radius: int, shadow_col: Color, shadow_sz: int
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	style.shadow_color = shadow_col
	style.shadow_size = shadow_sz
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = true
	return style


func _make_pill_style(
	color: Color, radius: int, border: Color, elevated: bool, glow: Color
) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	style.shadow_color = Color(glow.r, glow.g, glow.b, 0.26) if elevated else Color(0.24, 0.18, 0.12, 0.10)
	style.shadow_size = 8 if elevated else 3
	style.shadow_offset = Vector2(0, 3 if elevated else 1)
	style.anti_aliasing = true
	return style


func _make_card_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(16)
	# 选中与未选中保持完全一致的边框宽度，确保切换地图时左侧简介卡与文字位置、换行零变化。
	style.set_border_width_all(3)
	style.anti_aliasing = true
	if selected:
		style.bg_color = Color(1.0, 0.996, 0.982, 0.99).lerp(accent, 0.08)
		style.border_color = accent.darkened(0.12)
		style.shadow_color = Color(accent.r, accent.g, accent.b, 0.28)
		style.shadow_size = 12
		style.shadow_offset = Vector2(0, 4)
	else:
		style.bg_color = CARD_CREAM
		style.border_color = CARD_BORDER_IDLE
		style.shadow_color = Color(0.26, 0.20, 0.14, 0.08)
		style.shadow_size = 4
		style.shadow_offset = Vector2(0, 2)
	return style


func _on_card_gui_input(event: InputEvent, id: StringName) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			_select_map(id)


func _select_map(id: StringName) -> void:
	if _navigating or id == _selected_id or not MapCatalog.is_valid_map_id(id):
		return
	_selected_id = id
	Audio.play_sfx(&"ui_confirm")
	_refresh_cards(true)


func _on_back_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	_change_scene(CHARACTER_SCENE_PATH)


func _on_start_pressed() -> void:
	if _navigating or not MapCatalog.is_valid_map_id(_selected_id):
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	Session.set_selected_map(_selected_id)
	_change_scene(MATCH_SCENE_PATH)


func _change_scene(path: String) -> void:
	var error: int = get_tree().change_scene_to_file(path)
	if error != OK:
		_navigating = false
		push_error("场景切换失败：%s（错误码 %d）" % [path, error])


func _play_hover() -> void:
	Audio.play_sfx(&"ui_hover")
