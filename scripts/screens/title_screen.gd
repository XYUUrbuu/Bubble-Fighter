class_name TitleScreen
extends Control

const CHARACTER_SELECT_SCENE: String = "res://scenes/screens/character_select_screen.tscn"
const BOLD_FONT: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const CARD_SIZE: Vector2 = Vector2(210.0, 240.0)
const CARD_STEP: Vector2 = Vector2(238.0, 300.0)
const CARD_COLUMN_DROP: float = 70.0
const CARD_BACKGROUND_FALLBACK: Color = Color(0.937, 0.918, 0.855)
const CARD_TEXT_COLOR: Color = Color(0.18, 0.275, 0.212)

@onready var _cards_root: Control = $CharacterCards
@onready var _start_button: Button = $StartButton
@onready var _exit_button: Button = $ExitButton

var _navigating: bool = false


func _ready() -> void:
	Audio.play_music(&"menu")
	_wire_button(_start_button, _on_start_pressed)
	_wire_button(_exit_button, _on_exit_pressed)
	_build_character_cards()
	_start_button.grab_focus()


func _wire_button(button: Button, action: Callable) -> void:
	button.mouse_entered.connect(Audio.play_sfx.bind(&"ui_hover"))
	button.pressed.connect(Audio.play_sfx.bind(&"ui_confirm"))
	button.pressed.connect(action)


func _build_character_cards() -> void:
	var ids: Array[StringName] = CharacterCatalog.get_ids()
	var cards: Array[Control] = []
	for index in ids.size():
		var card: Control = _create_card(CharacterCatalog.get_info(ids[index]), index)
		_cards_root.add_child(card)
		cards.append(card)
	_animate_intro(cards)


func _create_card(info: Dictionary, index: int) -> Control:
	# 两列错落排布，右列整体下移，贴近标题页视觉参考
	var column: int = index % 2
	var row: int = index / 2
	var top: float = row * CARD_STEP.y
	if column == 1:
		top += CARD_COLUMN_DROP

	var card := Panel.new()
	card.name = "Card_%s" % String(info.get("id", "unknown"))
	card.position = Vector2(column * CARD_STEP.x, top)
	card.size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _create_card_style(info))

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	portrait.texture = _load_portrait(info)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.position = Vector2(10.0, 10.0)
	portrait.size = Vector2(CARD_SIZE.x - 20.0, CARD_SIZE.y - 68.0)
	card.add_child(portrait)

	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.text = String(info.get("display_name", ""))
	name_label.add_theme_font_override("font", BOLD_FONT)
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", CARD_TEXT_COLOR)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.position = Vector2(16.0, CARD_SIZE.y - 48.0)
	name_label.size = Vector2(CARD_SIZE.x - 32.0, 30.0)
	card.add_child(name_label)
	return card


func _create_card_style(info: Dictionary) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var accent: Variant = info.get("accent_color", CARD_BACKGROUND_FALLBACK)
	# 强调色偏深，按粉彩基准提亮后作为卡片底色，保证深绿名称可读
	style.bg_color = (accent as Color).lerp(CARD_BACKGROUND_FALLBACK, 0.42) if accent is Color else CARD_BACKGROUND_FALLBACK
	style.set_corner_radius_all(18)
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
		card.position = target + Vector2(0.0, 18.0)

		var delay: float = 0.06 * index
		var tween := create_tween().set_parallel(true)
		tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(card, "modulate:a", 1.0, 0.30).set_delay(delay)
		tween.tween_property(card, "position", target, 0.36).set_delay(delay)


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