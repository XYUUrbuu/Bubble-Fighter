class_name LaserBeam
extends Node2D

const LIFETIME_SECONDS: float = 0.28

var _start_local: Vector2 = Vector2.ZERO
var _end_local: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _outer_color: Color = Color(0.28, 0.88, 0.98)
var _mid_color: Color = Color(0.42, 0.96, 1.0)


func setup(
	start_global: Vector2,
	end_global: Vector2,
	outer_color: Color = Color(0.28, 0.88, 0.98),
	mid_color: Color = Color(0.42, 0.96, 1.0)
) -> void:
	z_index = 24
	global_position = start_global
	_start_local = Vector2.ZERO
	_end_local = end_global - start_global
	_outer_color = outer_color
	_mid_color = mid_color
	_elapsed = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	queue_redraw()
	if _elapsed >= LIFETIME_SECONDS:
		queue_free()


func _draw() -> void:
	var progress: float = clampf(_elapsed / LIFETIME_SECONDS, 0.0, 1.0)
	var width_scale: float = sin(minf(progress * 3.5, 1.0) * PI * 0.5) * (1.0 - progress * 0.85)
	var alpha: float = clampf(1.0 - progress * 0.9, 0.0, 1.0)
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0

	# 三层光束：外晕 + 主色中层 + 珍珠白核心。
	draw_line(_start_local, _end_local, Color(_outer_color.r, _outer_color.g, _outer_color.b, 0.38 * alpha), 28.0 * tile_scale * width_scale, true)
	draw_line(_start_local, _end_local, Color(_mid_color.r, _mid_color.g, _mid_color.b, 0.85 * alpha), 14.0 * tile_scale * width_scale, true)
	draw_line(_start_local, _end_local, Color(1.0, 1.0, 0.98, 0.98 * alpha), 6.2 * tile_scale * width_scale, true)

	# 沿光束缠绕的电弧折线（让激光与寒冰射线充满能量冲击感）
	var beam_vec: Vector2 = _end_local - _start_local
	var beam_len: float = beam_vec.length()
	if beam_len > 12.0 and width_scale > 0.1:
		var dir: Vector2 = beam_vec / beam_len
		var perp := Vector2(-dir.y, dir.x)
		var segs: int = maxi(4, int(beam_len / 28.0))
		var prev_pt: Vector2 = _start_local
		for i: int in range(1, segs):
			var frac: float = float(i) / float(segs)
			var jitter: float = sin(frac * 18.0 + _elapsed * 65.0) * 9.0 * tile_scale * width_scale
			var pt: Vector2 = _start_local + beam_vec * frac + perp * jitter
			draw_line(prev_pt, pt, Color(1.0, 1.0, 0.98, 0.72 * alpha), 2.0 * tile_scale, true)
			prev_pt = pt
		draw_line(prev_pt, _end_local, Color(1.0, 1.0, 0.98, 0.72 * alpha), 2.0 * tile_scale, true)

	# 枪口星芒与末端双重冲击光环。
	var muzzle_r: float = 15.0 * tile_scale * width_scale
	draw_circle(_start_local, muzzle_r, Color(_mid_color.r, _mid_color.g, _mid_color.b, 0.65 * alpha))
	draw_circle(_start_local, muzzle_r * 0.55, Color(1.0, 1.0, 0.96, 0.95 * alpha))

	var impact_r: float = (12.0 + 20.0 * progress) * tile_scale
	draw_circle(_end_local, 14.0 * tile_scale * width_scale, Color(1.0, 0.96, 0.86, 0.90 * alpha))
	draw_arc(_end_local, impact_r, 0.0, TAU, 24, Color(_mid_color.r, _mid_color.g, _mid_color.b, 0.88 * alpha), 3.0 * tile_scale, true)
	draw_arc(_end_local, impact_r * 1.45, 0.0, TAU, 24, Color(_outer_color.r, _outer_color.g, _outer_color.b, 0.48 * alpha), 1.8 * tile_scale, true)
