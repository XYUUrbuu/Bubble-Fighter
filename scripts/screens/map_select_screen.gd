class_name MapSelectScreen
extends Control

const CHARACTER_SCENE_PATH: String = "res://scenes/screens/character_select_screen.tscn"
const MATCH_SCENE_PATH: String = "res://scenes/main.tscn"

const MAP_IDS: Array[StringName] = [
	&"garden_arena",
	&"rose_corridor",
	&"terraced_nursery",
	&"starleaf_plaza",
]

const INK: Color = Color(0.12, 0.27, 0.2)
const MUTED_INK: Color = Color(0.42, 0.5, 0.43)
const CREAM: Color = Color(1.0, 0.985, 0.945)
const CARD_IDLE: Color = Color(0.925, 0.945, 0.895)
const GRASS: Color = Color(0.69, 0.82, 0.46)
const GRASS_HOVER: Color = Color(0.78, 0.88, 0.58)
const BUTTON_DEEP: Color = Color(0.075, 0.22, 0.18)
const BUTTON_DEEP_HOVER: Color = Color(0.16, 0.34, 0.27)
const BUTTON_DEEP_PRESSED: Color = Color(0.05, 0.16, 0.13)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

const FEATURE_ICONS: Dictionary = {
	Grid.GimmickType.PORTAL: preload("res://art/ui/ui_icon_portal.png"),
	Grid.GimmickType.GATE: preload("res://art/ui/ui_icon_gate.png"),
	Grid.GimmickType.CONVEYOR: preload("res://art/ui/ui_icon_conveyor.png"),
	Grid.GimmickType.BOOST_PAD: preload("res://art/ui/ui_icon_boost.png"),
	MapPreview.STONE_FEATURE: preload("res://art/ui/ui_icon_stone.png"),
}

@onready var _cards: Dictionary = {
	&"garden_arena": %MapCard_garden_arena,
	&"rose_corridor": %MapCard_rose_corridor,
	&"terraced_nursery": %MapCard_terraced_nursery,
	&"starleaf_plaza": %MapCard_starleaf_plaza,
}
@onready var _character_name: Label = %CharacterName
@onready var _character_portrait: TextureRect = %CharacterPortrait
@onready var _back_button: Button = %BackButton
@onready var _start_button: Button = %StartButton

var _selected_id: StringName = &""
var _navigating: bool = false
var _difficulty_buttons: Dictionary = {}
var _mode_buttons: Dictionary = {}


func _ready() -> void:
	_mount_backdrop()
	_build_cards()
	_selected_id = _initial_selection()
	_refresh_cards()
	_refresh_character()
	_build_difficulty_selector()
	_build_mode_selector()
	_apply_random_layout_hint()
	_style_buttons()
	_back_button.pressed.connect(_on_back_pressed)
	_start_button.pressed.connect(_on_start_pressed)
	_back_button.mouse_entered.connect(_play_hover)
	_start_button.mouse_entered.connect(_play_hover)


func _mount_backdrop() -> void:
	var backdrop := PastelGardenBackdrop.new()
	backdrop.name = "PastelGardenBackdrop"
	add_child(backdrop)
	move_child(backdrop, 3)
	var title: Label = get_node_or_null("Margin/Layout/Header/HeaderRow/TitleLabel") as Label
	if title != null:
		title.add_theme_color_override("font_shadow_color", Color(0.62, 0.78, 0.44, 0.34))
		title.add_theme_constant_override("shadow_offset_y", 3)


func _apply_random_layout_hint() -> void:
	var crumb: Label = get_node_or_null("Margin/Layout/Header/Crumb") as Label
	if crumb != null:
		crumb.text = "Token 花园  /  本地对局  ·  ※ 每局障碍物与木箱随机生成，机关位置固定"


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _build_cards() -> void:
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

		card.mouse_entered.connect(_play_hover)
		card.gui_input.connect(_on_card_gui_input.bind(id))
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var preview: MapPreview = card.get_node("Margin/Body/PreviewHolder/Preview")
		preview.set_map_id(id)

		var name_label: Label = card.get_node("Margin/Body/Column/Name")
		var description_label: Label = card.get_node("Margin/Body/Column/Description")
		var selected_label: Label = card.get_node("Margin/Body/Column/Footer/Selected")
		selected_label.custom_minimum_size = Vector2(72.0, 24.0)
		selected_label.add_theme_font_override("font", FONT_BOLD)
		name_label.text = String(info.get("display_name", String(id)))
		description_label.text = String(info.get("description", ""))

		var feature_row: HBoxContainer = card.get_node(
			"Margin/Body/Column/Footer/FeatureRow"
		)
		_populate_feature_row(feature_row, preview)


func _populate_feature_row(row: HBoxContainer, preview: MapPreview) -> void:
	for child: Node in row.get_children():
		child.queue_free()

	for feature: int in preview.get_feature_types():
		var texture: Texture2D = FEATURE_ICONS.get(feature)
		if texture == null:
			continue
		var icon := TextureRect.new()
		icon.texture = texture
		icon.custom_minimum_size = Vector2(32, 32)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(icon)


func _initial_selection() -> StringName:
	var stored: StringName = Session.selected_map_id
	if MapCatalog.is_valid_map_id(stored):
		return stored
	return Session.DEFAULT_MAP_ID


func _refresh_cards() -> void:
	for id: StringName in MAP_IDS:
		var card: PanelContainer = _cards.get(id)
		if card == null or not card.visible:
			continue

		var info: Dictionary = MapCatalog.get_map_info(id)
		var accent: Color = GRASS
		var accent_value: Variant = info.get("accent_color")
		if accent_value is Color:
			accent = accent_value

		var selected: bool = id == _selected_id
		card.add_theme_stylebox_override("panel", _make_card_style(accent, selected))
		var selected_label: Label = card.get_node("Margin/Body/Column/Footer/Selected")
		selected_label.text = "✓ 已选择" if selected else ""
		selected_label.add_theme_color_override("font_color", accent.darkened(0.55))


func _refresh_character() -> void:
	var character_id: StringName = Session.selected_character_id
	if not CharacterCatalog.is_valid(character_id):
		character_id = Session.DEFAULT_CHARACTER_ID

	var info: Dictionary = CharacterCatalog.get_info(character_id)
	if info.is_empty():
		push_error("地图选择界面缺少出战角色信息：%s" % String(character_id))
		return

	_character_name.text = String(info.get("display_name", String(character_id)))

	var accent: Color = GRASS
	var accent_value: Variant = info.get("accent_color")
	if accent_value is Color:
		accent = accent_value
	_character_name.add_theme_color_override("font_color", accent.darkened(0.55))

	var path: String = String(info.get("portrait_select", ""))
	if path.is_empty():
		push_error("出战角色缺少立绘路径：%s" % String(character_id))
		_character_portrait.texture = null
	elif ResourceLoader.exists(path):
		_character_portrait.texture = ResourceLoader.load(path) as Texture2D
	else:
		push_error("出战角色立绘缺失：%s" % path)
		_character_portrait.texture = null


func _build_difficulty_selector() -> void:
	var header_row: HBoxContainer = get_node_or_null("Margin/Layout/Header/HeaderRow") as HBoxContainer
	if header_row == null:
		return
	var group := HBoxContainer.new()
	group.name = "DifficultySelector"
	group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	group.add_theme_constant_override("separation", 8)
	header_row.add_child(group)
	header_row.move_child(group, 2)

	var caption := Label.new()
	caption.text = "机器人难度"
	caption.add_theme_font_size_override("font_size", 16)
	caption.add_theme_color_override("font_color", Color(0.545, 0.576, 0.529, 1.0))
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(caption)

	for diff_id: StringName in Session.VALID_BOT_DIFFICULTIES:
		var btn := Button.new()
		btn.name = "DifficultyButton_" + String(diff_id)
		btn.text = Session.get_bot_difficulty_label(diff_id)
		btn.custom_minimum_size = Vector2(70.0, 36.0)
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
	for diff_id: StringName in _difficulty_buttons.keys():
		var btn: Button = _difficulty_buttons[diff_id] as Button
		if btn == null:
			continue
		var active: bool = diff_id == Session.bot_difficulty
		var bg: Color = GRASS if active else CARD_IDLE
		var hover_bg: Color = GRASS_HOVER if active else CREAM
		var fg: Color = INK if active else MUTED_INK
		btn.add_theme_font_override("font", FONT_BOLD)
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_stylebox_override(
			"normal",
			_make_pill_style(bg, 10, INK if active else Color(0.76, 0.82, 0.72, 1.0), active),
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_pill_style(hover_bg, 10, INK, active),
		)
		btn.add_theme_stylebox_override(
			"pressed",
			_make_pill_style(GRASS.darkened(0.08), 10, INK, true),
		)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", INK)
		btn.add_theme_color_override("font_pressed_color", INK)


func _build_mode_selector() -> void:
	var actions: HBoxContainer = get_node_or_null("Margin/Layout/Actions") as HBoxContainer
	if actions == null:
		return
	var group := HBoxContainer.new()
	group.name = "ModeSelector"
	group.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	group.add_theme_constant_override("separation", 8)

	var caption := Label.new()
	caption.text = "对局模式"
	caption.add_theme_font_override("font", FONT_BOLD)
	caption.add_theme_font_size_override("font_size", 16)
	caption.add_theme_color_override("font_color", Color(0.32, 0.42, 0.34, 1.0))
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(caption)

	for mode_id: StringName in Session.VALID_GAME_MODES:
		var btn := Button.new()
		btn.name = "ModeButton_" + String(mode_id)
		btn.text = Session.get_game_mode_label(mode_id)
		btn.custom_minimum_size = Vector2(118.0, 42.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.mouse_entered.connect(_play_hover)
		btn.pressed.connect(_on_mode_selected.bind(mode_id))
		group.add_child(btn)
		_mode_buttons[mode_id] = btn

	var right_spacer := Control.new()
	right_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(group)
	actions.add_child(right_spacer)
	var start_idx: int = _start_button.get_index()
	actions.move_child(group, start_idx)
	actions.move_child(right_spacer, start_idx + 1)
	_refresh_mode_buttons()


func _on_mode_selected(mode_id: StringName) -> void:
	if _navigating or Session.game_mode == mode_id:
		return
	Session.set_game_mode(mode_id)
	Audio.play_sfx(&"ui_confirm")
	_refresh_mode_buttons()


func _refresh_mode_buttons() -> void:
	for mode_id: StringName in _mode_buttons.keys():
		var btn: Button = _mode_buttons[mode_id] as Button
		if btn == null:
			continue
		var active: bool = mode_id == Session.game_mode
		var active_col: Color = Color(0.95, 0.78, 0.34) if mode_id == &"gold_rush" else GRASS
		var bg: Color = active_col if active else CARD_IDLE
		var hover_bg: Color = active_col.lightened(0.10) if active else CREAM
		var fg: Color = INK if active else MUTED_INK
		btn.add_theme_font_override("font", FONT_BOLD)
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_stylebox_override(
			"normal",
			_make_pill_style(bg, 12, INK if active else Color(0.76, 0.82, 0.72, 1.0), active),
		)
		btn.add_theme_stylebox_override(
			"hover",
			_make_pill_style(hover_bg, 12, INK, active),
		)
		btn.add_theme_stylebox_override(
			"pressed",
			_make_pill_style(active_col.darkened(0.08), 12, INK, true),
		)
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", INK)
		btn.add_theme_color_override("font_pressed_color", INK)


func _style_buttons() -> void:
	_style_button(
		_back_button, BUTTON_DEEP, BUTTON_DEEP_HOVER, BUTTON_DEEP_PRESSED, CREAM
	)
	_style_button(_start_button, GRASS, GRASS_HOVER, GRASS.darkened(0.08), INK)


func _style_button(
	button: Button, normal: Color, hover: Color, pressed: Color, font_color: Color
) -> void:
	button.add_theme_font_override("font", FONT_BOLD)
	button.add_theme_font_size_override("font_size", 22)
	button.add_theme_stylebox_override("normal", _make_round_style(normal, 14))
	button.add_theme_stylebox_override("hover", _make_round_style(hover, 14))
	button.add_theme_stylebox_override("pressed", _make_round_style(pressed, 14))
	button.add_theme_stylebox_override("focus", _make_round_style(hover, 14))
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", font_color)
	button.add_theme_color_override("font_focus_color", font_color)
	button.add_theme_color_override("font_pressed_color", font_color)


func _make_round_style(color: Color, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = color.darkened(0.24)
	style.shadow_color = Color(0.06, 0.16, 0.11, 0.16)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	return style


func _make_pill_style(color: Color, radius: int, border: Color, elevated: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_border_width_all(2)
	style.border_color = border
	style.shadow_color = Color(0.08, 0.18, 0.12, 0.14 if elevated else 0.05)
	style.shadow_size = 5 if elevated else 2
	style.shadow_offset = Vector2(0, 2 if elevated else 1)
	return style


func _make_card_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(20)
	# 选中与未选中保持完全一致的边框宽度，确保切换地图时介绍框与文字位置、换行零变化。
	style.set_border_width_all(3)
	if selected:
		style.bg_color = accent.lerp(CREAM, 0.72)
		style.border_color = INK
		style.shadow_color = Color(accent.r * 0.45, accent.g * 0.45, accent.b * 0.45, 0.24)
		style.shadow_size = 10
		style.shadow_offset = Vector2(0, 5)
	else:
		style.bg_color = Color(0.985, 0.975, 0.945, 0.95)
		style.border_color = Color(0.80, 0.85, 0.76, 1.0)
		style.shadow_color = Color(0.08, 0.18, 0.12, 0.09)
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
	_refresh_cards()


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