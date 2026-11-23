class_name CharacterSelectScreen
extends Control

const TITLE_SCENE_PATH: String = "res://scenes/screens/title_screen.tscn"
const MAP_SCENE_PATH: String = "res://scenes/screens/map_select_screen.tscn"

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

@onready var _cards: Dictionary = {
	&"gpt": %CharacterCard_gpt,
	&"claude": %CharacterCard_claude,
	&"grok": %CharacterCard_grok,
	&"deepseek": %CharacterCard_deepseek,
}
@onready var _back_button: Button = %BackButton
@onready var _confirm_button: Button = %ConfirmButton

var _selected_id: StringName = &""
var _navigating: bool = false
var _difficulty_buttons: Dictionary = {}


func _ready() -> void:
	_mount_backdrop()
	_polish_header_and_info_bar()
	_build_cards()
	_selected_id = _initial_selection()
	_refresh_cards()
	_apply_static_text()
	_style_buttons()
	_back_button.pressed.connect(_on_back_pressed)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_back_button.mouse_entered.connect(_play_hover)
	_confirm_button.mouse_entered.connect(_play_hover)
	_confirm_button.grab_focus()


func _mount_backdrop() -> void:
	var backdrop := PastelGardenBackdrop.new()
	backdrop.name = "PastelGardenBackdrop"
	add_child(backdrop)
	move_child(backdrop, 3)


func _polish_header_and_info_bar() -> void:
	var subtitle: Label = get_node_or_null("Margin/Layout/Header/Subtitle") as Label
	if subtitle != null:
		subtitle.text = "选择你的出战伙伴，每位角色都拥有专属开局天赋。"
	var title: Label = get_node_or_null("Margin/Layout/Header/Title") as Label
	if title != null:
		title.add_theme_color_override("font_shadow_color", Color(0.62, 0.78, 0.44, 0.34))
		title.add_theme_constant_override("shadow_offset_y", 3)
	var info_bar: PanelContainer = get_node_or_null("Margin/Layout/InfoBar") as PanelContainer
	if info_bar != null:
		var s := _make_round_style(Color(0.96, 0.97, 0.92, 0.96), 16)
		s.set_border_width_all(2)
		s.border_color = Color(0.76, 0.85, 0.68, 1.0)
		s.shadow_color = Color(0.08, 0.18, 0.12, 0.08)
		s.shadow_size = 6
		s.shadow_offset = Vector2(0, 3)
		info_bar.add_theme_stylebox_override("panel", s)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()


func _build_cards() -> void:
	for id: StringName in CharacterCatalog.get_ids():
		var card: PanelContainer = _cards.get(id)
		if card == null:
			push_error("角色选择界面缺少卡片：%s" % String(id))
			continue

		var info: Dictionary = CharacterCatalog.get_info(id)
		if info.is_empty():
			push_error("角色选择界面缺少角色信息：%s" % String(id))
			card.visible = false
			continue

		card.mouse_entered.connect(_play_hover)
		card.gui_input.connect(_on_card_gui_input.bind(id))
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var display_name: String = String(info.get("display_name", String(id)))
		var role_title: Label = card.get_node("Margin/Column/Footer/RoleTitle")
		var name_label: Label = card.get_node("Margin/Column/Name")
		name_label.text = display_name
		role_title.text = String(info.get("title", ""))
		_apply_card_talent_badge(card, info)
		_apply_card_portrait(card, id, info, display_name)


func _apply_card_talent_badge(card: PanelContainer, info: Dictionary) -> void:
	var column: VBoxContainer = card.get_node_or_null("Margin/Column") as VBoxContainer
	if column == null:
		return
	var existing: Node = column.get_node_or_null("TalentBadge")
	if existing != null:
		existing.queue_free()
	var talent_tag: String = String(info.get("talent_tag", ""))
	var talent_desc: String = String(info.get("talent_desc", ""))
	if talent_tag.is_empty() and talent_desc.is_empty():
		return
	var accent: Color = GRASS
	var accent_value: Variant = info.get("accent_color")
	if accent_value is Color:
		accent = accent_value
	var pill := PanelContainer.new()
	pill.name = "TalentBadge"
	var pill_style: StyleBoxFlat = _make_round_style(accent.lerp(CREAM, 0.76), 10)
	pill_style.set_content_margin_all(6)
	pill_style.set_border_width_all(1)
	pill_style.border_color = accent.lerp(INK, 0.25)
	pill.add_theme_stylebox_override("panel", pill_style)
	var label := Label.new()
	label.text = "%s · %s" % [talent_tag, talent_desc]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT_BOLD)
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", INK)
	pill.add_child(label)
	var footer: Node = column.get_node_or_null("Footer")
	column.add_child(pill)
	if footer != null:
		column.move_child(pill, footer.get_index())


func _apply_card_portrait(
	card: PanelContainer, id: StringName, info: Dictionary, display_name: String
) -> void:
	var holder: Control = card.get_node("Margin/Column/PortraitHolder")
	var backdrop: Panel = holder.get_node("Backdrop")
	var portrait: TextureRect = holder.get_node("Portrait")
	var fallback: Label = holder.get_node("Fallback")

	var accent: Color = GRASS
	var accent_value: Variant = info.get("accent_color")
	if accent_value is Color:
		accent = accent_value

	var texture: Texture2D = null
	var path: String = String(info.get("portrait_select", ""))
	if path.is_empty():
		push_error("角色缺少选人立绘路径：%s" % String(id))
	elif ResourceLoader.exists(path):
		texture = ResourceLoader.load(path) as Texture2D

	if texture != null:
		portrait.texture = texture
		portrait.show()
		fallback.hide()
	else:
		if not path.is_empty():
			push_error("角色选人立绘缺失：%s" % path)
		portrait.hide()
		fallback.text = display_name.substr(0, 1)
		fallback.show()

	fallback.add_theme_color_override("font_color", accent.darkened(0.25))
	backdrop.add_theme_stylebox_override(
		"panel", _make_round_style(accent.lerp(CREAM, 0.82), 26)
	)


func _initial_selection() -> StringName:
	var stored: StringName = Session.selected_character_id
	if CharacterCatalog.is_valid(stored):
		return stored
	return Session.DEFAULT_CHARACTER_ID


func _refresh_cards() -> void:
	for id: StringName in CharacterCatalog.get_ids():
		var card: PanelContainer = _cards.get(id)
		if card == null or not card.visible:
			continue

		var info: Dictionary = CharacterCatalog.get_info(id)
		var accent: Color = GRASS
		var accent_value: Variant = info.get("accent_color")
		if accent_value is Color:
			accent = accent_value

		var selected: bool = id == _selected_id
		card.add_theme_stylebox_override("panel", _make_card_style(accent, selected))
		var selected_label: Label = card.get_node("Margin/Column/Footer/Selected")
		selected_label.text = "✓ 已出战" if selected else ""
		selected_label.add_theme_color_override("font_color", accent.darkened(0.50))
	_apply_static_text()


func _apply_static_text() -> void:
	var detail: Label = %DetailLabel
	var start_range: int = Constants.INITIAL_BLAST_RANGE
	var start_speed: int = roundi(Constants.INITIAL_MOVE_SPEED)
	var perk_text: String = ""
	match _selected_id:
		&"claude":
			perk_text = "  /  开局护盾 ×1"
		&"gpt":
			start_range = mini(Constants.INITIAL_BLAST_RANGE + Constants.TALENT_GPT_RANGE_BONUS, Constants.MAX_BLAST_RANGE)
			perk_text = "  /  天赋火力加成"
		&"grok":
			perk_text = "  /  开局自带踢弹"
		&"deepseek":
			start_speed = roundi(minf(Constants.INITIAL_MOVE_SPEED + Constants.TALENT_DEEPSEEK_SPEED_BONUS, Constants.MAX_MOVE_SPEED))
			perk_text = "  /  移速 %d" % start_speed
	detail.text = "生命 %d  /  Token 容量 %d  /  爆炸范围 %d 格（含中心）  /  %d 秒引爆%s" % [
		Constants.INITIAL_HEALTH,
		Constants.INITIAL_TOKEN_CAPACITY,
		start_range,
		int(Constants.TOKEN_FUSE_SECONDS),
		perk_text,
	]
	var hint: Label = %HintLabel
	hint.text = "%d × %d 格 · 无时间限制 · 淘汰可幽灵复仇" % [
		Constants.GRID_SIZE.x,
		Constants.GRID_SIZE.y,
	]


func _build_difficulty_selector() -> void:
	var info_row: HBoxContainer = get_node_or_null("Margin/Layout/InfoBar/InfoMargin/InfoRow") as HBoxContainer
	if info_row == null:
		return
	var group := HBoxContainer.new()
	group.name = "DifficultySelector"
	group.add_theme_constant_override("separation", 8)
	info_row.add_child(group)

	var caption := Label.new()
	caption.text = "  |  机器人难度："
	caption.add_theme_font_override("font", FONT_BOLD)
	caption.add_theme_font_size_override("font_size", 18)
	caption.add_theme_color_override("font_color", INK)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	group.add_child(caption)

	for diff_id: StringName in Session.VALID_BOT_DIFFICULTIES:
		var btn := Button.new()
		btn.name = "DifficultyButton_" + String(diff_id)
		btn.text = Session.get_bot_difficulty_label(diff_id)
		btn.custom_minimum_size = Vector2(72.0, 34.0)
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
		var bg: Color = GRASS if active else CREAM
		var hover_bg: Color = GRASS_HOVER if active else CARD_IDLE
		var fg: Color = INK if active else MUTED_INK
		btn.add_theme_font_override("font", FONT_BOLD)
		btn.add_theme_font_size_override("font_size", 16)
		btn.add_theme_stylebox_override("normal", _make_round_style(bg, 10))
		btn.add_theme_stylebox_override("hover", _make_round_style(hover_bg, 10))
		btn.add_theme_stylebox_override("pressed", _make_round_style(GRASS.darkened(0.08), 10))
		btn.add_theme_color_override("font_color", fg)
		btn.add_theme_color_override("font_hover_color", INK)
		btn.add_theme_color_override("font_pressed_color", INK)


func _style_buttons() -> void:
	_style_button(
		_back_button, BUTTON_DEEP, BUTTON_DEEP_HOVER, BUTTON_DEEP_PRESSED, CREAM
	)
	_style_button(_confirm_button, GRASS, GRASS_HOVER, GRASS.darkened(0.08), INK)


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
	return style


func _make_card_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(22)
	style.set_border_width_all(3 if selected else 2)
	style.anti_aliasing = true
	if selected:
		style.bg_color = accent.lerp(CREAM, 0.66)
		style.border_color = accent.darkened(0.35)
		style.shadow_color = Color(accent.r * 0.4, accent.g * 0.4, accent.b * 0.4, 0.28)
		style.shadow_size = 12
		style.shadow_offset = Vector2(0, 5)
	else:
		style.bg_color = Color(0.965, 0.972, 0.942, 0.96)
		style.border_color = Color(0.83, 0.87, 0.79, 1.0)
		style.shadow_color = Color(0.08, 0.18, 0.12, 0.08)
		style.shadow_size = 5
		style.shadow_offset = Vector2(0, 2)
	return style


func _on_card_gui_input(event: InputEvent, id: StringName) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			_select_character(id)


func _select_character(id: StringName) -> void:
	if _navigating or id == _selected_id or not CharacterCatalog.is_valid(id):
		return
	_selected_id = id
	Audio.play_sfx(&"ui_confirm")
	_refresh_cards()


func _on_back_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	_change_scene(TITLE_SCENE_PATH)


func _on_confirm_pressed() -> void:
	if _navigating or not CharacterCatalog.is_valid(_selected_id):
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	if not Session.set_selected_character(_selected_id):
		_navigating = false
		push_error("无法保存所选角色：%s" % String(_selected_id))
		return
	_change_scene(MAP_SCENE_PATH)


func _change_scene(path: String) -> void:
	var error: int = get_tree().change_scene_to_file(path)
	if error != OK:
		_navigating = false
		push_error("场景切换失败：%s（错误码 %d）" % [path, error])


func _play_hover() -> void:
	Audio.play_sfx(&"ui_hover")