class_name TitleScreen
extends Control

const CHARACTER_SELECT_SCENE: String = "res://scenes/screens/character_select_screen.tscn"
const BOLD_FONT: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const CARD_SIZE: Vector2 = Vector2(218.0, 266.0)
const CARD_STEP: Vector2 = Vector2(246.0, 296.0)
const CARD_COLUMN_DROP: float = 54.0
const CARD_BACKGROUND_FALLBACK: Color = Color(0.96, 0.945, 0.895)
const CARD_TEXT_COLOR: Color = Color(0.14, 0.26, 0.19)

@onready var _cards_root: Control = $CharacterCards
@onready var _start_button: Button = $StartButton
@onready var _exit_button: Button = $ExitButton

var _navigating: bool = false
var _showcase_cards: Array[Control] = []
var _showcase_base_ys: Array[float] = []
var _idle_elapsed: float = 0.0
var _intro_done: bool = false


func _ready() -> void:
	Audio.play_music(&"menu")
	_mount_backdrop()
	_polish_hero_ui()
	_wire_button(_start_button, _on_start_pressed)
	_wire_button(_exit_button, _on_exit_pressed)
	_build_character_cards()
	_start_button.grab_focus()


func _process(delta: float) -> void:
	if not _intro_done:
		return
	_idle_elapsed += delta
	for i: int in range(mini(_showcase_cards.size(), _showcase_base_ys.size())):
		var card: Control = _showcase_cards[i]
		if is_instance_valid(card):
			card.position.y = _showcase_base_ys[i] + sin(_idle_elapsed * 1.8 + float(i) * 1.15) * 4.5


func _mount_backdrop() -> void:
	var backdrop := PastelGardenBackdrop.new()
	backdrop.name = "PastelGardenBackdrop"
	add_child(backdrop)
	move_child(backdrop, 3)


func _polish_hero_ui() -> void:
	var tag: Label = get_node_or_null("TagLabel") as Label
	if tag != null:
		tag.text = "✦  粉彩 AI 泡泡堂竞技  ·  双模式畅玩  ✦"
		tag.add_theme_font_override("font", BOLD_FONT)
		tag.add_theme_color_override("font_color", Color(0.28, 0.48, 0.30, 1.0))

	var title: Label = get_node_or_null("TitleLabel") as Label
	if title != null:
		title.add_theme_color_override("font_shadow_color", Color(0.62, 0.78, 0.44, 0.38))
		title.add_theme_constant_override("shadow_offset_x", 0)
		title.add_theme_constant_override("shadow_offset_y", 4)

	var desc: Label = get_node_or_null("DescLabel") as Label
	if desc != null:
		desc.text = "四位专属天赋 AI 伙伴，生存战与 90 秒淘金战自由切换。\n踢弹合体、寒冰冻结、三连炎爆与花园奇遇，每局都是高能大乱斗！"

	var info_label: Label = get_node_or_null("InfoLabel") as Label
	if info_label != null:
		if Session.matches_played > 0:
			info_label.text = "战绩：胜场 %d / %d  ·  最高连胜 %d  ·  总淘汰 %d" % [
				Session.wins,
				Session.matches_played,
				Session.best_win_streak,
				Session.total_eliminations,
			]
			info_label.add_theme_color_override("font_color", Color(0.24, 0.42, 0.28, 1.0))
			info_label.add_theme_font_override("font", BOLD_FONT)
		else:
			info_label.text = "生存战 / 淘金战 90s  ·  1 位玩家 + 3 位智能机器人"

	var footer: Label = get_node_or_null("FooterLabel") as Label
	if footer != null:
		footer.text = "WASD / 方向键 移动    SPACE 放弹 / 释放武器    顶撞踢弹合体    ESC 暂停"

	var ver: Label = get_node_or_null("VersionLabel") as Label
	if ver != null:
		ver.text = "Token Garden · v1.0"

	# 升级主按钮质感：圆角描边 + 柔和投影
	_start_button.text = "开始花园对局  →"
	_start_button.add_theme_font_size_override("font_size", 22)
	var start_normal := _make_pill_style(Color(0.69, 0.85, 0.46), Color(0.32, 0.54, 0.26), 16, 2, 8)
	var start_hover := _make_pill_style(Color(0.77, 0.91, 0.55), Color(0.24, 0.46, 0.22), 16, 2, 12)
	var start_pressed := _make_pill_style(Color(0.58, 0.76, 0.36), Color(0.18, 0.36, 0.18), 16, 2, 4)
	_start_button.add_theme_stylebox_override("normal", start_normal)
	_start_button.add_theme_stylebox_override("hover", start_hover)
	_start_button.add_theme_stylebox_override("focus", start_hover)
	_start_button.add_theme_stylebox_override("pressed", start_pressed)

	_exit_button.flat = false
	_exit_button.offset_top = 482.0
	_exit_button.offset_bottom = 516.0
	_exit_button.add_theme_stylebox_override("normal", _make_pill_style(Color(0.95, 0.94, 0.89, 0.92), Color(0.76, 0.80, 0.72), 10, 1, 2))
	_exit_button.add_theme_stylebox_override("hover", _make_pill_style(Color(0.90, 0.93, 0.85), Color(0.56, 0.68, 0.50), 10, 1, 4))


func _make_pill_style(bg: Color, border: Color, radius: int, border_w: int, shadow_sz: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(0.08, 0.18, 0.12, 0.15)
	s.shadow_size = shadow_sz
	s.shadow_offset = Vector2(0, 3)
	s.anti_aliasing = true
	return s


func _wire_button(button: Button, action: Callable) -> void:
	button.mouse_entered.connect(Audio.play_sfx.bind(&"ui_hover"))
	button.pressed.connect(Audio.play_sfx.bind(&"ui_confirm"))
	button.pressed.connect(action)


func _build_character_cards() -> void:
	_showcase_cards.clear()
	_showcase_base_ys.clear()
	var ids: Array[StringName] = CharacterCatalog.get_ids()
	for index in ids.size():
		var card: Control = _create_card(CharacterCatalog.get_info(ids[index]), index)
		_cards_root.add_child(card)
		_showcase_cards.append(card)
		_showcase_base_ys.append(card.position.y)
	_animate_intro(_showcase_cards)


func _create_card(info: Dictionary, index: int) -> Control:
	var column: int = index % 2
	var row: int = index / 2
	var top: float = row * CARD_STEP.y - 16.0
	if column == 1:
		top += CARD_COLUMN_DROP

	var accent: Color = info.get("accent_color", CARD_BACKGROUND_FALLBACK) as Color
	var card := Panel.new()
	card.name = "Card_%s" % String(info.get("id", "unknown"))
	card.position = Vector2(column * CARD_STEP.x, top)
	card.size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _create_card_style(accent))

	# 立绘柔和光晕底盘
	var halo := Panel.new()
	halo.position = Vector2(18.0, 14.0)
	halo.size = Vector2(CARD_SIZE.x - 36.0, CARD_SIZE.y - 98.0)
	halo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var halo_style := StyleBoxFlat.new()
	halo_style.bg_color = accent.lerp(Color(1.0, 0.995, 0.97), 0.78)
	halo_style.set_corner_radius_all(22)
	halo.add_theme_stylebox_override("panel", halo_style)
	card.add_child(halo)

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = _load_portrait(info)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.position = Vector2(16.0, 12.0)
	portrait.size = Vector2(CARD_SIZE.x - 32.0, CARD_SIZE.y - 92.0)
	card.add_child(portrait)

	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.text = "%s · %s" % [String(info.get("display_name", "")), String(info.get("title", ""))]
	name_label.add_theme_font_override("font", BOLD_FONT)
	name_label.add_theme_font_size_override("font_size", 17)
	name_label.add_theme_color_override("font_color", CARD_TEXT_COLOR)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.position = Vector2(16.0, CARD_SIZE.y - 74.0)
	name_label.size = Vector2(CARD_SIZE.x - 32.0, 26.0)
	card.add_child(name_label)

	var talent_pill := PanelContainer.new()
	talent_pill.position = Vector2(14.0, CARD_SIZE.y - 42.0)
	talent_pill.size = Vector2(CARD_SIZE.x - 28.0, 28.0)
	talent_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tp_style := StyleBoxFlat.new()
	tp_style.bg_color = accent.lerp(Color(1.0, 0.99, 0.95), 0.62)
	tp_style.set_corner_radius_all(10)
	tp_style.set_content_margin_all(4)
	talent_pill.add_theme_stylebox_override("panel", tp_style)
	var talent_lbl := Label.new()
	talent_lbl.text = "%s · %s" % [String(info.get("talent_tag", "")), String(info.get("talent_desc", ""))]
	talent_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	talent_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	talent_lbl.add_theme_font_override("font", BOLD_FONT)
	talent_lbl.add_theme_font_size_override("font_size", 12)
	talent_lbl.add_theme_color_override("font_color", CARD_TEXT_COLOR)
	talent_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	talent_pill.add_child(talent_lbl)
	card.add_child(talent_pill)
	return card


func _create_card_style(accent: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = accent.lerp(CARD_BACKGROUND_FALLBACK, 0.68)
	style.border_color = accent.lerp(Color(0.20, 0.34, 0.24), 0.28)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0.08, 0.18, 0.12, 0.13)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 5)
	style.anti_aliasing = true
	return style


func _load_portrait(info: Dictionary) -> Texture2D:
	var path := String(info.get("portrait_select", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _animate_intro(cards: Array[Control]) -> void:
	for index in cards.size():
		var card: Control = cards[index]
		var target := card.position
		card.modulate.a = 0.0
		card.position = target + Vector2(0.0, 22.0)

		var delay: float = 0.07 * index
		var tween := create_tween().set_parallel(true)
		tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.tween_property(card, "modulate:a", 1.0, 0.32).set_delay(delay)
		tween.tween_property(card, "position", target, 0.42).set_delay(delay)
		if index == cards.size() - 1:
			tween.chain().tween_callback(func() -> void: _intro_done = true)


func _on_start_pressed() -> void:
	if _navigating:
		return
	if not ResourceLoader.exists(CHARACTER_SELECT_SCENE):
		push_error("找不到角色选择场景：%s" % CHARACTER_SELECT_SCENE)
		return

	_set_navigation_locked(true)
	var error := get_tree().change_scene_to_file(CHARACTER_SELECT_SCENE)
	if error != OK:
		_set_navigation_locked(false)
		push_error("切换到角色选择界面失败：错误码 %d" % error)


func _on_exit_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.stop_all_and_quit()


func _set_navigation_locked(locked: bool) -> void:
	_navigating = locked
	_start_button.disabled = locked
	_exit_button.disabled = locked
