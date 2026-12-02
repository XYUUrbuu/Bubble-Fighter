class_name LlmConfigModal
extends Control

signal closed

const BOLD_FONT: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")

const INK_FOREST: Color = Color(0.11, 0.31, 0.21, 1.0)
const INK_COCOA: Color = Color(0.22, 0.16, 0.12, 1.0)
const INK_MUTED: Color = Color(0.46, 0.39, 0.33, 1.0)
const CARD_BG: Color = Color(1.0, 0.992, 0.968, 0.99)
const SUB_BG: Color = Color(0.972, 0.955, 0.912, 0.98)
const GOLD_BORDER: Color = Color(0.84, 0.74, 0.56, 0.95)
const GRASS: Color = Color(0.24, 0.64, 0.40, 1.0)
const SKY_BLUE: Color = Color(0.18, 0.54, 0.88, 1.0)
const CTA_BURGUNDY: Color = Color(0.71, 0.27, 0.21, 1.0)
const CTA_TEXT: Color = Color(1.0, 0.98, 0.93, 1.0)

var _active_char_id: StringName = &"gpt"
var _slot_buttons: Dictionary = {} # StringName -> PanelContainer
var _slot_badge_labels: Dictionary = {} # StringName -> Label
var _slot_header_label: Label = null
var _provider_option: OptionButton = null
var _protocol_option: OptionButton = null
var _model_input: LineEdit = null
var _model_chips_row: HBoxContainer = null
var _base_url_input: LineEdit = null
var _api_key_input: LineEdit = null
var _show_key_btn: Button = null
var _interval_buttons: Dictionary = {} # float -> Button
var _bubble_check: CheckBox = null
var _test_button: Button = null
var _status_label: Label = null
var _status_panel: PanelContainer = null
var _active_probe_id: int = 0
var _suppress_form_signals: bool = false


func _ready() -> void:
	name = "LlmConfigModal"
	visible = false
	z_index = 45
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _exit_tree() -> void:
	if _active_probe_id > 0:
		LlmBrain.cancel_request(_active_probe_id)
		_active_probe_id = 0


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel"):
		close_modal()
		get_viewport().set_input_as_handled()


func open_modal(initial_char_id: StringName = &"gpt") -> void:
	_active_char_id = initial_char_id if CharacterCatalog.is_valid(initial_char_id) else &"gpt"
	visible = true
	_load_slot_into_form(_active_char_id)
	_refresh_left_slots()
	_refresh_global_controls()
	_set_status("配置仅保存在本地 user://llm_config.cfg；未启用或断网时自动无缝回退内置战术 AI。", Color(0.32, 0.42, 0.36))


func close_modal() -> void:
	if not visible:
		return
	_commit_form_to_brain(true)
	if _active_probe_id > 0:
		LlmBrain.cancel_request(_active_probe_id)
		_active_probe_id = 0
	visible = false
	closed.emit()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.12, 0.10, 0.08, 0.56)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var card := PanelContainer.new()
	card.name = "ModalCard"
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(980.0, 640.0)
	card.offset_left = -490.0
	card.offset_right = 490.0
	card.offset_top = -320.0
	card.offset_bottom = 320.0
	card.add_theme_stylebox_override("panel", _make_box(CARD_BG, GOLD_BORDER, 24, 3, 22))
	add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	card.add_child(margin)

	var root_col := VBoxContainer.new()
	root_col.add_theme_constant_override("separation", 12)
	margin.add_child(root_col)

	# 顶部标题栏
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 12)
	root_col.add_child(header_row)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	header_row.add_child(title_col)

	var title := Label.new()
	title.text = "✦  AI 真实模型大脑 API 配置  ·  角色与模型自由解耦  ✦"
	title.add_theme_font_override("font", BOLD_FONT)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", INK_FOREST)
	title_col.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "为任意伙伴单独指定真实大模型（例：GPT 接 DeepSeek、豆包接火山方舟或 Claude、DeepSeek 接本地 Ollama），互不绑定！"
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", INK_MUTED)
	title_col.add_child(subtitle)

	var close_x := Button.new()
	close_x.name = "CloseXButton"
	close_x.text = "✕ 关闭"
	close_x.custom_minimum_size = Vector2(84.0, 34.0)
	close_x.focus_mode = Control.FOCUS_NONE
	close_x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(close_x, SUB_BG, GOLD_BORDER, INK_COCOA, 13, 12)
	close_x.pressed.connect(func() -> void:
		Audio.play_sfx(&"ui_confirm")
		close_modal()
	)
	header_row.add_child(close_x)

	# 中部左右分栏：左侧 4 角色槽位列表 + 右侧详细 API 表单
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root_col.add_child(split)

	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(248.0, 0.0)
	left_col.add_theme_constant_override("separation", 6)
	split.add_child(left_col)

	var left_cap := Label.new()
	left_cap.text = "选择角色槽位（各自独立）"
	left_cap.add_theme_font_override("font", BOLD_FONT)
	left_cap.add_theme_font_size_override("font_size", 14)
	left_cap.add_theme_color_override("font_color", INK_COCOA)
	left_col.add_child(left_cap)

	_slot_buttons.clear()
	_slot_badge_labels.clear()
	for cid: StringName in CharacterCatalog.get_ids():
		var info: Dictionary = CharacterCatalog.get_info(cid)
		var slot_card := PanelContainer.new()
		slot_card.name = "CharSlot_" + String(cid)
		slot_card.custom_minimum_size = Vector2(244.0, 56.0)
		slot_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot_card.gui_input.connect(_on_slot_card_gui_input.bind(cid))
		left_col.add_child(slot_card)

		var sm := MarginContainer.new()
		sm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sm.add_theme_constant_override("margin_left", 9)
		sm.add_theme_constant_override("margin_right", 9)
		sm.add_theme_constant_override("margin_top", 5)
		sm.add_theme_constant_override("margin_bottom", 5)
		slot_card.add_child(sm)

		var sh := HBoxContainer.new()
		sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sh.add_theme_constant_override("separation", 9)
		sm.add_child(sh)

		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(38.0, 38.0)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p_path: String = String(info.get("portrait_select", ""))
		if not p_path.is_empty() and ResourceLoader.exists(p_path):
			tex_rect.texture = load(p_path) as Texture2D
		sh.add_child(tex_rect)

		var stext := VBoxContainer.new()
		stext.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stext.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		stext.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stext.add_theme_constant_override("separation", 2)
		sh.add_child(stext)

		var name_lbl := Label.new()
		name_lbl.text = "%s · %s" % [String(info.get("display_name", String(cid))), String(info.get("title", ""))]
		name_lbl.add_theme_font_override("font", BOLD_FONT)
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", INK_COCOA)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stext.add_child(name_lbl)

		var badge_lbl := Label.new()
		badge_lbl.text = "内置战术 AI"
		badge_lbl.clip_text = true
		badge_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		badge_lbl.add_theme_font_override("font", BOLD_FONT)
		badge_lbl.add_theme_font_size_override("font_size", 12)
		badge_lbl.add_theme_color_override("font_color", INK_MUTED)
		badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stext.add_child(badge_lbl)

		_slot_buttons[cid] = slot_card
		_slot_badge_labels[cid] = badge_lbl

	var left_spacer := Control.new()
	left_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.add_child(left_spacer)

	var apply_all_btn := Button.new()
	apply_all_btn.name = "ApplyAllSlotsButton"
	apply_all_btn.text = "同步当前模型给全部角色"
	apply_all_btn.custom_minimum_size = Vector2(244.0, 36.0)
	apply_all_btn.focus_mode = Control.FOCUS_NONE
	apply_all_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(apply_all_btn, Color(0.92, 0.96, 0.99, 1.0), Color(0.46, 0.72, 0.92, 0.95), Color(0.14, 0.42, 0.70), 13, 12)
	apply_all_btn.pressed.connect(_on_apply_all_pressed)
	left_col.add_child(apply_all_btn)

	var reset_all_btn := Button.new()
	reset_all_btn.name = "ResetAllSlotsButton"
	reset_all_btn.text = "全部恢复为内置 AI"
	reset_all_btn.custom_minimum_size = Vector2(244.0, 34.0)
	reset_all_btn.focus_mode = Control.FOCUS_NONE
	reset_all_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(reset_all_btn, SUB_BG, GOLD_BORDER, INK_MUTED, 12, 12)
	reset_all_btn.pressed.connect(_on_reset_all_pressed)
	left_col.add_child(reset_all_btn)

	# 右侧 API 配置表单卡
	var form_card := PanelContainer.new()
	form_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	form_card.add_theme_stylebox_override("panel", _make_box(SUB_BG, Color(0.87, 0.80, 0.68, 0.90), 18, 2, 0))
	split.add_child(form_card)

	var fm := MarginContainer.new()
	fm.add_theme_constant_override("margin_left", 18)
	fm.add_theme_constant_override("margin_right", 18)
	fm.add_theme_constant_override("margin_top", 14)
	fm.add_theme_constant_override("margin_bottom", 14)
	form_card.add_child(fm)

	var fcol := VBoxContainer.new()
	fcol.add_theme_constant_override("separation", 10)
	fm.add_child(fcol)

	_slot_header_label = Label.new()
	_slot_header_label.text = "当前配置角色：GPT（白龙少女）"
	_slot_header_label.add_theme_font_override("font", BOLD_FONT)
	_slot_header_label.add_theme_font_size_override("font_size", 17)
	_slot_header_label.add_theme_color_override("font_color", INK_FOREST)
	fcol.add_child(_slot_header_label)

	# Row 1: 提供商 + 协议
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	fcol.add_child(r1)
	r1.add_child(_make_field_label("API 提供商", 90.0))

	_provider_option = OptionButton.new()
	_provider_option.name = "ProviderOption"
	_provider_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_provider_option.custom_minimum_size = Vector2(220.0, 34.0)
	_provider_option.focus_mode = Control.FOCUS_NONE
	_provider_option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_option_btn(_provider_option, 14)
	for i: int in range(LlmBrain.PROVIDER_ORDER.size()):
		var pid: StringName = LlmBrain.PROVIDER_ORDER[i]
		var preset: Dictionary = LlmBrain.get_provider_preset(pid)
		_provider_option.add_item(String(preset.get("label", String(pid))), i)
	_provider_option.item_selected.connect(_on_provider_selected)
	r1.add_child(_provider_option)

	r1.add_child(_make_field_label("协议", 42.0))
	_protocol_option = OptionButton.new()
	_protocol_option.name = "ProtocolOption"
	_protocol_option.custom_minimum_size = Vector2(138.0, 34.0)
	_protocol_option.focus_mode = Control.FOCUS_NONE
	_protocol_option.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_option_btn(_protocol_option, 13)
	_protocol_option.add_item("OpenAI 兼容", 0)
	_protocol_option.add_item("Anthropic", 1)
	_protocol_option.add_item("Gemini", 2)
	_protocol_option.item_selected.connect(func(_idx: int) -> void:
		if not _suppress_form_signals:
			_commit_form_to_brain(false)
			_refresh_left_slots()
	)
	r1.add_child(_protocol_option)

	# Row 2: 模型名称 + 推荐快捷按钮
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 10)
	fcol.add_child(r2)
	r2.add_child(_make_field_label("模型名称", 90.0))

	_model_input = LineEdit.new()
	_model_input.name = "ModelInput"
	_model_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_input.custom_minimum_size = Vector2(0.0, 34.0)
	_model_input.placeholder_text = "输入任意模型 ID，如 deepseek-chat / doubao-1-5-pro-32k-250115 / gpt-4o-mini / gemini-2.5-flash"
	_style_line_edit(_model_input)
	_model_input.text_changed.connect(func(_t: String) -> void:
		if not _suppress_form_signals:
			_commit_form_to_brain(false)
			_refresh_left_slots()
	)
	r2.add_child(_model_input)

	var chips_wrap := HBoxContainer.new()
	chips_wrap.add_theme_constant_override("separation", 8)
	fcol.add_child(chips_wrap)
	chips_wrap.add_child(_make_field_label("快捷模型", 90.0))
	_model_chips_row = HBoxContainer.new()
	_model_chips_row.name = "ModelChipsRow"
	_model_chips_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_chips_row.add_theme_constant_override("separation", 6)
	chips_wrap.add_child(_model_chips_row)

	# Row 3: Base URL
	var r3 := HBoxContainer.new()
	r3.add_theme_constant_override("separation", 10)
	fcol.add_child(r3)
	r3.add_child(_make_field_label("接口地址", 90.0))

	_base_url_input = LineEdit.new()
	_base_url_input.name = "BaseUrlInput"
	_base_url_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_base_url_input.custom_minimum_size = Vector2(0.0, 34.0)
	_base_url_input.placeholder_text = "例如 https://api.deepseek.com/v1 或自建中转地址"
	_style_line_edit(_base_url_input)
	_base_url_input.text_changed.connect(func(_t: String) -> void:
		if not _suppress_form_signals:
			_commit_form_to_brain(false)
			_refresh_left_slots()
	)
	r3.add_child(_base_url_input)

	# Row 4: API Key + 显示开关
	var r4 := HBoxContainer.new()
	r4.add_theme_constant_override("separation", 10)
	fcol.add_child(r4)
	r4.add_child(_make_field_label("API Key", 90.0))

	_api_key_input = LineEdit.new()
	_api_key_input.name = "ApiKeyInput"
	_api_key_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_api_key_input.custom_minimum_size = Vector2(0.0, 34.0)
	_api_key_input.secret = true
	_api_key_input.placeholder_text = "sk-...（同提供商自动复用密钥，仅保存在本地）"
	_style_line_edit(_api_key_input)
	_api_key_input.text_changed.connect(func(_t: String) -> void:
		if not _suppress_form_signals:
			_commit_form_to_brain(false)
			_refresh_left_slots()
	)
	r4.add_child(_api_key_input)

	_show_key_btn = Button.new()
	_show_key_btn.name = "ShowKeyButton"
	_show_key_btn.text = "显示"
	_show_key_btn.custom_minimum_size = Vector2(64.0, 34.0)
	_show_key_btn.focus_mode = Control.FOCUS_NONE
	_show_key_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_show_key_btn, CARD_BG, GOLD_BORDER, INK_COCOA, 13, 10)
	_show_key_btn.pressed.connect(func() -> void:
		_api_key_input.secret = not _api_key_input.secret
		_show_key_btn.text = "显示" if _api_key_input.secret else "隐藏"
	)
	r4.add_child(_show_key_btn)

	# Row 5: 全局频率与气泡开关
	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.84, 0.78, 0.66, 0.80)
	fcol.add_child(sep)

	var r5 := HBoxContainer.new()
	r5.add_theme_constant_override("separation", 10)
	fcol.add_child(r5)
	r5.add_child(_make_field_label("调用频率", 90.0))

	_interval_buttons.clear()
	var intervals: Array[Array] = [
		[1.5, "1.5s 极速"],
		[2.5, "2.5s 标准"],
		[4.0, "4.0s 省流"],
	]
	for item: Array in intervals:
		var iv: float = float(item[0])
		var lbl: String = String(item[1])
		var ibtn := Button.new()
		ibtn.text = lbl
		ibtn.custom_minimum_size = Vector2(92.0, 32.0)
		ibtn.focus_mode = Control.FOCUS_NONE
		ibtn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		ibtn.pressed.connect(func() -> void:
			Audio.play_sfx(&"ui_confirm")
			LlmBrain.set_preferences(iv, LlmBrain.show_thought_bubbles, true)
			_refresh_global_controls()
		)
		r5.add_child(ibtn)
		_interval_buttons[iv] = ibtn

	var r5_sp := Control.new()
	r5_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r5.add_child(r5_sp)

	_bubble_check = CheckBox.new()
	_bubble_check.name = "ThoughtBubbleCheck"
	_bubble_check.text = "显示 AI 战术思考气泡"
	_bubble_check.focus_mode = Control.FOCUS_NONE
	_bubble_check.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bubble_check.add_theme_font_override("font", BOLD_FONT)
	_bubble_check.add_theme_font_size_override("font_size", 13)
	_bubble_check.add_theme_color_override("font_color", INK_COCOA)
	_bubble_check.add_theme_color_override("font_hover_color", INK_FOREST)
	_bubble_check.add_theme_color_override("font_pressed_color", INK_FOREST)
	_bubble_check.add_theme_color_override("font_hover_pressed_color", INK_FOREST)
	_bubble_check.add_theme_color_override("font_focus_color", INK_COCOA)
	_bubble_check.toggled.connect(func(pressed_val: bool) -> void:
		if not _suppress_form_signals:
			LlmBrain.set_preferences(LlmBrain.request_interval, pressed_val, true)
	)
	r5.add_child(_bubble_check)

	# Row 6: 状态反馈条 + 本地隐私与解耦说明
	_status_panel = PanelContainer.new()
	_status_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_panel.add_theme_stylebox_override("panel", _make_box(CARD_BG, Color(0.86, 0.80, 0.68, 0.85), 12, 1, 0))
	fcol.add_child(_status_panel)

	var st_m := MarginContainer.new()
	st_m.add_theme_constant_override("margin_left", 14)
	st_m.add_theme_constant_override("margin_right", 14)
	st_m.add_theme_constant_override("margin_top", 10)
	st_m.add_theme_constant_override("margin_bottom", 10)
	_status_panel.add_child(st_m)

	var st_box := VBoxContainer.new()
	st_box.add_theme_constant_override("separation", 6)
	st_m.add_child(st_box)

	_status_label = Label.new()
	_status_label.name = "ApiStatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_override("font", BOLD_FONT)
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", INK_MUTED)
	st_box.add_child(_status_label)

	var tip_lbl := Label.new()
	tip_lbl.text = "🔒 密钥仅存于本机 user://llm_config.cfg（绝不上传）；对局时 60Hz 保命反射始终护航，网络波动自动无缝回退内置 AI。本地 Ollama 无需填写 Key。"
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.add_theme_font_size_override("font_size", 12)
	tip_lbl.add_theme_color_override("font_color", Color(0.50, 0.45, 0.39, 0.92))
	st_box.add_child(tip_lbl)

	# 底部操作行
	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	root_col.add_child(bottom_row)

	_test_button = Button.new()
	_test_button.name = "TestApiButton"
	_test_button.text = "⚡ 测试当前 API 连通性"
	_test_button.custom_minimum_size = Vector2(210.0, 44.0)
	_test_button.focus_mode = Control.FOCUS_NONE
	_test_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(_test_button, SKY_BLUE, SKY_BLUE.darkened(0.18), CTA_TEXT, 15, 16)
	_test_button.pressed.connect(_on_test_api_pressed)
	bottom_row.add_child(_test_button)

	var b_sp := Control.new()
	b_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_row.add_child(b_sp)

	var save_btn := Button.new()
	save_btn.name = "SaveCloseButton"
	save_btn.text = "保存配置并返回  ✓"
	save_btn.custom_minimum_size = Vector2(220.0, 46.0)
	save_btn.focus_mode = Control.FOCUS_NONE
	save_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style_btn(save_btn, CTA_BURGUNDY, Color(0.96, 0.85, 0.62, 0.96), CTA_TEXT, 17, 18)
	save_btn.pressed.connect(func() -> void:
		Audio.play_sfx(&"ui_confirm")
		close_modal()
	)
	bottom_row.add_child(save_btn)


func _make_field_label(txt: String, min_w: float) -> Label:
	var l := Label.new()
	l.text = txt
	l.custom_minimum_size = Vector2(min_w, 0.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", BOLD_FONT)
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", INK_COCOA)
	return l


func _style_option_btn(opt: OptionButton, font_sz: int) -> void:
	opt.add_theme_font_override("font", BOLD_FONT)
	opt.add_theme_font_size_override("font_size", font_sz)
	opt.add_theme_color_override("font_color", INK_COCOA)
	opt.add_theme_color_override("font_hover_color", INK_FOREST)
	opt.add_theme_color_override("font_pressed_color", INK_FOREST)
	opt.add_theme_color_override("font_focus_color", INK_COCOA)
	opt.add_theme_color_override("font_disabled_color", INK_MUTED)
	var normal_s: StyleBoxFlat = _make_box(CARD_BG, GOLD_BORDER, 10, 1, 0)
	normal_s.content_margin_left = 12
	normal_s.content_margin_right = 10
	normal_s.content_margin_top = 4
	normal_s.content_margin_bottom = 4
	var hover_s: StyleBoxFlat = _make_box(Color(0.985, 0.96, 0.90, 1.0), GRASS, 10, 2, 0)
	hover_s.content_margin_left = 12
	hover_s.content_margin_right = 10
	hover_s.content_margin_top = 4
	hover_s.content_margin_bottom = 4
	var disabled_s: StyleBoxFlat = _make_box(Color(0.93, 0.91, 0.87, 0.85), Color(0.82, 0.78, 0.70, 0.70), 10, 1, 0)
	disabled_s.content_margin_left = 12
	disabled_s.content_margin_right = 10
	disabled_s.content_margin_top = 4
	disabled_s.content_margin_bottom = 4
	opt.add_theme_stylebox_override("normal", normal_s)
	opt.add_theme_stylebox_override("hover", hover_s)
	opt.add_theme_stylebox_override("pressed", hover_s)
	opt.add_theme_stylebox_override("focus", hover_s)
	opt.add_theme_stylebox_override("disabled", disabled_s)
	var popup: PopupMenu = opt.get_popup()
	if popup != null:
		popup.add_theme_font_override("font", BOLD_FONT)
		popup.add_theme_font_size_override("font_size", 13)
		popup.add_theme_color_override("font_color", INK_COCOA)
		popup.add_theme_color_override("font_hover_color", CTA_TEXT)
		var p_bg: StyleBoxFlat = _make_box(CARD_BG, GOLD_BORDER, 10, 2, 6)
		p_bg.content_margin_left = 6
		p_bg.content_margin_right = 6
		p_bg.content_margin_top = 6
		p_bg.content_margin_bottom = 6
		popup.add_theme_stylebox_override("panel", p_bg)
		var p_hov: StyleBoxFlat = _make_box(SKY_BLUE, SKY_BLUE, 6, 0, 0)
		popup.add_theme_stylebox_override("hover", p_hov)


func _make_box(bg: Color, border: Color, radius: int, border_w: int, shadow_sz: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	if shadow_sz > 0:
		s.shadow_color = Color(0.16, 0.12, 0.08, 0.24)
		s.shadow_size = shadow_sz
		s.shadow_offset = Vector2(0, 5)
	s.anti_aliasing = true
	return s


func _style_btn(btn: Button, bg: Color, border: Color, fg: Color, font_sz: int, radius: int) -> void:
	btn.add_theme_font_override("font", BOLD_FONT)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", fg)
	btn.add_theme_color_override("font_hover_color", fg)
	btn.add_theme_color_override("font_pressed_color", fg)
	btn.add_theme_stylebox_override("normal", _make_box(bg, border, radius, 2, 0))
	btn.add_theme_stylebox_override("hover", _make_box(bg.lightened(0.08), border, radius, 2, 0))
	btn.add_theme_stylebox_override("pressed", _make_box(bg.darkened(0.08), border, radius, 2, 0))


func _style_line_edit(le: LineEdit) -> void:
	le.add_theme_font_size_override("font_size", 14)
	le.add_theme_color_override("font_color", INK_COCOA)
	le.add_theme_color_override("font_placeholder_color", Color(0.60, 0.54, 0.48, 0.90))
	var st := _make_box(CARD_BG, Color(0.82, 0.75, 0.63, 0.92), 10, 1, 0)
	st.content_margin_left = 10
	st.content_margin_right = 10
	var foc := _make_box(Color.WHITE, SKY_BLUE, 10, 2, 0)
	foc.content_margin_left = 10
	foc.content_margin_right = 10
	le.add_theme_stylebox_override("normal", st)
	le.add_theme_stylebox_override("focus", foc)


func _on_slot_card_gui_input(event: InputEvent, cid: StringName) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if cid != _active_char_id:
				_commit_form_to_brain(true)
				_active_char_id = cid
				Audio.play_sfx(&"ui_hover")
				_load_slot_into_form(cid)
				_refresh_left_slots()


func select_character_slot(cid: StringName) -> void:
	if not CharacterCatalog.is_valid(cid):
		return
	_commit_form_to_brain(true)
	_active_char_id = cid
	_load_slot_into_form(cid)
	_refresh_left_slots()


func _load_slot_into_form(cid: StringName) -> void:
	_suppress_form_signals = true
	var info: Dictionary = CharacterCatalog.get_info(cid)
	if _slot_header_label != null:
		_slot_header_label.text = "当前配置角色：%s（%s）" % [
			String(info.get("display_name", String(cid))),
			String(info.get("title", "")),
		]
	var cfg: Dictionary = LlmBrain.get_slot_config(cid)
	var prov: StringName = StringName(String(cfg.get("provider", "local")))
	var prov_idx: int = LlmBrain.PROVIDER_ORDER.find(prov)
	if prov_idx < 0:
		prov_idx = 0
	_provider_option.select(prov_idx)

	var proto: StringName = StringName(String(cfg.get("protocol", "openai")))
	var proto_idx: int = LlmBrain.VALID_PROTOCOLS.find(proto)
	_protocol_option.select(maxi(proto_idx, 0))

	_model_input.text = String(cfg.get("model", ""))
	_base_url_input.text = String(cfg.get("base_url", ""))
	_api_key_input.text = LlmBrain.resolve_api_key(cid, cfg)
	_sync_form_enabled_state(prov)
	_rebuild_model_chips(prov)
	_suppress_form_signals = false


func _on_provider_selected(index: int) -> void:
	if _suppress_form_signals or index < 0 or index >= LlmBrain.PROVIDER_ORDER.size():
		return
	var prov: StringName = LlmBrain.PROVIDER_ORDER[index]
	var preset: Dictionary = LlmBrain.get_provider_preset(prov)
	_suppress_form_signals = true
	var proto: StringName = StringName(String(preset.get("protocol", "openai")))
	_protocol_option.select(maxi(LlmBrain.VALID_PROTOCOLS.find(proto), 0))
	_base_url_input.text = String(preset.get("base_url", ""))
	var models: Array = preset.get("models", []) as Array
	_model_input.text = String(models[0]) if not models.is_empty() else ""
	_api_key_input.text = String(LlmBrain.provider_keys.get(prov, "")) if prov != &"local" else ""
	_sync_form_enabled_state(prov)
	_rebuild_model_chips(prov)
	_suppress_form_signals = false
	Audio.play_sfx(&"ui_hover")
	_commit_form_to_brain(true)
	_refresh_left_slots()


func _sync_form_enabled_state(prov: StringName) -> void:
	var is_local: bool = prov == &"local"
	_protocol_option.disabled = is_local
	_model_input.editable = not is_local
	_base_url_input.editable = not is_local
	_api_key_input.editable = not is_local
	_show_key_btn.disabled = is_local
	_test_button.disabled = is_local
	if prov == &"ollama":
		_api_key_input.placeholder_text = "本地 Ollama 免 API Key，留空即可直接连接"
	elif is_local:
		_api_key_input.placeholder_text = "已选用内置战术 AI（离线零延迟）"
	else:
		_api_key_input.placeholder_text = "sk-...（同提供商自动复用密钥，仅保存在本地）"


func _rebuild_model_chips(prov: StringName) -> void:
	for ch: Node in _model_chips_row.get_children():
		ch.queue_free()
	var preset: Dictionary = LlmBrain.get_provider_preset(prov)
	var models: Array = preset.get("models", []) as Array
	if models.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "当前为内置战术 AI，选择上方任意 API 提供商即可解锁真实模型"
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", INK_MUTED)
		_model_chips_row.add_child(empty_lbl)
		return
	for m_var: Variant in models:
		var m_name: String = String(m_var)
		var chip := Button.new()
		var slash_i: int = m_name.rfind("/")
		chip.text = m_name.substr(slash_i + 1) if slash_i >= 0 else m_name
		chip.tooltip_text = m_name
		chip.custom_minimum_size = Vector2(0.0, 28.0)
		chip.focus_mode = Control.FOCUS_NONE
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var selected_chip: bool = _model_input.text.strip_edges() == m_name
		_style_btn(
			chip,
			SKY_BLUE if selected_chip else CARD_BG,
			SKY_BLUE.darkened(0.15) if selected_chip else GOLD_BORDER,
			CTA_TEXT if selected_chip else INK_COCOA,
			12,
			9
		)
		chip.pressed.connect(func() -> void:
			Audio.play_sfx(&"ui_hover")
			_model_input.text = m_name
			_commit_form_to_brain(true)
			_rebuild_model_chips(prov)
			_refresh_left_slots()
		)
		_model_chips_row.add_child(chip)


func _read_form_config() -> Dictionary:
	var prov_idx: int = clampi(_provider_option.selected, 0, LlmBrain.PROVIDER_ORDER.size() - 1)
	var prov: StringName = LlmBrain.PROVIDER_ORDER[prov_idx]
	var proto_idx: int = clampi(_protocol_option.selected, 0, LlmBrain.VALID_PROTOCOLS.size() - 1)
	var proto: StringName = LlmBrain.VALID_PROTOCOLS[proto_idx]
	return {
		"provider": prov,
		"protocol": proto,
		"base_url": _base_url_input.text.strip_edges(),
		"model": _model_input.text.strip_edges(),
		"api_key": _api_key_input.text.strip_edges(),
	}


func _commit_form_to_brain(persist: bool = true) -> void:
	if _provider_option == null:
		return
	var f: Dictionary = _read_form_config()
	LlmBrain.set_slot_config(
		_active_char_id,
		f["provider"] as StringName,
		String(f["model"]),
		String(f["base_url"]),
		f["protocol"] as StringName,
		String(f["api_key"]),
		persist
	)


func _refresh_left_slots() -> void:
	for cid: StringName in CharacterCatalog.get_ids():
		var card: PanelContainer = _slot_buttons.get(cid) as PanelContainer
		var badge: Label = _slot_badge_labels.get(cid) as Label
		var is_cur: bool = cid == _active_char_id
		var api_ready: bool = LlmBrain.is_slot_api_ready(cid)
		if card != null:
			var bg: Color = Color(0.92, 0.97, 0.94, 1.0) if is_cur else CARD_BG
			var bd: Color = GRASS if is_cur else (Color(0.46, 0.72, 0.92, 0.90) if api_ready else Color(0.86, 0.80, 0.70, 0.85))
			card.add_theme_stylebox_override("panel", _make_box(bg, bd, 14, 3 if is_cur else 1, 0))
		if badge != null:
			badge.text = LlmBrain.get_slot_display_badge(cid)
			badge.add_theme_color_override(
				"font_color",
				Color(0.14, 0.48, 0.78) if api_ready else (Color(0.76, 0.34, 0.16) if badge.text.begins_with("⚠") else INK_MUTED)
			)


func _refresh_global_controls() -> void:
	_suppress_form_signals = true
	if _bubble_check != null:
		_bubble_check.button_pressed = LlmBrain.show_thought_bubbles
	for iv_key: Variant in _interval_buttons.keys():
		var iv: float = float(iv_key)
		var btn: Button = _interval_buttons[iv_key] as Button
		if btn != null:
			var active: bool = is_equal_approx(LlmBrain.request_interval, iv)
			_style_btn(
				btn,
				GRASS if active else CARD_BG,
				GRASS.darkened(0.15) if active else GOLD_BORDER,
				CTA_TEXT if active else INK_COCOA,
				12,
				10
			)
	_suppress_form_signals = false


func _on_apply_all_pressed() -> void:
	_commit_form_to_brain(false)
	LlmBrain.apply_slot_to_all(_active_char_id, true)
	Audio.play_sfx(&"ui_confirm")
	_refresh_left_slots()
	_set_status("✓ 已将当前角色模型配置同步给全部 %d 位伙伴！" % CharacterCatalog.get_ids().size(), Color(0.14, 0.52, 0.30))


func _on_reset_all_pressed() -> void:
	LlmBrain.reset_all_to_local(true)
	Audio.play_sfx(&"ui_confirm")
	_load_slot_into_form(_active_char_id)
	_refresh_left_slots()
	_set_status("↺ 全部 %d 位伙伴已恢复为内置离线战术 AI。" % CharacterCatalog.get_ids().size(), INK_MUTED)


func _on_test_api_pressed() -> void:
	_commit_form_to_brain(true)
	_refresh_left_slots()
	var form_cfg: Dictionary = _read_form_config()
	if _active_probe_id > 0:
		LlmBrain.cancel_request(_active_probe_id)
		_active_probe_id = 0
	Audio.play_sfx(&"ui_confirm")
	_set_status("⏳ 正在向 %s 发起连通性测试..." % String(form_cfg.get("model", "")), Color(0.18, 0.46, 0.78))
	_active_probe_id = LlmBrain.test_connection(form_cfg, _active_char_id, _on_probe_finished)


func _on_probe_finished(res: Dictionary) -> void:
	_active_probe_id = 0
	var ok: bool = bool(res.get("ok", false))
	var msg: String = String(res.get("message", ""))
	if ok:
		Audio.play_sfx(&"pickup")
		_set_status("✅ " + msg, Color(0.14, 0.52, 0.30))
	else:
		_set_status("❌ " + msg, Color(0.76, 0.22, 0.18))


func _set_status(msg: String, col: Color) -> void:
	if _status_label != null:
		_status_label.text = msg
		_status_label.add_theme_color_override("font_color", col)
