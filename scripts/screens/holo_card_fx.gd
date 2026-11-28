class_name HoloCardFx
extends Control

var accent_color: Color = Color(0.55, 0.92, 0.56)
var active: bool = false
var hovered: bool = false
var auto_sweep: bool = false
var corner_brackets: bool = true
var show_hover_glare: bool = false
var show_active_sweep: bool = false

var _elapsed: float = 0.0
var _hover_blend: float = 0.0
var _active_blend: float = 0.0
var _mouse_local: Vector2 = Vector2.ZERO
var _mouse_inside: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_elapsed += delta
	var target_h: float = 1.0 if (hovered or _mouse_inside) else 0.0
	var target_a: float = 1.0 if active else 0.0
	_hover_blend = lerpf(_hover_blend, target_h, clampf(delta * 10.0, 0.0, 1.0))
	_active_blend = lerpf(_active_blend, target_a, clampf(delta * 8.0, 0.0, 1.0))

	if is_visible_in_tree():
		var local_m: Vector2 = get_local_mouse_position()
		var rect := Rect2(Vector2.ZERO, size)
		_mouse_inside = rect.has_point(local_m)
		if _mouse_inside:
			_mouse_local = local_m
	queue_redraw()


func _draw() -> void:
	if size.x < 8.0 or size.y < 8.0:
		return

	# 1. 仅在显式开启时绘制鼠标跟随高光（选人/选图卡片默认关闭，避免出现多余白色光斑图案）
	if show_hover_glare and _hover_blend > 0.02:
		var glare := accent_color.lightened(0.45)
		glare.a = 0.14 * _hover_blend
		draw_circle(_mouse_local, maxf(size.x, size.y) * 0.42, glare)
		draw_circle(_mouse_local, maxf(size.x, size.y) * 0.18, Color(1.0, 1.0, 0.96, 0.12 * _hover_blend))

		var diag_t: float = clampf(_mouse_local.x / maxf(size.x, 1.0), 0.0, 1.0)
		var sx: float = lerpf(-size.x * 0.3, size.x * 1.15, diag_t)
		var poly := PackedVector2Array([
			Vector2(sx - 38.0, 0.0),
			Vector2(sx + 18.0, 0.0),
			Vector2(sx - 68.0, size.y),
			Vector2(sx - 124.0, size.y),
		])
		var foil := accent_color.lightened(0.55)
		foil.a = 0.11 * _hover_blend
		draw_colored_polygon(poly, foil)

	# 2. 自动周期高光扫掠（仅用于主 CTA 按钮，卡片默认关闭白色斜扫）
	if auto_sweep or (show_active_sweep and _active_blend > 0.2):
		var cycle: float = fposmod(_elapsed * 0.55, 2.6)
		if cycle < 1.0:
			var sx: float = lerpf(-size.x * 0.4, size.x * 1.4, cycle)
			var w_band: float = 34.0
			var poly := PackedVector2Array([
				Vector2(sx, 0.0),
				Vector2(sx + w_band, 0.0),
				Vector2(sx - size.y * 0.35 + w_band, size.y),
				Vector2(sx - size.y * 0.35, size.y),
			])
			var alpha: float = (0.14 if auto_sweep else 0.09 * _active_blend) * sin(cycle * PI)
			draw_colored_polygon(poly, Color(1.0, 1.0, 0.98, alpha))

	# 3. 仅在选中卡片上绘制精致的主题色角标（悬停不再叠出多余白色角标图案）
	if corner_brackets and _active_blend > 0.04:
		var pad: float = 7.0
		var arm: float = minf(18.0, minf(size.x, size.y) * 0.18)
		var pulse: float = 0.8 + 0.2 * sin(_elapsed * 4.2)
		var col := accent_color.lightened(0.24)
		col.a = _active_blend * 0.86 * pulse
		var lw: float = 2.2

		# 左上
		draw_line(Vector2(pad, pad + arm), Vector2(pad, pad), col, lw, true)
		draw_line(Vector2(pad, pad), Vector2(pad + arm, pad), col, lw, true)
		# 右上
		draw_line(Vector2(size.x - pad - arm, pad), Vector2(size.x - pad, pad), col, lw, true)
		draw_line(Vector2(size.x - pad, pad), Vector2(size.x - pad, pad + arm), col, lw, true)
		# 左下
		draw_line(Vector2(pad, size.y - pad - arm), Vector2(pad, size.y - pad), col, lw, true)
		draw_line(Vector2(pad, size.y - pad), Vector2(pad + arm, size.y - pad), col, lw, true)
		# 右下
		draw_line(Vector2(size.x - pad - arm, size.y - pad), Vector2(size.x - pad, size.y - pad), col, lw, true)
		draw_line(Vector2(size.x - pad, size.y - pad - arm), Vector2(size.x - pad, size.y - pad), col, lw, true)

	# 4. 选中状态沿顶底边缘滑动的能量亮条
	if _active_blend > 0.15:
		var bar_w: float = size.x * 0.28
		var travel: float = fposmod(_elapsed * 0.42, 1.0)
		var top_x: float = lerpf(-bar_w, size.x, travel)
		var bot_x: float = lerpf(size.x, -bar_w, travel)
		var beam := accent_color.lightened(0.55)
		beam.a = 0.72 * _active_blend
		draw_line(Vector2(maxf(top_x, 8.0), 2.0), Vector2(minf(top_x + bar_w, size.x - 8.0), 2.0), beam, 2.5, true)
		draw_line(Vector2(maxf(bot_x, 8.0), size.y - 2.0), Vector2(minf(bot_x + bar_w, size.x - 8.0), size.y - 2.0), beam, 2.5, true)
