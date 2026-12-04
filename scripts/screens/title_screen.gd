class_name TitleScreen
extends Control

const MODE_SELECT_SCENE: String = "res://scenes/screens/mode_select_screen.tscn"
const CHARACTER_SELECT_SCENE: String = "res://scenes/screens/character_select_screen.tscn"
const BOLD_FONT: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const COVER_BG_TEX: Texture2D = preload("res://art/ui/title_cover_bg.png")
const TOKEN_PROP_TEX: Texture2D = preload("res://art/bombs/token_black_01.png")

const INK_FOREST: Color = Color(0.11, 0.31, 0.21, 1.0)
const INK_COCOA: Color = Color(0.24, 0.18, 0.14, 1.0)
const INK_MUTED: Color = Color(0.42, 0.35, 0.29, 1.0)
const IVORY_GLASS: Color = Color(1.0, 0.99, 0.96, 0.90)
const GOLD_BORDER: Color = Color(0.84, 0.72, 0.52, 0.92)
const CTA_BURGUNDY: Color = Color(0.71, 0.27, 0.21, 1.0)
const CTA_BURGUNDY_HOVER: Color = Color(0.80, 0.33, 0.25, 1.0)
const CTA_BURGUNDY_PRESSED: Color = Color(0.58, 0.21, 0.16, 1.0)
const CTA_TEXT: Color = Color(1.0, 0.98, 0.93, 1.0)

@onready var _cards_root: Control = $CharacterCards
@onready var _start_button: Button = $StartButton
@onready var _exit_button: Button = $ExitButton

var _navigating: bool = false
var _backdrop: PastelGardenBackdrop = null
var _cover_rect: TextureRect = null
var _sky_scrim: Panel = null
var _title_plate: Panel = null
var _fullscreen_button: Button = null
var _guide_button: Button = null
var _guide_overlay: Control = null
var _llm_button: Button = null
var _llm_modal: LlmConfigModal = null
var _footer_bar: Panel = null
var _token_props: Array[TextureRect] = []
var _token_prop_bases: Array[Vector2] = []

var _showcase_cards: Array[Control] = []
var _showcase_ids: Array[StringName] = []
var _showcase_accents: Array[Color] = []
var _showcase_base_pos: Array[Vector2] = []
var _showcase_portraits: Array[TextureRect] = []
var _showcase_shadows: Array[Control] = []
var _showcase_select_tex: Array[Texture2D] = []
var _showcase_victory_tex: Array[Texture2D] = []
var _showcase_anim_frames: Array = []
var _showcase_plates: Array[PanelContainer] = []
var _hovered_card_index: int = -1
var _hover_bounce_elapsed: float = 0.0
var _start_btn_hovered: bool = false
var _idle_elapsed: float = 0.0
var _intro_done: bool = false


func _ready() -> void:
	Audio.play_music(&"menu")
	_mount_cover_and_backdrop()
	_polish_hero_ui()
	_wire_button(_start_button, _on_start_pressed)
	_wire_button(_exit_button, _on_exit_pressed)
	_start_button.mouse_entered.connect(func() -> void: _start_btn_hovered = true)
	_start_button.mouse_exited.connect(func() -> void: _start_btn_hovered = false)
	_build_plaza_cast()
	if not Session.fullscreen_changed.is_connected(_sync_fullscreen_btn):
		Session.fullscreen_changed.connect(_sync_fullscreen_btn)
	_sync_fullscreen_btn(Session.is_fullscreen())
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()
	_start_button.grab_focus()


func _exit_tree() -> void:
	if Session.fullscreen_changed.is_connected(_sync_fullscreen_btn):
		Session.fullscreen_changed.disconnect(_sync_fullscreen_btn)


func _mount_cover_and_backdrop() -> void:
	for legacy_name: String in ["Background", "GreenBlobTopRight", "GreenBlobBottomLeft"]:
		var legacy: Control = get_node_or_null(legacy_name) as Control
		if legacy != null:
			legacy.visible = false

	_cover_rect = TextureRect.new()
	_cover_rect.name = "TitleCoverArt"
	_cover_rect.texture = COVER_BG_TEX
	_cover_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_cover_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_cover_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cover_rect)
	move_child(_cover_rect, 0)

	# 顶部柔和阳光乳白空气罩，让标题文字在明媚蓝天下同样清晰醒目
	_sky_scrim = Panel.new()
	_sky_scrim.name = "TopSunScrim"
	_sky_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scrim_st := StyleBoxFlat.new()
	scrim_st.bg_color = Color(1.0, 0.99, 0.95, 0.0)
	_sky_scrim.add_theme_stylebox_override("panel", scrim_st)
	add_child(_sky_scrim)
	move_child(_sky_scrim, 1)

	# 保留 PastelGardenBackdrop 挂载（以透明花瓣光尘叠层形式漂浮在海滨花园封面上）
	_backdrop = PastelGardenBackdrop.new()
	_backdrop.name = "PastelGardenBackdrop"
	_backdrop.overlay_only = true
	_backdrop.z_index = 2
	add_child(_backdrop)
	move_child(_backdrop, 2)
	_backdrop.set_theme_accent(Color(0.95, 0.62, 0.46), Color(0.46, 0.78, 0.92))


func _polish_hero_ui() -> void:
	# 左上角绘本暖白柔光徽章衬底（温和托住主标题与副标，不遮挡右侧花店与海景）
	_title_plate = Panel.new()
	_title_plate.name = "TitleEmblemPlate"
	_title_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tp := StyleBoxFlat.new()
	tp.bg_color = Color(1.0, 0.99, 0.95, 0.74)
	tp.border_color = Color(0.92, 0.84, 0.68, 0.86)
	tp.set_border_width_all(2)
	tp.set_corner_radius_all(24)
	tp.shadow_color = Color(0.28, 0.22, 0.16, 0.14)
	tp.shadow_size = 18
	tp.shadow_offset = Vector2(0, 6)
	tp.anti_aliasing = true
	_title_plate.add_theme_stylebox_override("panel", tp)
	add_child(_title_plate)
	move_child(_title_plate, 3)

	var tag: Label = get_node_or_null("TagLabel") as Label
	if tag != null:
		tag.text = "✦  温馨绘本策略乱斗  ·  生存 · 淘金 · 王座争夺  ✦"
		tag.add_theme_font_override("font", BOLD_FONT)
		tag.add_theme_font_size_override("font_size", 13)
		tag.add_theme_color_override("font_color", Color(0.66, 0.34, 0.22, 1.0))

	var title: Label = get_node_or_null("TitleLabel") as Label
	if title != null:
		title.text = "Token 花园"
		title.add_theme_font_override("font", BOLD_FONT)
		title.add_theme_font_size_override("font_size", 62)
		title.add_theme_color_override("font_color", INK_FOREST)
		title.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 0.95, 0.98))
		title.add_theme_constant_override("outline_size", 10)
		title.add_theme_color_override("font_shadow_color", Color(0.18, 0.26, 0.16, 0.22))
		title.add_theme_constant_override("shadow_offset_x", 0)
		title.add_theme_constant_override("shadow_offset_y", 4)

	var slogan: Label = get_node_or_null("SloganLabel") as Label
	if slogan != null:
		slogan.text = "放下灵感，炸出一条路。"
		slogan.add_theme_font_override("font", BOLD_FONT)
		slogan.add_theme_font_size_override("font_size", 24)
		slogan.add_theme_color_override("font_color", INK_COCOA)
		slogan.add_theme_color_override("font_shadow_color", Color(1.0, 0.99, 0.96, 0.85))
		slogan.add_theme_constant_override("shadow_offset_y", 1)

	var desc: Label = get_node_or_null("DescLabel") as Label
	if desc != null:
		desc.text = "六位 AI 伙伴专属终极技 · 冲刺闪避、遥控引爆、真实模型 API 与 Boss 突袭"
		desc.add_theme_font_size_override("font_size", 13)
		desc.add_theme_color_override("font_color", INK_MUTED)

	var info_label: Label = get_node_or_null("InfoLabel") as Label
	if info_label != null:
		if Session.matches_played > 0:
			info_label.text = "★ 生涯战绩：胜场 %d / %d  ·  最高连胜 %d  ·  总淘汰 %d" % [
				Session.wins,
				Session.matches_played,
				Session.best_win_streak,
				Session.total_eliminations,
			]
			info_label.add_theme_color_override("font_color", Color(0.68, 0.34, 0.16, 1.0))
			info_label.add_theme_font_override("font", BOLD_FONT)
		else:
			info_label.text = "✦ 点击广场上任意一位伙伴，即可直接选用她进入花园"
			info_label.add_theme_color_override("font_color", Color(0.32, 0.44, 0.34, 1.0))
		info_label.add_theme_font_size_override("font_size", 13)

	# 典雅红金绘本「开始游戏」主按钮（呼应预览视频旗舰封面）
	_start_button.text = "开始游戏  →"
	_start_button.size = Vector2(280.0, 62.0)
	_start_button.pivot_offset = _start_button.size * 0.5
	_start_button.z_index = 8
	_start_button.add_theme_font_override("font", BOLD_FONT)
	_start_button.add_theme_font_size_override("font_size", 24)
	_start_button.add_theme_color_override("font_color", CTA_TEXT)
	_start_button.add_theme_color_override("font_hover_color", CTA_TEXT)
	_start_button.add_theme_color_override("font_focus_color", CTA_TEXT)
	_start_button.add_theme_color_override("font_pressed_color", CTA_TEXT)
	var start_normal := _make_pill(CTA_BURGUNDY, Color(0.96, 0.85, 0.62, 0.95), 31, 3, Color(0.38, 0.14, 0.10, 0.34), 16)
	var start_hover := _make_pill(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 31, 3, Color(0.55, 0.22, 0.14, 0.42), 20)
	var start_pressed := _make_pill(CTA_BURGUNDY_PRESSED, Color(0.92, 0.78, 0.56, 0.95), 31, 3, Color(0.28, 0.10, 0.08, 0.26), 8)
	_start_button.add_theme_stylebox_override("normal", start_normal)
	_start_button.add_theme_stylebox_override("hover", start_hover)
	_start_button.add_theme_stylebox_override("focus", start_hover)
	_start_button.add_theme_stylebox_override("pressed", start_pressed)

	# 轻盈奶油玻璃退出按钮
	_exit_button.flat = false
	_exit_button.text = "退出游戏"
	_exit_button.size = Vector2(116.0, 44.0)
	_exit_button.z_index = 8
	_exit_button.add_theme_font_override("font", BOLD_FONT)
	_exit_button.add_theme_font_size_override("font_size", 15)
	_exit_button.add_theme_color_override("font_color", INK_COCOA)
	_exit_button.add_theme_color_override("font_hover_color", CTA_BURGUNDY)
	_exit_button.add_theme_color_override("font_pressed_color", CTA_BURGUNDY)
	_exit_button.add_theme_stylebox_override("normal", _make_pill(IVORY_GLASS, GOLD_BORDER, 22, 2, Color(0.26, 0.20, 0.14, 0.14), 8))
	_exit_button.add_theme_stylebox_override("hover", _make_pill(Color(1.0, 0.99, 0.97, 0.98), Color(0.84, 0.56, 0.44, 0.95), 22, 2, Color(0.32, 0.20, 0.14, 0.20), 10))
	_exit_button.add_theme_stylebox_override("pressed", _make_pill(Color(0.95, 0.91, 0.84, 0.98), GOLD_BORDER, 22, 2, Color(0.2, 0.16, 0.12, 0.12), 4))

	# 右上角清新全屏切换胶囊按钮
	_fullscreen_button = Button.new()
	_fullscreen_button.name = "FullscreenButton"
	_fullscreen_button.size = Vector2(118.0, 38.0)
	_fullscreen_button.z_index = 8
	_fullscreen_button.focus_mode = Control.FOCUS_NONE
	_fullscreen_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_fullscreen_button.add_theme_font_override("font", BOLD_FONT)
	_fullscreen_button.add_theme_font_size_override("font_size", 13)
	_fullscreen_button.add_theme_color_override("font_color", INK_COCOA)
	_fullscreen_button.add_theme_color_override("font_hover_color", INK_FOREST)
	_fullscreen_button.add_theme_stylebox_override("normal", _make_pill(IVORY_GLASS, GOLD_BORDER, 19, 2, Color(0.24, 0.18, 0.12, 0.14), 6))
	_fullscreen_button.add_theme_stylebox_override("hover", _make_pill(Color(1.0, 1.0, 0.98, 0.98), Color(0.45, 0.72, 0.50, 0.95), 19, 2, Color(0.24, 0.28, 0.18, 0.18), 8))
	_fullscreen_button.add_theme_stylebox_override("pressed", _make_pill(Color(0.94, 0.92, 0.86, 0.98), GOLD_BORDER, 19, 2, Color(0.2, 0.16, 0.12, 0.10), 4))
	_wire_button(_fullscreen_button, func() -> void: Session.toggle_fullscreen())
	add_child(_fullscreen_button)

	# 玩法图鉴按钮与绘本浮层弹窗
	_guide_button = Button.new()
	_guide_button.name = "GuideButton"
	_guide_button.text = "玩法图鉴"
	_guide_button.size = Vector2(102.0, 38.0)
	_guide_button.z_index = 8
	_guide_button.focus_mode = Control.FOCUS_NONE
	_guide_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_guide_button.add_theme_font_override("font", BOLD_FONT)
	_guide_button.add_theme_font_size_override("font_size", 13)
	_guide_button.add_theme_color_override("font_color", INK_COCOA)
	_guide_button.add_theme_color_override("font_hover_color", CTA_BURGUNDY)
	_guide_button.add_theme_stylebox_override("normal", _make_pill(IVORY_GLASS, GOLD_BORDER, 19, 2, Color(0.24, 0.18, 0.12, 0.14), 6))
	_guide_button.add_theme_stylebox_override("hover", _make_pill(Color(1.0, 1.0, 0.98, 0.98), Color(0.84, 0.56, 0.44, 0.95), 19, 2, Color(0.28, 0.20, 0.14, 0.18), 8))
	_guide_button.add_theme_stylebox_override("pressed", _make_pill(Color(0.94, 0.92, 0.86, 0.98), GOLD_BORDER, 19, 2, Color(0.2, 0.16, 0.12, 0.10), 4))
	_wire_button(_guide_button, _toggle_guide_overlay)
	add_child(_guide_button)
	_build_guide_overlay()

	# 真实大模型 API 大脑配置按钮与弹窗
	_llm_button = Button.new()
	_llm_button.name = "LlmApiButton"
	_llm_button.text = "🧠 AI 模型 API"
	_llm_button.size = Vector2(138.0, 38.0)
	_llm_button.z_index = 8
	_llm_button.focus_mode = Control.FOCUS_NONE
	_llm_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_llm_button.add_theme_font_override("font", BOLD_FONT)
	_llm_button.add_theme_font_size_override("font_size", 13)
	_llm_button.add_theme_color_override("font_color", Color(0.14, 0.42, 0.72, 1.0))
	_llm_button.add_theme_color_override("font_hover_color", INK_FOREST)
	_llm_button.add_theme_stylebox_override("normal", _make_pill(Color(0.95, 0.98, 1.0, 0.94), Color(0.46, 0.72, 0.92, 0.92), 19, 2, Color(0.18, 0.34, 0.52, 0.14), 6))
	_llm_button.add_theme_stylebox_override("hover", _make_pill(Color(0.92, 0.97, 1.0, 1.0), Color(0.24, 0.58, 0.88, 0.98), 19, 2, Color(0.18, 0.42, 0.68, 0.20), 8))
	_llm_button.add_theme_stylebox_override("pressed", _make_pill(Color(0.86, 0.93, 0.98, 0.98), Color(0.24, 0.58, 0.88, 0.98), 19, 2, Color(0.18, 0.34, 0.52, 0.10), 4))
	_wire_button(_llm_button, _open_llm_modal)
	add_child(_llm_button)

	_llm_modal = LlmConfigModal.new()
	_llm_modal.closed.connect(_refresh_llm_button_label)
	add_child(_llm_modal)
	_refresh_llm_button_label()

	# 底部柔光奶油操作提示条
	_footer_bar = Panel.new()
	_footer_bar.name = "FooterGlassBar"
	_footer_bar.z_index = 7
	_footer_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_footer_bar.add_theme_stylebox_override(
		"panel",
		_make_pill(Color(1.0, 0.99, 0.96, 0.84), Color(0.86, 0.78, 0.64, 0.76), 18, 1, Color(0.22, 0.16, 0.10, 0.12), 8),
	)
	add_child(_footer_bar)

	var footer: Label = get_node_or_null("FooterLabel") as Label
	if footer != null:
		footer.z_index = 8
		footer.text = "WASD 移动   SPACE 放弹/武器   SHIFT 冲刺   E 终极技   Q 遥控引爆   F11 全屏"
		footer.add_theme_font_size_override("font_size", 13)
		footer.add_theme_color_override("font_color", INK_COCOA)

	var ver: Label = get_node_or_null("VersionLabel") as Label
	if ver != null:
		ver.z_index = 8
		ver.text = "Token Garden · 绘本典藏版"
		ver.add_theme_font_override("font", BOLD_FONT)
		ver.add_theme_font_size_override("font_size", 13)
		ver.add_theme_color_override("font_color", Color(0.42, 0.34, 0.26, 0.92))


func _sync_fullscreen_btn(is_fs: bool) -> void:
	if _fullscreen_button != null:
		_fullscreen_button.text = "窗口模式 F11" if is_fs else "全屏显示 F11"


func _toggle_guide_overlay() -> void:
	if _guide_overlay != null:
		_guide_overlay.visible = not _guide_overlay.visible


func _open_llm_modal() -> void:
	if _llm_modal != null:
		_llm_modal.open_modal(Session.selected_character_id)


func _refresh_llm_button_label() -> void:
	if _llm_button == null:
		return
	var active_n: int = LlmBrain.get_configured_api_slot_count()
	_llm_button.text = "🧠 AI 模型 (%d)" % active_n if active_n > 0 else "🧠 AI 模型 API"


func _build_guide_overlay() -> void:
	_guide_overlay = Control.new()
	_guide_overlay.name = "PlayGuideOverlay"
	_guide_overlay.visible = false
	_guide_overlay.z_index = 30
	_guide_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_guide_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_guide_overlay)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.14, 0.12, 0.10, 0.50)
	_guide_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(760.0, 510.0)
	card.offset_left = -380.0
	card.offset_right = 380.0
	card.offset_top = -255.0
	card.offset_bottom = 255.0
	card.add_theme_stylebox_override(
		"panel",
		_make_pill(Color(1.0, 0.99, 0.95, 0.98), GOLD_BORDER, 24, 3, Color(0.18, 0.12, 0.08, 0.28), 22)
	)
	_guide_overlay.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	card.add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var heading := Label.new()
	heading.text = "✦  Token 花园 · 玩法图鉴与操控指南  ✦"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_override("font", BOLD_FONT)
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", INK_FOREST)
	col.add_child(heading)

	var sections: Array[Array] = [
		["核心操控", "WASD / 方向键移动 · SPACE 放弹或发射武器 · SHIFT/J 冲刺闪避(3.5s) · E/K 角色终极技 · Q/R 遥控引爆 · F11 全屏"],
		["五大对战模式", "① 生存战：60s 落石缩圈 + 淘汰变复仇幽灵夺舍复活  ② 淘金战 90s：碎箱爆金币 + 最后 20s 双倍冲刺\n③ 王座争夺 90s：轮换黄金王座圈，独占享 ×2 积分与充能加速  ④ 落板求生：16人4阵营无弹无道具，倒计时瞬隐 1/3 浮板+跨空跳\n⑤ Boss 合作突袭：1~4 人零友伤联手讨伐强化三阶段巨型 Boss（失控算力巨兽 / 愤怒雪人王），支持瞬救倒地队友！"],
		["角色专属终极技 [E]", "GPT 炎龙十字爆（四向火球） · Claude 星芒领域（护盾净化加速+震飞炸弹） · Grok 皇冠巨弹（瞬放巨型穿透弹）\nDeepSeek 潮汐瞬影（穿障瞬移3格+留雷） · 豆包 元气连环阵（双弹1.7s速爆+三叉增幅金弹） · 千夏 天使音浪炮（开局2发火炮+穿透音浪震弹加速）"],
		["六图专属建筑", "花园·弹跳蘑菇台（越障飞跃/弹射飞弹） · 蔷薇·花瓣炮台（自瞄炮击） · 花圃·清风风车亭（卷风吹弹加速）\n星叶·灵光充能塔（+32%大招/满能圣盾） · 庙会·福运金锣（音波震弹吸金） · 雪镇·寒霜冰塔（四向冰封波）"],
	]
	for sec: Array in sections:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _make_pill(Color(0.98, 0.96, 0.90, 0.96), Color(0.88, 0.82, 0.70, 0.85), 14, 1, Color(0, 0, 0, 0), 0))
		var inner := MarginContainer.new()
		inner.add_theme_constant_override("margin_left", 14)
		inner.add_theme_constant_override("margin_right", 14)
		inner.add_theme_constant_override("margin_top", 8)
		inner.add_theme_constant_override("margin_bottom", 8)
		box.add_child(inner)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		inner.add_child(vb)
		var st := Label.new()
		st.text = "✦ " + String(sec[0])
		st.add_theme_font_override("font", BOLD_FONT)
		st.add_theme_font_size_override("font_size", 14)
		st.add_theme_color_override("font_color", CTA_BURGUNDY)
		vb.add_child(st)
		var sb := Label.new()
		sb.text = String(sec[1])
		sb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sb.add_theme_font_size_override("font_size", 13)
		sb.add_theme_color_override("font_color", INK_COCOA)
		vb.add_child(sb)
		col.add_child(box)

	var close_btn := Button.new()
	close_btn.text = "知道了，准备开战！"
	close_btn.custom_minimum_size = Vector2(220.0, 44.0)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close_btn.add_theme_font_override("font", BOLD_FONT)
	close_btn.add_theme_font_size_override("font_size", 16)
	close_btn.add_theme_color_override("font_color", CTA_TEXT)
	close_btn.add_theme_stylebox_override("normal", _make_pill(CTA_BURGUNDY, Color(0.96, 0.85, 0.62, 0.95), 22, 2, Color(0.32, 0.14, 0.10, 0.25), 8))
	close_btn.add_theme_stylebox_override("hover", _make_pill(CTA_BURGUNDY_HOVER, Color(1.0, 0.92, 0.72, 1.0), 22, 2, Color(0.45, 0.20, 0.14, 0.32), 10))
	_wire_button(close_btn, _toggle_guide_overlay)
	col.add_child(close_btn)


func _build_plaza_cast() -> void:
	for child: Node in _cards_root.get_children():
		child.queue_free()
	_showcase_cards.clear()
	_showcase_ids.clear()
	_showcase_accents.clear()
	_showcase_base_pos.clear()
	_showcase_portraits.clear()
	_showcase_shadows.clear()
	_showcase_select_tex.clear()
	_showcase_victory_tex.clear()
	_showcase_anim_frames.clear()
	_showcase_plates.clear()
	_hovered_card_index = -1
	_hover_bounce_elapsed = 0.0
	_token_props.clear()
	_token_prop_bases.clear()

	_cards_root.z_index = 5
	_cards_root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 广场前景点缀两颗轻盈悬浮发光 Token 方块
	for t_idx: int in range(2):
		var t_rect := TextureRect.new()
		t_rect.name = "PlazaTokenProp_%d" % t_idx
		t_rect.texture = TOKEN_PROP_TEX
		t_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t_rect.size = Vector2(54.0, 54.0)
		t_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_cards_root.add_child(t_rect)
		_token_props.append(t_rect)
		_token_prop_bases.append(Vector2.ZERO)

	var order: Array[StringName] = CharacterCatalog.get_ids()
	for index: int in range(order.size()):
		var id: StringName = order[index]
		var info: Dictionary = CharacterCatalog.get_info(id)
		var accent: Color = info.get("accent_color", Color(0.45, 0.82, 0.56)) as Color
		var actor_stage: Control = _create_plaza_actor(id, info, index, accent)
		_cards_root.add_child(actor_stage)
		_showcase_cards.append(actor_stage)
		_showcase_ids.append(id)
		_showcase_accents.append(accent)
		_showcase_base_pos.append(Vector2.ZERO)

	_update_responsive_layout()
	_animate_intro(_showcase_cards)


func _create_plaza_actor(id: StringName, info: Dictionary, index: int, accent: Color) -> Control:
	var holder := Control.new()
	holder.name = "PlazaActor_%s" % String(id)
	holder.size = Vector2(184.0, 238.0)
	holder.pivot_offset = Vector2(92.0, 200.0)
	holder.mouse_filter = Control.MOUSE_FILTER_STOP
	holder.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	holder.mouse_entered.connect(_on_card_hover.bind(index, true))
	holder.mouse_exited.connect(_on_card_hover.bind(index, false))
	holder.gui_input.connect(_on_card_clicked.bind(id, index))

	var sel_tex: Texture2D = _load_tex(String(info.get("portrait_select", "")))
	var vic_tex: Texture2D = _load_tex(String(info.get("portrait_victory", "")))
	if vic_tex == null:
		vic_tex = sel_tex
	_showcase_select_tex.append(sel_tex)
	_showcase_victory_tex.append(vic_tex)
	var anim_frames: Array[Texture2D] = CharacterCatalog.get_title_portrait_textures(id)
	_showcase_anim_frames.append(anim_frames)

	var portrait := TextureRect.new()
	portrait.name = "Portrait"
	# 未悬停时固定展示干净清晰的第 1 帧静止立绘（绝不自动晃动或切帧）
	portrait.texture = anim_frames[0] if not anim_frames.is_empty() else sel_tex
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.position = Vector2(8.0, 0.0)
	portrait.size = Vector2(168.0, 192.0)
	portrait.pivot_offset = Vector2(84.0, 178.0)

	# 暖阳石板柔和椭圆脚底阴影（仅在悬停跳跃腾空时随高度微缩）
	var shadow := Control.new()
	shadow.name = "GroundShadow"
	shadow.position = Vector2(0.0, 146.0)
	shadow.size = Vector2(184.0, 54.0)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shadow.draw.connect(func() -> void:
		var lift: float = maxf(0.0, -portrait.position.y) if is_instance_valid(portrait) else 0.0
		var shrink: float = clampf(1.0 - lift * 0.014, 0.68, 1.0)
		shadow.draw_set_transform(Vector2(92.0, 34.0), 0.0, Vector2(shrink, 0.34 * shrink))
		shadow.draw_circle(Vector2.ZERO, 56.0, Color(0.28, 0.20, 0.12, 0.26 * shrink))
		shadow.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	)
	holder.add_child(shadow)
	_showcase_shadows.append(shadow)
	holder.add_child(portrait)
	_showcase_portraits.append(portrait)

	# 角色脚下清新绘本铭牌胶囊
	var plate := PanelContainer.new()
	plate.name = "NamePlate"
	plate.position = Vector2(12.0, 194.0)
	plate.size = Vector2(160.0, 36.0)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_theme_stylebox_override("panel", _make_actor_plate_style(accent, false))
	var lbl := Label.new()
	lbl.text = "%s · %s" % [String(info.get("display_name", "")), String(info.get("talent_tag", ""))]
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", BOLD_FONT)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", INK_COCOA)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(lbl)
	holder.add_child(plate)
	_showcase_plates.append(plate)
	return holder


func _make_actor_plate_style(accent: Color, hovered: bool) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(1.0, 0.99, 0.96, 0.96) if hovered else Color(1.0, 0.99, 0.95, 0.88)
	st.border_color = accent.darkened(0.08) if hovered else Color(0.84, 0.74, 0.58, 0.85)
	st.set_border_width_all(2)
	st.set_corner_radius_all(14)
	st.content_margin_left = 8.0
	st.content_margin_right = 8.0
	st.content_margin_top = 4.0
	st.content_margin_bottom = 4.0
	st.shadow_color = Color(accent.r, accent.g, accent.b, 0.28) if hovered else Color(0.24, 0.18, 0.12, 0.12)
	st.shadow_size = 10 if hovered else 4
	st.shadow_offset = Vector2(0, 2)
	st.anti_aliasing = true
	return st


func _update_responsive_layout() -> void:
	var vw: float = maxf(size.x, 1280.0)
	var vh: float = maxf(size.y, 800.0)

	# 满屏封面背景略放大 32px，给鼠标柔和视差留出零黑边余量
	if _cover_rect != null:
		_cover_rect.position = Vector2(-16.0, -16.0)
		_cover_rect.size = Vector2(vw + 32.0, vh + 32.0)

	# 左上角绘本标题区（精准落在明媚蓝天区域，不遮挡右侧海岸花店）
	var margin_x: float = clampf(vw * 0.042, 42.0, 76.0)
	var top_y: float = clampf(vh * 0.045, 28.0, 56.0)
	var plate_w: float = 516.0
	var plate_h: float = 212.0
	if _title_plate != null:
		_title_plate.position = Vector2(margin_x - 16.0, top_y - 10.0)
		_title_plate.size = Vector2(plate_w, plate_h)

	var tag: Label = get_node_or_null("TagLabel") as Label
	if tag != null:
		tag.position = Vector2(margin_x + 4.0, top_y + 4.0)
		tag.size = Vector2(plate_w - 28.0, 24.0)
	var title: Label = get_node_or_null("TitleLabel") as Label
	if title != null:
		title.position = Vector2(margin_x, top_y + 24.0)
		title.size = Vector2(plate_w - 24.0, 82.0)
	var slogan: Label = get_node_or_null("SloganLabel") as Label
	if slogan != null:
		slogan.position = Vector2(margin_x + 4.0, top_y + 108.0)
		slogan.size = Vector2(plate_w - 28.0, 34.0)
	var desc: Label = get_node_or_null("DescLabel") as Label
	if desc != null:
		desc.position = Vector2(margin_x + 4.0, top_y + 144.0)
		desc.size = Vector2(plate_w - 28.0, 24.0)
	var info_label: Label = get_node_or_null("InfoLabel") as Label
	if info_label != null:
		info_label.position = Vector2(margin_x + 4.0, top_y + 170.0)
		info_label.size = Vector2(plate_w - 28.0, 24.0)

	if _fullscreen_button != null:
		_fullscreen_button.position = Vector2(vw - 146.0, 24.0)
	if _guide_button != null:
		_guide_button.position = Vector2(vw - 258.0, 24.0)
	if _llm_button != null:
		_llm_button.position = Vector2(vw - 406.0, 24.0)

	# 广场舞台：全部伙伴（6 位）错落自然地站立在阳光石板露台中央（左右留出花盆与花店）
	_cards_root.position = Vector2.ZERO
	_cards_root.size = Vector2(vw, vh)
	var actor_count: int = _showcase_cards.size()
	var stage_center_x: float = vw * 0.475 if actor_count >= 6 else (vw * 0.465 if actor_count >= 5 else vw * 0.48)
	var spread: float = clampf(vw * 0.108, 128.0, 152.0) if actor_count >= 6 else (clampf(vw * 0.122, 144.0, 174.0) if actor_count >= 5 else clampf(vw * 0.145, 168.0, 212.0))
	var base_y: float = vh * 0.445
	var y_arcs: Array[float] = [14.0, -8.0, -4.0, 18.0]
	if actor_count >= 6:
		y_arcs = [20.0, 0.0, -14.0, -14.0, 0.0, 20.0]
	elif actor_count >= 5:
		y_arcs = [18.0, -4.0, -14.0, -4.0, 18.0]
	var half_span: float = float(maxi(actor_count - 1, 0)) * 0.5
	for i: int in range(actor_count):
		var cx: float = stage_center_x + (float(i) - half_span) * spread
		var arc_y: float = y_arcs[i] if i < y_arcs.size() else 0.0
		var pos := Vector2(cx - 92.0, base_y + arc_y)
		_showcase_base_pos[i] = pos
		if not _intro_done:
			_showcase_cards[i].position = pos

	if _token_prop_bases.size() >= 2:
		var edge_mult: float = half_span + 0.65
		_token_prop_bases[0] = Vector2(stage_center_x - spread * edge_mult - 26.0, base_y + 132.0)
		_token_prop_bases[1] = Vector2(stage_center_x + spread * edge_mult - 24.0, base_y + 118.0)

	# 底部居中红金主 CTA 按钮 + 右侧轻盈退出按钮
	var cta_y: float = vh - 144.0
	_start_button.position = Vector2((vw - _start_button.size.x) * 0.5, cta_y)
	_exit_button.position = Vector2(_start_button.position.x + _start_button.size.x + 18.0, cta_y + 9.0)

	if _footer_bar != null:
		_footer_bar.position = Vector2(36.0, vh - 58.0)
		_footer_bar.size = Vector2(vw - 72.0, 40.0)
	var footer: Label = get_node_or_null("FooterLabel") as Label
	if footer != null:
		footer.position = Vector2(56.0, vh - 49.0)
		footer.size = Vector2(vw - 320.0, 24.0)
	var ver: Label = get_node_or_null("VersionLabel") as Label
	if ver != null:
		ver.position = Vector2(vw - 260.0, vh - 49.0)
		ver.size = Vector2(204.0, 24.0)


func _process(delta: float) -> void:
	_idle_elapsed += delta
	var lerp_t: float = clampf(delta * 9.0, 0.0, 1.0)

	var target_btn_scale: Vector2 = Vector2(1.05, 1.05) if _start_btn_hovered else Vector2.ONE
	_start_button.scale = _start_button.scale.lerp(target_btn_scale, lerp_t)

	var parallax: Vector2 = _backdrop.get_parallax_offset(14.0) if _backdrop != null else Vector2.ZERO
	if _cover_rect != null:
		var cover_target: Vector2 = Vector2(-16.0, -16.0) + parallax * 0.65
		_cover_rect.position = _cover_rect.position.lerp(cover_target, clampf(delta * 6.0, 0.0, 1.0))

	for t_i: int in range(mini(_token_props.size(), _token_prop_bases.size())):
		var bob: float = sin(_idle_elapsed * 2.4 + float(t_i) * 2.1) * 7.0
		_token_props[t_i].position = _token_prop_bases[t_i] + parallax * 0.9 + Vector2(0.0, bob)
		_token_props[t_i].rotation = sin(_idle_elapsed * 1.8 + float(t_i)) * 0.09

	if _hovered_card_index >= 0:
		_hover_bounce_elapsed += delta

	# 仅在鼠标悬停到角色身上时，才播放仿照预览视频的 3 帧欢快跳跃循环；未悬停角色完全静止在第 1 帧！
	for i: int in range(_showcase_portraits.size()):
		var portrait: TextureRect = _showcase_portraits[i]
		if portrait == null or not is_instance_valid(portrait):
			continue
		var frames_arr: Array = _showcase_anim_frames[i] as Array if i < _showcase_anim_frames.size() else []
		var shadow: Control = _showcase_shadows[i] if i < _showcase_shadows.size() else null
		if frames_arr.is_empty():
			continue
		var is_hov_f: bool = i == _hovered_card_index
		if is_hov_f:
			var bounce: Dictionary = CharacterCatalog.sample_hover_bounce(_hover_bounce_elapsed)
			var cur_idx: int = clampi(int(bounce["frame"]), 0, frames_arr.size() - 1)
			var next_tex: Texture2D = frames_arr[cur_idx] as Texture2D
			if next_tex != null and portrait.texture != next_tex:
				portrait.texture = next_tex
			portrait.position = Vector2(8.0, float(bounce["offset_y"]))
			portrait.scale = bounce["scale"] as Vector2
			portrait.rotation = float(bounce["rotation"])
			if shadow != null and is_instance_valid(shadow):
				shadow.queue_redraw()
		else:
			var rest_tex: Texture2D = frames_arr[0] as Texture2D
			if rest_tex != null and portrait.texture != rest_tex:
				portrait.texture = rest_tex
			var rest_pos := Vector2(8.0, 0.0)
			if portrait.position.distance_squared_to(rest_pos) > 0.04:
				portrait.position = portrait.position.lerp(rest_pos, clampf(delta * 14.0, 0.0, 1.0))
				if shadow != null and is_instance_valid(shadow):
					shadow.queue_redraw()
			elif portrait.position != rest_pos:
				portrait.position = rest_pos
				if shadow != null and is_instance_valid(shadow):
					shadow.queue_redraw()
			if portrait.scale.distance_squared_to(Vector2.ONE) > 0.0001:
				portrait.scale = portrait.scale.lerp(Vector2.ONE, clampf(delta * 14.0, 0.0, 1.0))
			else:
				portrait.scale = Vector2.ONE
			if absf(portrait.rotation) > 0.001:
				portrait.rotation = lerpf(portrait.rotation, 0.0, clampf(delta * 14.0, 0.0, 1.0))
			else:
				portrait.rotation = 0.0

	if not _intro_done:
		return

	for i: int in range(mini(_showcase_cards.size(), _showcase_base_pos.size())):
		var actor: Control = _showcase_cards[i]
		if not is_instance_valid(actor):
			continue
		var is_hov: bool = i == _hovered_card_index
		var target_pos: Vector2 = _showcase_base_pos[i] + parallax * 0.45
		actor.position = actor.position.lerp(target_pos, clampf(delta * 10.0, 0.0, 1.0))

		var target_scale: Vector2 = Vector2(1.06, 1.06) if is_hov else Vector2.ONE
		actor.scale = actor.scale.lerp(target_scale, lerp_t)
		actor.z_index = 6 if is_hov else 2


func _on_card_hover(index: int, entered: bool) -> void:
	if index < 0 or index >= _showcase_cards.size():
		return
	var accent: Color = _showcase_accents[index]
	var plate: PanelContainer = _showcase_plates[index] if index < _showcase_plates.size() else null
	if entered:
		if _hovered_card_index != index:
			_hover_bounce_elapsed = 0.0
		_hovered_card_index = index
		Audio.play_sfx(&"ui_hover")
		if _backdrop != null:
			_backdrop.set_theme_accent(accent)
		if plate != null:
			plate.add_theme_stylebox_override("panel", _make_actor_plate_style(accent, true))
	else:
		if _hovered_card_index == index:
			_hovered_card_index = -1
			_hover_bounce_elapsed = 0.0
		if plate != null:
			plate.add_theme_stylebox_override("panel", _make_actor_plate_style(accent, false))
		if index < _showcase_portraits.size() and index < _showcase_anim_frames.size():
			var frames_arr: Array = _showcase_anim_frames[index] as Array
			var portrait: TextureRect = _showcase_portraits[index]
			if not frames_arr.is_empty() and portrait != null and is_instance_valid(portrait):
				portrait.texture = frames_arr[0] as Texture2D


func _on_card_clicked(event: InputEvent, id: StringName, index: int) -> void:
	if _navigating:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			Session.set_selected_character(id)
			Audio.play_sfx(&"ui_confirm")
			if _backdrop != null and index < _showcase_cards.size():
				var card: Control = _showcase_cards[index]
				_backdrop.trigger_pulse(card.global_position + card.size * 0.5, _showcase_accents[index])
			_on_start_pressed()


func _make_pill(
	bg: Color,
	border: Color,
	radius: int,
	border_w: int,
	shadow_col: Color,
	shadow_sz: int
) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.shadow_color = shadow_col
	s.shadow_size = shadow_sz
	s.shadow_offset = Vector2(0, 4)
	s.anti_aliasing = true
	return s


func _wire_button(button: Button, action: Callable) -> void:
	button.mouse_entered.connect(Audio.play_sfx.bind(&"ui_hover"))
	button.pressed.connect(Audio.play_sfx.bind(&"ui_confirm"))
	button.pressed.connect(action)


func _load_tex(path: String) -> Texture2D:
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _animate_intro(cards: Array[Control]) -> void:
	for index: int in range(cards.size()):
		var card: Control = cards[index]
		var target := _showcase_base_pos[index]
		card.modulate.a = 0.0
		card.position = target + Vector2(0.0, 26.0)

		var delay: float = 0.06 * index
		var tween := create_tween().set_parallel(true)
		tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tween.tween_property(card, "modulate:a", 1.0, 0.30).set_delay(delay)
		tween.tween_property(card, "position", target, 0.38).set_delay(delay)
		if index == cards.size() - 1:
			tween.chain().tween_callback(func() -> void: _intro_done = true)


func _on_start_pressed() -> void:
	if _navigating:
		return
	if not ResourceLoader.exists(MODE_SELECT_SCENE):
		push_error("找不到模式选择场景：%s" % MODE_SELECT_SCENE)
		return

	_set_navigation_locked(true)
	var error := get_tree().change_scene_to_file(MODE_SELECT_SCENE)
	if error != OK:
		_set_navigation_locked(false)
		push_error("切换到模式选择界面失败：错误码 %d" % error)


func _on_exit_pressed() -> void:
	if _navigating:
		return
	_set_navigation_locked(true)
	get_tree().quit()


func _set_navigation_locked(locked: bool) -> void:
	_navigating = locked
	_start_button.disabled = locked
	_exit_button.disabled = locked
