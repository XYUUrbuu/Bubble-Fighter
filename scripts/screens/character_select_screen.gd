class_name CharacterSelectScreen
extends Control

const MODE_SELECT_SCENE_PATH: String = "res://scenes/screens/mode_select_screen.tscn"
const TITLE_SCENE_PATH: String = "res://scenes/screens/title_screen.tscn"
const MAP_SCENE_PATH: String = "res://scenes/screens/map_select_screen.tscn"

const INK: Color = Color(1.0, 0.98, 0.93, 1.0)
const TEXT_BRIGHT: Color = Color(0.18, 0.14, 0.11, 1.0)
const TEXT_MINT: Color = Color(0.38, 0.32, 0.27, 1.0)
const TEXT_MUTED: Color = Color(0.48, 0.42, 0.36, 1.0)
const CARD_CREAM: Color = Color(1.0, 0.992, 0.972, 0.96)
const CARD_BORDER_IDLE: Color = Color(0.86, 0.79, 0.67, 0.92)
const CTA_BURGUNDY: Color = Color(0.71, 0.27, 0.21, 1.0)
const CTA_BURGUNDY_HOVER: Color = Color(0.80, 0.33, 0.25, 1.0)
const GRASS: Color = Color(0.34, 0.72, 0.44, 1.0)
const GRASS_HOVER: Color = Color(0.42, 0.80, 0.52, 1.0)

const FONT_BOLD: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

@onready var _cards: Dictionary = {
	&"gpt": %CharacterCard_gpt,
	&"claude": %CharacterCard_claude,
	&"grok": %CharacterCard_grok,
	&"deepseek": %CharacterCard_deepseek,
	&"doubao": %CharacterCard_doubao,
}
@onready var _back_button: Button = %BackButton
@onready var _confirm_button: Button = %ConfirmButton

var _selected_id: StringName = &""
var _selected_p2_id: StringName = Session.DEFAULT_P2_CHARACTER_ID
var _active_slot: int = 1
var _p1_confirmed: bool = false
var _p2_confirmed: bool = false
var _conflict_notice: String = ""
var _hovered_id: StringName = &""
var _navigating: bool = false
var _backdrop: PastelGardenBackdrop = null
var _p1_toggle_btn: Button = null
var _p2_toggle_btn: Button = null
var _slot_p1_btn: Button = null
var _slot_p2_btn: Button = null
var _slot_row: HBoxContainer = null
var _solo_bar_spacer: Control = null
var _llm_config_btn: Button = null
var _llm_modal: LlmConfigModal = null
var _card_llm_badges: Dictionary = {}
var _two_player_keys_hint: Label = null
var _card_holos: Dictionary = {}
var _card_portraits: Dictionary = {}
var _card_shadows: Dictionary = {}
var _select_textures: Dictionary = {}
var _victory_textures: Dictionary = {}
var _title_anim_textures: Dictionary = {}
var _card_pose_vfx: Dictionary = {}
var _pose_tweens: Dictionary = {}
var _stat_bars: Dictionary = {}
var _stat_targets: Dictionary = {}
var _stat_values: Dictionary = {}
var _elapsed: float = 0.0
var _hover_bounce_elapsed: float = 0.0
var _confirm_hovered: bool = false


func _ready() -> void:
	_mount_backdrop()
	_polish_header_and_info_bar()
	_build_two_player_bar()
	_build_stat_bars_strip()
	_build_cards()
	_selected_id = _initial_selection()
	_selected_p2_id = Session.selected_p2_character_id if CharacterCatalog.is_valid(Session.selected_p2_character_id) else _next_distinct_id(_selected_id)
	if _selected_p2_id == _selected_id:
		_selected_p2_id = _next_distinct_id(_selected_id)
	_active_slot = 1
	_p1_confirmed = false
	_p2_confirmed = false
	_conflict_notice = ""
	_refresh_cards(false)
	call_deferred("_play_character_pose", _selected_id)
	_style_buttons()
	_back_button.focus_mode = Control.FOCUS_NONE
	_confirm_button.focus_mode = Control.FOCUS_NONE
	_back_button.pressed.connect(_on_back_pressed)
	_confirm_button.pressed.connect(_on_confirm_pressed)
	_back_button.mouse_entered.connect(_play_hover)
	_confirm_button.mouse_entered.connect(func() -> void:
		_confirm_hovered = true
		_play_hover()
	)
	_confirm_button.mouse_exited.connect(func() -> void: _confirm_hovered = false)


func _process(delta: float) -> void:
	_elapsed += delta
	var lerp_t: float = clampf(delta * 10.0, 0.0, 1.0)

	if _hovered_id != &"" and not is_pose_playing(_hovered_id):
		_hover_bounce_elapsed += delta

	# 卡片平滑缩放与悬停专属 3 帧预览视频欢快跳跃（未悬停时立绘完全静止）
	for id: StringName in CharacterCatalog.get_ids():
		var card: PanelContainer = _cards.get(id) as PanelContainer
		if card == null or not card.visible:
			continue
		card.pivot_offset = card.size * 0.5
		var is_sel: bool = id == _selected_id or (_is_p2_shown() and id == _selected_p2_id)
		var is_hov: bool = id == _hovered_id
		var target_scale: Vector2 = Vector2(1.032, 1.032) if is_sel else (Vector2(1.018, 1.018) if is_hov else Vector2.ONE)
		card.scale = card.scale.lerp(target_scale, lerp_t)
		card.z_index = 4 if is_sel else (3 if is_hov else 1)

		var shadow_node: Control = _card_shadows.get(id) as Control
		if shadow_node != null:
			shadow_node.queue_redraw()
		var portrait: TextureRect = _card_portraits.get(id) as TextureRect
		if portrait != null:
			portrait.pivot_offset = Vector2(portrait.size.x * 0.5, portrait.size.y * 0.90)
			if not is_pose_playing(id):
				var t_frames: Array = _title_anim_textures.get(id, []) as Array
				if is_hov and not t_frames.is_empty():
					# 仅在鼠标悬停时播放仿照预览视频的 3 帧蓄力轻蹲 -> 腾空欢呼 -> 轻柔闭眼落地循环
					var bounce: Dictionary = CharacterCatalog.sample_hover_bounce(_hover_bounce_elapsed)
					var f_i: int = clampi(int(bounce["frame"]), 0, t_frames.size() - 1)
					var f_tex: Texture2D = t_frames[f_i] as Texture2D
					if f_tex != null and portrait.texture != f_tex:
						portrait.texture = f_tex
					portrait.position = Vector2(0.0, float(bounce["offset_y"]))
					portrait.scale = bounce["scale"] as Vector2
					portrait.rotation = float(bounce["rotation"])
					portrait.modulate = Color.WHITE
				else:
					# 未悬停时保持干净静止立绘（零持续晃动、零自动切帧）
					var rest_tex: Texture2D = (
						_victory_textures.get(id) as Texture2D
						if is_sel
						else (t_frames[0] as Texture2D if not t_frames.is_empty() else _select_textures.get(id) as Texture2D)
					)
					if rest_tex != null and portrait.texture != rest_tex:
						portrait.texture = rest_tex
					portrait.position = portrait.position.lerp(Vector2.ZERO, lerp_t)
					if portrait.position.length_squared() < 0.04:
						portrait.position = Vector2.ZERO
					portrait.scale = portrait.scale.lerp(Vector2.ONE, lerp_t)
					if portrait.scale.distance_squared_to(Vector2.ONE) < 0.0001:
						portrait.scale = Vector2.ONE
					portrait.rotation = lerpf(portrait.rotation, 0.0, lerp_t)
					if absf(portrait.rotation) < 0.001:
						portrait.rotation = 0.0
					portrait.modulate = portrait.modulate.lerp(Color.WHITE, lerp_t)

	# 确认按钮柔和磁吸缩放
	_confirm_button.pivot_offset = _confirm_button.size * 0.5
	_confirm_button.scale = _confirm_button.scale.lerp(
		Vector2(1.04, 1.04) if _confirm_hovered else Vector2.ONE, lerp_t
	)

	# 属性能量条平滑插值
	for key: String in _stat_bars.keys():
		var bar: ProgressBar = _stat_bars[key] as ProgressBar
		if bar != null:
			var cur: float = float(_stat_values.get(key, 0.0))
			var tgt: float = float(_stat_targets.get(key, 0.0))
			cur = lerpf(cur, tgt, clampf(delta * 8.5, 0.0, 1.0))
			_stat_values[key] = cur
			bar.value = cur


func _mount_backdrop() -> void:
	for legacy_name: String in ["Background", "DecorTopRight", "DecorBottomLeft"]:
		var legacy: Control = get_node_or_null(legacy_name) as Control
		if legacy != null:
			legacy.visible = false
	_backdrop = PastelGardenBackdrop.new()
	_backdrop.name = "PastelGardenBackdrop"
	add_child(_backdrop)
	move_child(_backdrop, 0)


func _polish_header_and_info_bar() -> void:
	var is_sky_drop: bool = Session.is_sky_drop_mode()
	var mode_name: String = Session.get_game_mode_label()
	var crumb: Label = get_node_or_null("Margin/Layout/Header/Crumb") as Label
	if crumb != null:
		crumb.text = (
			"✦  TOKEN 花园  /  步骤 2/3 选择阵营  ·  落板求生 16人4大阵营  ✦"
			if is_sky_drop
			else "✦  TOKEN 花园  /  步骤 2/3 伙伴集结  ·  当前模式：%s  ✦" % mode_name
		)
		crumb.add_theme_font_override("font", FONT_BOLD)
		crumb.add_theme_font_size_override("font_size", 14)
		crumb.add_theme_color_override("font_color", Color(0.18, 0.48, 0.76, 1.0) if is_sky_drop else Color(0.64, 0.34, 0.22, 1.0))

	var title: Label = get_node_or_null("Margin/Layout/Header/Title") as Label
	if title != null:
		if is_sky_drop:
			title.text = "选择你的阵营"
		title.add_theme_color_override("font_color", Color(0.11, 0.31, 0.21, 1.0))
		title.add_theme_color_override("font_shadow_color", Color(1.0, 0.99, 0.94, 0.85))
		title.add_theme_constant_override("shadow_offset_y", 2)

	var subtitle: Label = get_node_or_null("Margin/Layout/Header/Subtitle") as Label
	if subtitle != null:
		subtitle.text = (
			"从五位 AI 伙伴中集结 4 大阵营各派 4 人同场竞技（共 16 人）！每人 1 条命，阵亡自动接管同形象队友，全灭才算失败。"
			if is_sky_drop
			else (
				"1~4 人自选阵容讨伐强化巨型 Boss！支持单人/双人同屏与自定义 AI 队友，无友伤协作救援、躲弹幕破甲通关。"
				if Session.is_boss_raid_mode()
				else "选择你的出战伙伴，每位角色都拥有专属开局天赋与欢呼动作。"
			)
		)
		subtitle.add_theme_font_size_override("font_size", 16)
		subtitle.add_theme_color_override("font_color", TEXT_MINT)

	var fair_label: Label = get_node_or_null("Margin/Layout/InfoBar/InfoMargin/InfoRow/FairLabel") as Label
	if fair_label != null:
		fair_label.text = "✦ 阵营规则" if is_sky_drop else ("✦ 讨伐规则" if Session.is_boss_raid_mode() else "✦ 战力配置")
		fair_label.add_theme_color_override("font_color", Color(0.18, 0.48, 0.76, 1.0) if is_sky_drop else Color(0.64, 0.34, 0.22, 1.0))

	var info_spacer: Control = get_node_or_null("Margin/Layout/InfoBar/InfoMargin/InfoRow/Spacer") as Control
	if info_spacer != null:
		info_spacer.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		info_spacer.custom_minimum_size = Vector2(20.0, 0.0)

	var detail_label: Label = get_node_or_null("%DetailLabel") as Label
	if detail_label != null:
		detail_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		detail_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		detail_label.clip_text = true
		detail_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		detail_label.add_theme_font_override("font", FONT_BOLD)
		detail_label.add_theme_color_override("font_color", TEXT_BRIGHT)

	var hint_label: Label = get_node_or_null("%HintLabel") as Label
	if hint_label != null:
		hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hint_label.clip_text = true
		hint_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hint_label.add_theme_color_override("font_color", TEXT_MUTED)


func _build_two_player_bar() -> void:
	var layout: VBoxContainer = get_node_or_null("Margin/Layout") as VBoxContainer
	var header: Node = get_node_or_null("Margin/Layout/Header")
	if layout == null or header == null:
		return
	var bar := HBoxContainer.new()
	bar.name = "TwoPlayerBar"
	bar.add_theme_constant_override("separation", 12)
	layout.add_child(bar)
	layout.move_child(bar, header.get_index() + 1)

	_p1_toggle_btn = Button.new()
	_p1_toggle_btn.name = "CharSoloButton"
	_p1_toggle_btn.text = "单人 1P"
	_p1_toggle_btn.custom_minimum_size = Vector2(96.0, 32.0)
	_p1_toggle_btn.focus_mode = Control.FOCUS_NONE
	_p1_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_p1_toggle_btn.pressed.connect(_set_two_player_mode.bind(false))
	bar.add_child(_p1_toggle_btn)

	_p2_toggle_btn = Button.new()
	_p2_toggle_btn.name = "CharTwoPlayerButton"
	_p2_toggle_btn.text = "★ 双人同屏 2P"
	_p2_toggle_btn.custom_minimum_size = Vector2(138.0, 32.0)
	_p2_toggle_btn.focus_mode = Control.FOCUS_NONE
	_p2_toggle_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_p2_toggle_btn.pressed.connect(_set_two_player_mode.bind(true))
	bar.add_child(_p2_toggle_btn)

	_slot_row = HBoxContainer.new()
	_slot_row.name = "PlayerSlotSelector"
	_slot_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slot_row.add_theme_constant_override("separation", 8)
	bar.add_child(_slot_row)

	_slot_p1_btn = Button.new()
	_slot_p1_btn.name = "PickP1SlotButton"
	_slot_p1_btn.text = "① 1P 选角"
	_slot_p1_btn.custom_minimum_size = Vector2(182.0, 32.0)
	_slot_p1_btn.focus_mode = Control.FOCUS_NONE
	_slot_p1_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_slot_p1_btn.pressed.connect(func() -> void:
		_set_active_slot(1)
	)
	_slot_row.add_child(_slot_p1_btn)

	var step_arrow := Label.new()
	step_arrow.text = "→"
	step_arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	step_arrow.add_theme_font_override("font", FONT_BOLD)
	step_arrow.add_theme_font_size_override("font_size", 15)
	step_arrow.add_theme_color_override("font_color", TEXT_MUTED)
	_slot_row.add_child(step_arrow)

	_slot_p2_btn = Button.new()
	_slot_p2_btn.name = "PickP2SlotButton"
	_slot_p2_btn.text = "② 2P 选角"
	_slot_p2_btn.custom_minimum_size = Vector2(182.0, 32.0)
	_slot_p2_btn.focus_mode = Control.FOCUS_NONE
	_slot_p2_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_slot_p2_btn.pressed.connect(func() -> void:
		_p1_confirmed = true
		_set_active_slot(2)
	)
	_slot_row.add_child(_slot_p2_btn)

	_two_player_keys_hint = Label.new()
	_two_player_keys_hint.name = "TwoPlayerKeysHint"
	_two_player_keys_hint.text = "1P: A/D+空格  |  2P: ←/→+回车  ·  按顺序先选 1P 再选 2P"
	_two_player_keys_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_two_player_keys_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_two_player_keys_hint.clip_text = true
	_two_player_keys_hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_two_player_keys_hint.add_theme_font_override("font", FONT_BOLD)
	_two_player_keys_hint.add_theme_font_size_override("font_size", 13)
	_two_player_keys_hint.add_theme_color_override("font_color", Color(0.20, 0.44, 0.68, 1.0))
	_slot_row.add_child(_two_player_keys_hint)

	_solo_bar_spacer = Control.new()
	_solo_bar_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_solo_bar_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(_solo_bar_spacer)

	_llm_config_btn = Button.new()
	_llm_config_btn.name = "CharLlmConfigButton"
	_llm_config_btn.text = "🧠 配置 AI 模型 API"
	_llm_config_btn.custom_minimum_size = Vector2(154.0, 32.0)
	_llm_config_btn.focus_mode = Control.FOCUS_NONE
	_llm_config_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_llm_config_btn.mouse_entered.connect(_play_hover)
	_llm_config_btn.pressed.connect(func() -> void:
		Audio.play_sfx(&"ui_confirm")
		if _llm_modal != null:
			_llm_modal.open_modal(_selected_id)
	)
	bar.add_child(_llm_config_btn)

	_llm_modal = LlmConfigModal.new()
	_llm_modal.closed.connect(_refresh_llm_ui)
	add_child(_llm_modal)


func _next_distinct_id(exclude_id: StringName) -> StringName:
	var order: Array[StringName] = CharacterCatalog.get_ids()
	var idx: int = order.find(exclude_id)
	if idx < 0:
		idx = 0
	return order[(idx + 1) % order.size()]


func _is_p2_shown() -> bool:
	return Session.two_player_enabled and (_active_slot == 2 or _p1_confirmed or _p2_confirmed)


func _set_active_slot(slot: int) -> void:
	var clamped: int = 2 if slot == 2 else 1
	if clamped == 2 and _selected_p2_id == _selected_id:
		_selected_p2_id = _next_distinct_id(_selected_id)
	_active_slot = clamped
	_conflict_notice = ""
	Audio.play_sfx(&"ui_hover")
	_refresh_cards(false)


func _set_two_player_mode(enabled: bool) -> void:
	if _navigating:
		return
	if Session.two_player_enabled != enabled:
		Audio.play_sfx(&"ui_confirm")
	Session.set_two_player_enabled(enabled)
	if enabled:
		_selected_p2_id = _next_distinct_id(_selected_id)
	_active_slot = 1
	_p1_confirmed = false
	_p2_confirmed = false
	_conflict_notice = ""
	_refresh_cards(false)


func _refresh_two_player_bar() -> void:
	var is_2p: bool = Session.two_player_enabled
	if _p1_toggle_btn != null:
		_style_pill_button(_p1_toggle_btn, not is_2p, GRASS)
	if _p2_toggle_btn != null:
		_style_pill_button(_p2_toggle_btn, is_2p, Color(0.18, 0.56, 0.88, 1.0))
	if _slot_row != null:
		_slot_row.visible = is_2p
	if _solo_bar_spacer != null:
		_solo_bar_spacer.visible = not is_2p
	var p1_name: String = String(CharacterCatalog.get_info(_selected_id).get("display_name", "1P"))
	var p2_name: String = String(CharacterCatalog.get_info(_selected_p2_id).get("display_name", "2P"))
	if _slot_p1_btn != null:
		if _active_slot == 1:
			_slot_p1_btn.text = "① 正在选 1P：%s" % p1_name
		else:
			_slot_p1_btn.text = "✔ 1P：%s (改选)" % p1_name
		_style_pill_button(_slot_p1_btn, _active_slot == 1, Color(0.22, 0.64, 0.38, 1.0))
	if _slot_p2_btn != null:
		if _active_slot == 2:
			_slot_p2_btn.text = "② 正在选 2P：%s" % p2_name
		elif _p2_confirmed:
			_slot_p2_btn.text = "✔ 2P：%s (改选)" % p2_name
		else:
			_slot_p2_btn.text = "② 2P 选角（待选）"
		_style_pill_button(_slot_p2_btn, _active_slot == 2, Color(0.18, 0.54, 0.88, 1.0))
	if _two_player_keys_hint != null:
		if _active_slot == 1:
			_two_player_keys_hint.text = "步 1/2：点卡选 1P（A/D+空格）· 2P 可按 ←/→"
		else:
			_two_player_keys_hint.text = "步 2/2：点卡选 2P（←/→+回车）· 不误改 1P"
	_refresh_llm_ui()
	_update_confirm_button_text()


func _refresh_llm_ui() -> void:
	var active_n: int = LlmBrain.get_configured_api_slot_count()
	if _llm_config_btn != null:
		_llm_config_btn.text = "🧠 AI 模型 (%d)" % active_n if active_n > 0 else "🧠 配置 AI 模型"
		_style_pill_button(_llm_config_btn, active_n > 0, Color(0.18, 0.52, 0.86, 1.0))
	for cid: StringName in CharacterCatalog.get_ids():
		var badge_panel: PanelContainer = _card_llm_badges.get(cid) as PanelContainer
		if badge_panel == null:
			continue
		var has_api: bool = LlmBrain.is_slot_api_ready(cid)
		badge_panel.visible = has_api
		if has_api:
			var blbl: Label = badge_panel.get_node_or_null("BadgeLabel") as Label
			if blbl != null:
				blbl.text = "🧠 " + LlmBrain.get_slot_short_model_label(cid)


func _update_confirm_button_text() -> void:
	if _confirm_button == null:
		return
	if Session.two_player_enabled:
		if _active_slot == 1 and not _p1_confirmed and not _p2_confirmed:
			_confirm_button.text = "确认 1P · 去选 2P  →"
		else:
			_confirm_button.text = "选定双阵营 · 选地图  →" if Session.is_sky_drop_mode() else "选定双方 · 选地图  →"
	else:
		_confirm_button.text = "选定阵营 · 选地图  →" if Session.is_sky_drop_mode() else "选择地图  →"


func _style_pill_button(btn: Button, active: bool, accent: Color) -> void:
	btn.add_theme_font_override("font", FONT_BOLD)
	btn.add_theme_font_size_override("font_size", 13)
	var st := StyleBoxFlat.new()
	st.bg_color = accent if active else Color(0.96, 0.94, 0.88, 0.94)
	st.border_color = accent.darkened(0.18) if active else Color(0.84, 0.78, 0.68, 0.85)
	st.set_border_width_all(1)
	st.set_corner_radius_all(12)
	btn.add_theme_stylebox_override("normal", st)
	var hov := st.duplicate() as StyleBoxFlat
	hov.bg_color = st.bg_color.lightened(0.08)
	btn.add_theme_stylebox_override("hover", hov)
	btn.add_theme_stylebox_override("pressed", st)
	var fg: Color = INK if active else TEXT_MINT
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)


func _build_stat_bars_strip() -> void:
	var layout: VBoxContainer = get_node_or_null("Margin/Layout") as VBoxContainer
	var info_bar: Node = get_node_or_null("Margin/Layout/InfoBar")
	if layout == null or info_bar == null:
		return

	var strip := HBoxContainer.new()
	strip.name = "HeroStatBars"
	strip.add_theme_constant_override("separation", 18)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(strip)
	layout.move_child(strip, info_bar.get_index() + 1)

	var defs: Array[Array] = [
		["power", "火力范围", Color(0.98, 0.56, 0.36)],
		["speed", "机动移速", Color(0.38, 0.86, 1.0)],
		["defense", "生存防护", Color(0.48, 0.94, 0.58)],
		["tactic", "战术连招", Color(0.98, 0.80, 0.34)],
	]
	for item: Array in defs:
		var key: String = String(item[0])
		var title_text: String = String(item[1])
		var col: Color = item[2] as Color

		var box := HBoxContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_theme_constant_override("separation", 10)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var lbl := Label.new()
		lbl.text = title_text
		lbl.add_theme_font_override("font", FONT_BOLD)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", TEXT_MINT)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)

		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size = Vector2(0.0, 12.0)
		bar.min_value = 0.0
		bar.max_value = 100.0
		bar.value = 50.0
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var bg_st := StyleBoxFlat.new()
		bg_st.bg_color = Color(0.92, 0.89, 0.82, 0.95)
		bg_st.set_corner_radius_all(6)
		bg_st.set_border_width_all(1)
		bg_st.border_color = Color(0.80, 0.74, 0.64, 0.75)
		bar.add_theme_stylebox_override("background", bg_st)

		var fill_st := StyleBoxFlat.new()
		fill_st.bg_color = col.darkened(0.08)
		fill_st.set_corner_radius_all(6)
		fill_st.shadow_color = Color(col.r, col.g, col.b, 0.24)
		fill_st.shadow_size = 4
		bar.add_theme_stylebox_override("fill", fill_st)

		box.add_child(bar)
		strip.add_child(box)
		_stat_bars[key] = bar
		_stat_values[key] = 50.0


func _unhandled_input(event: InputEvent) -> void:
	if _navigating or (_llm_modal != null and _llm_modal.visible):
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		_on_back_pressed()
		get_viewport().set_input_as_handled()
		return
	if Session.two_player_enabled:
		if event.is_action_pressed(&"p1_move_left"):
			_conflict_notice = ""
			_cycle_selection(-1, 1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"p1_move_right"):
			_conflict_notice = ""
			_cycle_selection(1, 1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"p2_move_left"):
			_conflict_notice = ""
			_cycle_selection(-1, 2)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"p2_move_right"):
			_conflict_notice = ""
			_cycle_selection(1, 2)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"place_token"):
			if _active_slot == 1:
				_p1_confirmed = true
				_active_slot = 2
				if _selected_p2_id == _selected_id:
					_selected_p2_id = _next_distinct_id(_selected_id)
				_conflict_notice = ""
				Audio.play_sfx(&"ui_confirm")
				_refresh_cards(true)
			elif _p2_confirmed:
				_on_confirm_pressed()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"p2_place_token") or event.is_action_pressed(&"ui_accept"):
			_on_confirm_pressed()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed(&"move_left") or event.is_action_pressed(&"ui_left"):
		_cycle_selection(-1, 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"move_right") or event.is_action_pressed(&"ui_right"):
		_cycle_selection(1, 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_accept"):
		_on_confirm_pressed()
		get_viewport().set_input_as_handled()


func _cycle_selection(step: int, slot: int = 1) -> void:
	var order: Array[StringName] = CharacterCatalog.get_ids()
	if slot == 2:
		if not _is_p2_shown():
			# 2P 首次用方向键选角时，从 1P 邻近的可用卡自然起步
			_selected_p2_id = _next_distinct_id(_selected_id)
			_p1_confirmed = true
			_p2_confirmed = true
			_active_slot = 2
			Audio.play_sfx(&"ui_confirm")
			_refresh_cards(true)
			_play_character_pose(_selected_p2_id)
			return
		var idx2: int = order.find(_selected_p2_id)
		if idx2 < 0:
			idx2 = 0
		var next_idx2: int = posmod(idx2 + step, order.size())
		if order[next_idx2] == _selected_id:
			next_idx2 = posmod(next_idx2 + step, order.size())
		_p1_confirmed = true
		_active_slot = 2
		_select_p2_character(order[next_idx2])
	else:
		var idx1: int = order.find(_selected_id)
		if idx1 < 0:
			idx1 = 0
		var next_idx1: int = posmod(idx1 + step, order.size())
		if Session.two_player_enabled and _p2_confirmed and order[next_idx1] == _selected_p2_id:
			next_idx1 = posmod(next_idx1 + step, order.size())
		_select_character(order[next_idx1])


func _build_cards() -> void:
	_card_holos.clear()
	_card_portraits.clear()
	_card_shadows.clear()
	_select_textures.clear()
	_victory_textures.clear()
	_card_pose_vfx.clear()
	_pose_tweens.clear()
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

		var accent: Color = GRASS
		var accent_value: Variant = info.get("accent_color")
		if accent_value is Color:
			accent = accent_value

		card.mouse_entered.connect(_on_card_hover.bind(id, true))
		card.mouse_exited.connect(_on_card_hover.bind(id, false))
		card.gui_input.connect(_on_card_gui_input.bind(id))
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

		var display_name: String = String(info.get("display_name", String(id)))
		var card_margin: MarginContainer = card.get_node_or_null("Margin") as MarginContainer
		if card_margin != null:
			card_margin.add_theme_constant_override("margin_left", 12)
			card_margin.add_theme_constant_override("margin_right", 12)
			card_margin.add_theme_constant_override("margin_top", 12)
			card_margin.add_theme_constant_override("margin_bottom", 12)
		var role_title: Label = card.get_node("Margin/Column/Footer/RoleTitle")
		var sel_lbl: Label = card.get_node("Margin/Column/Footer/Selected")
		var name_label: Label = card.get_node("Margin/Column/Name")
		name_label.text = display_name
		name_label.add_theme_font_size_override("font_size", 25)
		name_label.add_theme_color_override("font_color", TEXT_BRIGHT)
		role_title.text = String(info.get("title", ""))
		role_title.add_theme_font_size_override("font_size", 16)
		role_title.add_theme_color_override("font_color", TEXT_MINT)
		sel_lbl.add_theme_font_size_override("font_size", 14)
		_apply_card_talent_badge(card, info)
		_apply_card_portrait(card, id, info, display_name)

		var holo := HoloCardFx.new()
		holo.name = "HoloCardFx"
		holo.accent_color = accent.lightened(0.18)
		card.add_child(holo)
		_card_holos[id] = holo


func _on_card_hover(id: StringName, entered: bool) -> void:
	if entered:
		if _hovered_id != id:
			_hover_bounce_elapsed = 0.0
		_hovered_id = id
		_play_hover()
		var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
		if holo != null:
			holo.hovered = true
		var info: Dictionary = CharacterCatalog.get_info(id)
		var accent_value: Variant = info.get("accent_color")
		if _backdrop != null and accent_value is Color:
			_backdrop.set_theme_accent(accent_value as Color)
	else:
		if _hovered_id == id:
			_hovered_id = &""
			_hover_bounce_elapsed = 0.0
		var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
		if holo != null:
			holo.hovered = false
		_sync_backdrop_to_selected()


func _sync_backdrop_to_selected() -> void:
	if _backdrop == null:
		return
	var focus_id: StringName = _selected_p2_id if (Session.two_player_enabled and _active_slot == 2) else _selected_id
	var info: Dictionary = CharacterCatalog.get_info(focus_id)
	var accent_value: Variant = info.get("accent_color")
	if accent_value is Color:
		_backdrop.set_theme_accent(accent_value as Color)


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
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = Color(1.0, 0.985, 0.95, 1.0).lerp(accent, 0.16)
	pill_style.set_corner_radius_all(9)
	pill_style.content_margin_left = 4.0
	pill_style.content_margin_right = 4.0
	pill_style.content_margin_top = 4.0
	pill_style.content_margin_bottom = 4.0
	pill_style.set_border_width_all(1)
	pill_style.border_color = Color(accent.r, accent.g, accent.b, 0.58)
	pill.add_theme_stylebox_override("panel", pill_style)
	var label := Label.new()
	label.text = "%s · %s" % [talent_tag, talent_desc]
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", FONT_BOLD)
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", accent.darkened(0.42))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.add_child(label)
	var footer: Node = column.get_node_or_null("Footer")
	column.add_child(pill)
	if footer != null:
		column.move_child(pill, footer.get_index())


func _apply_card_portrait(
	card: PanelContainer, id: StringName, info: Dictionary, display_name: String
) -> void:
	var holder: Control = card.get_node("Margin/Column/PortraitHolder")
	holder.clip_contents = false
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

	var victory_tex: Texture2D = null
	var victory_path: String = String(info.get("portrait_victory", ""))
	if not victory_path.is_empty() and ResourceLoader.exists(victory_path):
		victory_tex = ResourceLoader.load(victory_path) as Texture2D

	_select_textures[id] = texture
	_victory_textures[id] = victory_tex if victory_tex != null else texture
	_title_anim_textures[id] = CharacterCatalog.get_title_portrait_textures(id)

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

	_card_portraits[id] = portrait
	var shadow := Control.new()
	shadow.name = "PoseShadow"
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shadow.draw.connect(_draw_portrait_shadow.bind(shadow, portrait, id, accent))
	holder.add_child(shadow)
	holder.move_child(shadow, portrait.get_index())
	_card_shadows[id] = shadow

	var pose_vfx := CharacterPoseVfx.new()
	pose_vfx.name = "PoseVfx"
	pose_vfx.bind_portrait(portrait)
	holder.add_child(pose_vfx)
	_card_pose_vfx[id] = pose_vfx

	# 右上角真实大模型绑定角标（仅当该角色配置了真实 API 模型时显现，如 GPT 角色运行 deepseek-chat！）
	var llm_pill := PanelContainer.new()
	llm_pill.name = "LlmBrainBadge"
	llm_pill.visible = false
	llm_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	llm_pill.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	llm_pill.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	llm_pill.offset_top = 6.0
	llm_pill.offset_right = -6.0
	var lps := StyleBoxFlat.new()
	lps.bg_color = Color(0.12, 0.42, 0.74, 0.92)
	lps.border_color = Color(0.82, 0.94, 1.0, 0.95)
	lps.set_border_width_all(1)
	lps.set_corner_radius_all(9)
	lps.content_margin_left = 7
	lps.content_margin_right = 7
	lps.content_margin_top = 2
	lps.content_margin_bottom = 2
	llm_pill.add_theme_stylebox_override("panel", lps)
	var lpl := Label.new()
	lpl.name = "BadgeLabel"
	lpl.text = ""
	lpl.add_theme_font_override("font", FONT_BOLD)
	lpl.add_theme_font_size_override("font_size", 11)
	lpl.add_theme_color_override("font_color", Color(1.0, 0.99, 0.95, 1.0))
	lpl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	llm_pill.add_child(lpl)
	holder.add_child(llm_pill)
	_card_llm_badges[id] = llm_pill
	fallback.add_theme_color_override("font_color", accent.darkened(0.25))
	var bg_st := StyleBoxFlat.new()
	bg_st.bg_color = Color(0.99, 0.975, 0.94, 0.95).lerp(accent, 0.14)
	bg_st.border_color = Color(accent.r, accent.g, accent.b, 0.36)
	bg_st.set_border_width_all(1)
	bg_st.set_corner_radius_all(20)
	backdrop.add_theme_stylebox_override("panel", bg_st)


func _draw_portrait_shadow(shadow_ctrl: Control, portrait: TextureRect, id: StringName, accent: Color) -> void:
	if shadow_ctrl.size.x < 16.0 or shadow_ctrl.size.y < 16.0:
		return
	var lift: float = maxf(0.0, -portrait.position.y) if is_instance_valid(portrait) else 0.0
	var shrink: float = clampf(1.0 - lift * 0.017, 0.50, 1.0)
	var foot_center := Vector2(shadow_ctrl.size.x * 0.5, shadow_ctrl.size.y - 11.0)
	if id == _selected_id or (_is_p2_shown() and id == _selected_p2_id):
		var halo_c: Color = Color(0.20, 0.58, 0.94) if (_is_p2_shown() and id == _selected_p2_id) else accent
		shadow_ctrl.draw_set_transform(foot_center, 0.0, Vector2(1.08, 0.25))
		shadow_ctrl.draw_circle(Vector2.ZERO, 58.0, Color(halo_c.r, halo_c.g, halo_c.b, 0.18 + 0.06 * shrink))
		shadow_ctrl.draw_arc(Vector2.ZERO, 54.0, 0.0, TAU, 32, Color(halo_c.r, halo_c.g, halo_c.b, 0.44 * shrink), 2.2, true)
	shadow_ctrl.draw_set_transform(foot_center, 0.0, Vector2(shrink, 0.24 * shrink))
	shadow_ctrl.draw_circle(Vector2.ZERO, 44.0, Color(0.24, 0.18, 0.12, 0.22 * shrink))
	shadow_ctrl.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _initial_selection() -> StringName:
	var stored: StringName = Session.selected_character_id
	if CharacterCatalog.is_valid(stored):
		return stored
	return Session.DEFAULT_CHARACTER_ID


func _refresh_cards(emit_pulse: bool = true) -> void:
	var selected_accent: Color = GRASS
	for id: StringName in CharacterCatalog.get_ids():
		var card: PanelContainer = _cards.get(id)
		if card == null or not card.visible:
			continue

		var info: Dictionary = CharacterCatalog.get_info(id)
		var accent: Color = GRASS
		var accent_value: Variant = info.get("accent_color")
		if accent_value is Color:
			accent = accent_value

		var is_p1: bool = id == _selected_id
		var is_p2: bool = _is_p2_shown() and id == _selected_p2_id
		var selected: bool = is_p1 or is_p2
		var card_accent: Color = Color(0.20, 0.56, 0.92) if is_p2 else accent
		if (Session.two_player_enabled and _active_slot == 2 and is_p2) or (not (Session.two_player_enabled and _active_slot == 2) and is_p1):
			selected_accent = card_accent
		card.add_theme_stylebox_override("panel", _make_card_style(card_accent, selected))
		var selected_label: Label = card.get_node("Margin/Column/Footer/Selected")
		if is_p1:
			if Session.two_player_enabled:
				selected_label.text = "✔ 1P 已选" if _p1_confirmed else "✦ 1P 选择"
				selected_label.add_theme_color_override("font_color", Color(0.14, 0.52, 0.28))
			else:
				selected_label.text = "✦ 已出战"
				selected_label.add_theme_color_override("font_color", accent.darkened(0.32))
		elif is_p2:
			selected_label.text = "✔ 2P 已选" if _p2_confirmed else "✦ 2P 预览"
			selected_label.add_theme_color_override("font_color", Color(0.16, 0.46, 0.82))
		else:
			selected_label.text = ""
		selected_label.add_theme_font_override("font", FONT_BOLD)

		var holo: HoloCardFx = _card_holos.get(id) as HoloCardFx
		if holo != null:
			holo.active = selected
			holo.accent_color = card_accent.lightened(0.20)

		# 未选中角色恢复安静待机立绘并清空欢呼特效；选中角色在跳跃 Pose 中切至手绘欢呼/比耶/点赞立绘
		if not selected:
			var prev_tw: Tween = _pose_tweens.get(id) as Tween
			if prev_tw != null and prev_tw.is_running():
				prev_tw.kill()
			var prev_vfx: CharacterPoseVfx = _card_pose_vfx.get(id) as CharacterPoseVfx
			if prev_vfx != null:
				prev_vfx.clear_pose()
			var p_node: TextureRect = _card_portraits.get(id) as TextureRect
			var t_frames: Array = _title_anim_textures.get(id, []) as Array
			var rest_tex: Texture2D = t_frames[0] as Texture2D if not t_frames.is_empty() else _select_textures.get(id) as Texture2D
			if p_node != null and rest_tex != null:
				p_node.texture = rest_tex
		elif not emit_pulse and not is_pose_playing(id):
			var p_node: TextureRect = _card_portraits.get(id) as TextureRect
			var vic_tex: Texture2D = _victory_textures.get(id) as Texture2D
			if p_node != null and vic_tex != null:
				p_node.texture = vic_tex

		if selected and emit_pulse and _backdrop != null:
			_backdrop.trigger_pulse(card.global_position + card.size * 0.5, accent)

	_sync_backdrop_to_selected()
	_refresh_info_bar_style(selected_accent)
	_refresh_two_player_bar()
	_apply_static_text()


func _refresh_info_bar_style(accent: Color) -> void:
	var info_bar: PanelContainer = get_node_or_null("Margin/Layout/InfoBar") as PanelContainer
	if info_bar == null:
		return
	var s := StyleBoxFlat.new()
	s.bg_color = CARD_CREAM
	s.set_corner_radius_all(16)
	s.set_border_width_all(2)
	s.border_color = accent.lerp(CARD_BORDER_IDLE, 0.35)
	s.shadow_color = Color(0.28, 0.22, 0.16, 0.10)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0, 3)
	info_bar.add_theme_stylebox_override("panel", s)


func _apply_static_text() -> void:
	var detail: Label = %DetailLabel
	var inspect_id: StringName = _selected_p2_id if (Session.two_player_enabled and _active_slot == 2) else _selected_id
	var fair_label: Label = get_node_or_null("Margin/Layout/InfoBar/InfoMargin/InfoRow/FairLabel") as Label
	if fair_label != null:
		if Session.two_player_enabled:
			var is_p2_inspect: bool = _active_slot == 2
			fair_label.text = "✦ 2P 战力配置" if is_p2_inspect else "✦ 1P 战力配置"
			fair_label.add_theme_color_override("font_color", Color(0.16, 0.46, 0.82, 1.0) if is_p2_inspect else Color(0.16, 0.54, 0.30, 1.0))
		else:
			fair_label.text = "✦ 阵营规则" if Session.is_sky_drop_mode() else ("✦ 讨伐规则" if Session.is_boss_raid_mode() else "✦ 战力配置")
			fair_label.add_theme_color_override("font_color", Color(0.18, 0.48, 0.76, 1.0) if Session.is_sky_drop_mode() else Color(0.64, 0.34, 0.22, 1.0))

	var start_cap: int = Constants.INITIAL_TOKEN_CAPACITY
	var start_range: int = Constants.INITIAL_BLAST_RANGE
	var start_speed: int = roundi(Constants.INITIAL_MOVE_SPEED)
	var fuse_text: String = "%d 秒引爆" % int(Constants.TOKEN_FUSE_SECONDS)
	var perk_text: String = ""
	_stat_targets = {"power": 58.0, "speed": 62.0, "defense": 62.0, "tactic": 55.0}
	match inspect_id:
		&"claude":
			perk_text = "  /  开局护盾 ×1"
			_stat_targets = {"power": 60.0, "speed": 62.0, "defense": 96.0, "tactic": 66.0}
		&"gpt":
			start_range = mini(Constants.INITIAL_BLAST_RANGE + Constants.TALENT_GPT_RANGE_BONUS, Constants.MAX_BLAST_RANGE)
			perk_text = "  /  天赋火力加成"
			_stat_targets = {"power": 96.0, "speed": 62.0, "defense": 64.0, "tactic": 64.0}
		&"grok":
			perk_text = "  /  开局自带踢弹"
			_stat_targets = {"power": 66.0, "speed": 66.0, "defense": 62.0, "tactic": 98.0}
		&"deepseek":
			start_speed = roundi(minf(Constants.INITIAL_MOVE_SPEED + Constants.TALENT_DEEPSEEK_SPEED_BONUS, Constants.MAX_MOVE_SPEED))
			perk_text = "  /  移速 %d" % start_speed
			_stat_targets = {"power": 60.0, "speed": 96.0, "defense": 62.0, "tactic": 74.0}
		&"doubao":
			start_cap = mini(Constants.INITIAL_TOKEN_CAPACITY + Constants.TALENT_DOUBAO_CAPACITY_BONUS, Constants.MAX_TOKEN_CAPACITY)
			fuse_text = "%.1fs 速爆" % (Constants.TOKEN_FUSE_SECONDS * Constants.TALENT_DOUBAO_FUSE_MULTIPLIER)
			perk_text = "  /  双弹连放 · 连爆回能"
			_stat_targets = {"power": 74.0, "speed": 70.0, "defense": 68.0, "tactic": 94.0}
	var hint: Label = %HintLabel
	if not _conflict_notice.is_empty():
		hint.text = _conflict_notice
		hint.add_theme_color_override("font_color", Color(0.78, 0.24, 0.18, 1.0))
	else:
		hint.add_theme_color_override("font_color", TEXT_MUTED)
	if Session.is_sky_drop_mode():
		detail.text = "阵营 4 人（全场 16 人）  /  每人 1 命  /  每波倒计时瞬隐现存 1/3 地板  /  无路按空格跨空跳跃"
		if _conflict_notice.is_empty():
			var p1_sd: String = String(CharacterCatalog.get_info(_selected_id).get("display_name", "1P"))
			var p2_sd: String = String(CharacterCatalog.get_info(_selected_p2_id).get("display_name", "2P"))
			hint.text = (
				"★ 1P %s vs 2P %s 阵营（1P: WASD+空格  |  2P: 方向键+回车）" % [p1_sd, p2_sd]
				if _is_p2_shown()
				else (
					"★ 请先点击卡片确定 1P 阵营，再为 2P 挑选对手阵营！"
					if Session.two_player_enabled
					else "★ 阵亡接管：你操控的成员阵亡后，自动随机接管同形象存活队友；该阵营 4 人全灭才出局！"
				)
			)
		return
	if Session.is_boss_raid_mode():
		detail.text = "Boss 突袭 · 3 命无友伤 / 容量 %d / 范围 %d 格 / %s%s" % [start_cap, start_range, fuse_text, perk_text]
		if _conflict_notice.is_empty():
			var p1_name: String = String(CharacterCatalog.get_info(_selected_id).get("display_name", "1P"))
			var p2_name: String = String(CharacterCatalog.get_info(_selected_p2_id).get("display_name", "2P"))
			hint.text = (
				"★ 1P %s + 2P %s 讨伐强化 Boss（地图页可自选 AI 数量）" % [p1_name, p2_name]
				if _is_p2_shown()
				else (
					"★ 请先点击卡片确定 1P 英雄，随后为 2P 挑选搭档！"
					if Session.two_player_enabled
					else "★ 强化 Boss 突袭：用炸弹、踢弹与大招 [E] 破甲讨伐（地图页可自选 AI 数量）"
				)
			)
		return
	detail.text = "生命 %d  /  Token 容量 %d  /  爆炸范围 %d 格（含中心）  /  %s%s" % [
		Constants.INITIAL_HEALTH,
		start_cap,
		start_range,
		fuse_text,
		perk_text,
	]
	if _conflict_notice.is_empty():
		var sel_info: Dictionary = CharacterCatalog.get_info(inspect_id)
		var ult_name: String = String(sel_info.get("ultimate_name", "花园终极技"))
		var ult_desc: String = String(sel_info.get("ultimate_desc", ""))
		if Session.two_player_enabled:
			var p1_n: String = String(CharacterCatalog.get_info(_selected_id).get("display_name", "1P"))
			var p2_n: String = String(CharacterCatalog.get_info(_selected_p2_id).get("display_name", "2P"))
			if _is_p2_shown():
				hint.text = "★ 1P %s vs 2P %s  ·  当前预览大招：%s（%s）" % [p1_n, p2_n, ult_name, ult_desc]
			else:
				hint.text = "★ 请先点击角色卡确定 1P，再挑选 2P · 1P 终极技 [E]：%s" % ult_name
		else:
			hint.text = "★ 终极技 [E]：%s — %s" % [ult_name, ult_desc]


func _style_buttons() -> void:
	_back_button.text = "←  重选模式"
	_back_button.add_theme_font_override("font", FONT_BOLD)
	_back_button.add_theme_font_size_override("font_size", 19)
	_back_button.add_theme_stylebox_override(
		"normal",
		_make_glow_style(CARD_CREAM, CARD_BORDER_IDLE, 20, 2, Color(0.26, 0.20, 0.14, 0.12), 8),
	)
	_back_button.add_theme_stylebox_override(
		"hover",
		_make_glow_style(Color(1.0, 0.99, 0.96, 1.0), Color(0.76, 0.52, 0.40, 0.92), 20, 2, Color(0.32, 0.22, 0.14, 0.18), 10),
	)
	_back_button.add_theme_stylebox_override(
		"pressed",
		_make_glow_style(Color(0.95, 0.91, 0.85, 1.0), CARD_BORDER_IDLE, 20, 2, Color(0.20, 0.16, 0.12, 0.10), 4),
	)
	_back_button.add_theme_color_override("font_color", TEXT_BRIGHT)
	_back_button.add_theme_color_override("font_hover_color", CTA_BURGUNDY)
	_back_button.add_theme_color_override("font_pressed_color", CTA_BURGUNDY)

	_update_confirm_button_text()
	_confirm_button.add_theme_font_override("font", FONT_BOLD)
	_confirm_button.add_theme_font_size_override("font_size", 22)
	_confirm_button.add_theme_stylebox_override(
		"normal",
		_make_glow_style(CTA_BURGUNDY, Color(0.96, 0.85, 0.62, 0.96), 24, 3, Color(0.38, 0.14, 0.10, 0.30), 14),
	)
	_confirm_button.add_theme_stylebox_override(
		"hover",
		_make_glow_style(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 24, 3, Color(0.50, 0.20, 0.14, 0.38), 18),
	)
	_confirm_button.add_theme_stylebox_override(
		"focus",
		_make_glow_style(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 24, 3, Color(0.50, 0.20, 0.14, 0.38), 18),
	)
	_confirm_button.add_theme_stylebox_override(
		"pressed",
		_make_glow_style(CTA_BURGUNDY.darkened(0.14), Color(0.90, 0.76, 0.56, 0.95), 24, 3, Color(0.28, 0.10, 0.08, 0.24), 8),
	)
	_confirm_button.add_theme_color_override("font_color", INK)
	_confirm_button.add_theme_color_override("font_hover_color", INK)
	_confirm_button.add_theme_color_override("font_focus_color", INK)
	_confirm_button.add_theme_color_override("font_pressed_color", INK)


func _make_glow_style(
	bg: Color, border: Color, radius: int, border_w: int, shadow_col: Color, shadow_sz: int
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_w)
	style.set_corner_radius_all(radius)
	style.shadow_color = shadow_col
	style.shadow_size = shadow_sz
	style.shadow_offset = Vector2(0, 4)
	style.anti_aliasing = true
	return style


func _make_card_style(accent: Color, selected: bool) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(22)
	style.set_border_width_all(3 if selected else 2)
	style.anti_aliasing = true
	if selected:
		style.bg_color = Color(1.0, 0.996, 0.982, 0.99).lerp(accent, 0.07)
		style.border_color = accent.darkened(0.10)
		style.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
		style.shadow_size = 18
		style.shadow_offset = Vector2(0, 6)
	else:
		style.bg_color = CARD_CREAM
		style.border_color = CARD_BORDER_IDLE
		style.shadow_color = Color(0.26, 0.20, 0.14, 0.10)
		style.shadow_size = 8
		style.shadow_offset = Vector2(0, 3)
	return style


func _on_card_gui_input(event: InputEvent, id: StringName) -> void:
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event as InputEventMouseButton
		if mouse_event.button_index == MOUSE_BUTTON_LEFT and mouse_event.pressed:
			if Session.two_player_enabled:
				if _active_slot == 1:
					_conflict_notice = ""
					_p1_confirmed = true
					_select_character(id)
					# 仅在 1P 选完后自然进入第 2 步选 2P，之后停留在 2P 绝不来回横跳！
					_active_slot = 2
					if _selected_p2_id == _selected_id:
						_selected_p2_id = _next_distinct_id(_selected_id)
					_refresh_cards(false)
				else:
					if id == _selected_id:
						var p1_n: String = String(CharacterCatalog.get_info(_selected_id).get("display_name", "1P"))
						_conflict_notice = "⚠ %s 已由 1P 选定，请为 2P 挑选其他伙伴（或点上方「1P」改选）" % p1_n
						Audio.play_sfx(&"ui_hover")
						_apply_static_text()
					else:
						_conflict_notice = ""
						_p2_confirmed = true
						_select_p2_character(id)
			else:
				if id == _selected_id and not _navigating:
					Audio.play_sfx(&"ui_confirm")
					_play_character_pose(id)
				else:
					_select_character(id)


func _select_character(id: StringName) -> void:
	if _navigating or not CharacterCatalog.is_valid(id):
		return
	if id == _selected_id:
		Audio.play_sfx(&"ui_confirm")
		_refresh_cards(false)
		_play_character_pose(id)
		return
	_selected_id = id
	if Session.two_player_enabled and _selected_p2_id == _selected_id:
		_selected_p2_id = _next_distinct_id(_selected_id)
		_p2_confirmed = false
	Audio.play_sfx(&"ui_confirm")
	_refresh_cards(true)
	_play_character_pose(id)


func _select_p2_character(id: StringName) -> void:
	if _navigating or not CharacterCatalog.is_valid(id):
		return
	_p2_confirmed = true
	if id == _selected_p2_id:
		Audio.play_sfx(&"ui_confirm")
		_refresh_cards(false)
		_play_character_pose(id)
		return
	if id == _selected_id:
		_selected_id = _next_distinct_id(id)
	_selected_p2_id = id
	Audio.play_sfx(&"ui_confirm")
	_refresh_cards(true)
	_play_character_pose(id)


func is_pose_playing(id: StringName) -> bool:
	var tw: Tween = _pose_tweens.get(id) as Tween
	return tw != null and tw.is_running()


func _play_character_pose(id: StringName) -> void:
	var portrait: TextureRect = _card_portraits.get(id) as TextureRect
	if portrait == null:
		return
	var prev_tw: Tween = _pose_tweens.get(id) as Tween
	if prev_tw != null and prev_tw.is_running():
		prev_tw.kill()

	var sel_tex: Texture2D = _select_textures.get(id) as Texture2D
	var vic_tex: Texture2D = _victory_textures.get(id) as Texture2D
	if sel_tex != null:
		portrait.texture = sel_tex

	portrait.pivot_offset = portrait.size * 0.5
	portrait.position = Vector2.ZERO
	portrait.scale = Vector2.ONE
	portrait.rotation = 0.0
	portrait.modulate = Color.WHITE

	var vfx: CharacterPoseVfx = _card_pose_vfx.get(id) as CharacterPoseVfx
	if vfx != null:
		vfx.trigger_pose(id)

	var swap_to_victory: Callable = func() -> void:
		if is_instance_valid(portrait) and vic_tex != null:
			portrait.texture = vic_tex

	var tw: Tween = create_tween()
	_pose_tweens[id] = tw

	# 复刻预览视频「蓄力下蹲 -> 欢快腾空切换手绘欢呼立绘 -> 弹性落地二次小跳 -> 开心定格」动态反馈
	match id:
		&"gpt":
			# GPT 白龙少女：蓄力下蹲 -> 跃起切至「双拳欢呼+闭眼灿笑+扇动龙翼」立绘 -> 左右欢快摇摆 -> 弹性落地再小跳
			tw.set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 9.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.11, 0.87), 0.08)
			tw.chain().tween_callback(swap_to_victory)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -24.0), 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(0.95, 1.12), 0.18)
			tw.tween_property(portrait, "rotation", -0.09, 0.18)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 4.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(portrait, "scale", Vector2(1.09, 0.92), 0.14)
			tw.tween_property(portrait, "rotation", 0.07, 0.14)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -12.0), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.02, 1.06), 0.13)
			tw.tween_property(portrait, "rotation", -0.05, 0.13)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.03, 1.03), 0.15)
			tw.tween_property(portrait, "rotation", 0.0, 0.15)
		&"claude":
			# Claude 星芒书使：轻蹲起跳 -> 跃起切至「展开星光魔典+元气比耶+抬脚微笑」立绘 -> 轻柔悬浮轻晃 -> 优雅落定
			tw.set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 7.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.09, 0.89), 0.08)
			tw.chain().tween_callback(swap_to_victory)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -22.0), 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.06, 1.09), 0.20)
			tw.tween_property(portrait, "rotation", -0.06, 0.20)
			tw.tween_property(portrait, "modulate", Color(1.12, 1.08, 1.0, 1.0), 0.20)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -14.0), 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(portrait, "rotation", 0.07, 0.16)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 3.0), 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(portrait, "scale", Vector2(1.07, 0.94), 0.14)
			tw.tween_property(portrait, "rotation", -0.03, 0.14)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.03, 1.03), 0.16)
			tw.tween_property(portrait, "rotation", 0.0, 0.16)
			tw.tween_property(portrait, "modulate", Color.WHITE, 0.16)
		&"grok":
			# Grok 皇冠战姬：俏皮蓄势 -> 飒爽跃起切至「扛斧眨眼+自信点赞」立绘 -> 酷炫倾斜定格 -> 弹性落稳
			tw.set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(-6.0, 8.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "rotation", -0.10, 0.08)
			tw.tween_property(portrait, "scale", Vector2(1.10, 0.88), 0.08)
			tw.chain().tween_callback(swap_to_victory)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(6.0, -24.0), 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "rotation", 0.10, 0.17)
			tw.tween_property(portrait, "scale", Vector2(1.06, 1.10), 0.17)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(2.0, 4.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(portrait, "rotation", -0.06, 0.13)
			tw.tween_property(portrait, "scale", Vector2(1.10, 0.91), 0.13)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -10.0), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "rotation", 0.05, 0.12)
			tw.tween_property(portrait, "scale", Vector2(1.04, 1.05), 0.12)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2.ZERO, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "rotation", 0.0, 0.16)
			tw.tween_property(portrait, "scale", Vector2(1.03, 1.03), 0.16)
		&"deepseek":
			# DeepSeek 鲸尾女仆：元气屈膝 -> 跃起切至「双拳举高+闭眼害羞甜笑」立绘 -> 双连轻快小跳 -> 乖巧落定
			tw.set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 9.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.11, 0.87), 0.08)
			tw.chain().tween_callback(swap_to_victory)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -25.0), 0.17).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(0.95, 1.12), 0.17)
			tw.tween_property(portrait, "rotation", 0.08, 0.17)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 4.0), 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(portrait, "scale", Vector2(1.09, 0.91), 0.13)
			tw.tween_property(portrait, "rotation", -0.07, 0.13)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -14.0), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.02, 1.07), 0.13)
			tw.tween_property(portrait, "rotation", 0.06, 0.13)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.03, 1.03), 0.15)
			tw.tween_property(portrait, "rotation", 0.0, 0.15)
		&"doubao":
			# 豆包 元气团子：软萌弹性下蹲 -> 元气高跳切换举拳欢呼立绘 -> 左右俏皮小歪头 -> 轻盈落稳
			tw.set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 10.0), 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.12, 0.86), 0.08)
			tw.chain().tween_callback(swap_to_victory)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -26.0), 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(0.94, 1.12), 0.16)
			tw.tween_property(portrait, "rotation", -0.07, 0.16)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, 4.0), 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(portrait, "scale", Vector2(1.09, 0.91), 0.12)
			tw.tween_property(portrait, "rotation", 0.07, 0.12)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2(0.0, -14.0), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.03, 1.07), 0.13)
			tw.tween_property(portrait, "rotation", -0.05, 0.13)
			tw.chain().set_parallel(true)
			tw.tween_property(portrait, "position", Vector2.ZERO, 0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(portrait, "scale", Vector2(1.03, 1.03), 0.15)
			tw.tween_property(portrait, "rotation", 0.0, 0.15)


func _on_back_pressed() -> void:
	if _navigating:
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	_change_scene(MODE_SELECT_SCENE_PATH)


func _on_confirm_pressed() -> void:
	if _navigating or not CharacterCatalog.is_valid(_selected_id):
		return
	if Session.two_player_enabled and _active_slot == 1 and not _p1_confirmed and not _p2_confirmed:
		_p1_confirmed = true
		_active_slot = 2
		if _selected_p2_id == _selected_id:
			_selected_p2_id = _next_distinct_id(_selected_id)
		_conflict_notice = ""
		Audio.play_sfx(&"ui_confirm")
		_refresh_cards(true)
		_play_character_pose(_selected_p2_id)
		return
	_navigating = true
	Audio.play_sfx(&"ui_confirm")
	if not Session.set_selected_character(_selected_id):
		_navigating = false
		push_error("无法保存所选角色：%s" % String(_selected_id))
		return
	Session.set_selected_p2_character(_selected_p2_id)
	_change_scene(MAP_SCENE_PATH)


func _change_scene(path: String) -> void:
	var error: int = get_tree().change_scene_to_file(path)
	if error != OK:
		_navigating = false
		push_error("场景切换失败：%s（错误码 %d）" % [path, error])


func _play_hover() -> void:
	Audio.play_sfx(&"ui_hover")
