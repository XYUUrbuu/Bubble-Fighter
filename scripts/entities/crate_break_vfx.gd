class_name CrateBreakVfx
extends Node2D

const LIFETIME_SECONDS: float = 0.44

var _elapsed: float = 0.0
var _chunks: Array[Dictionary] = []
var _accent: Color = Color(0.95, 0.72, 0.34)


func setup(theme_color: Color = Color(0.95, 0.72, 0.34)) -> void:
	z_index = 21
	_accent = theme_color
	_chunks.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	for i: int in range(10):
		var ang: float = TAU * float(i) / 10.0 + rng.randf_range(-0.24, 0.24)
		var spd: float = rng.randf_range(75.0, 175.0) * tile_scale
		_chunks.append({
			"pos": Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(-6.0, 6.0)) * tile_scale,
			"vel": Vector2.RIGHT.rotated(ang) * spd + Vector2(0.0, -45.0 * tile_scale),
			"rot": rng.randf_range(0.0, TAU),
			"vrot": rng.randf_range(-11.0, 11.0),
			"size": Vector2(rng.randf_range(6.0, 11.0), rng.randf_range(4.0, 7.5)) * tile_scale,
			"col": _accent.lightened(rng.randf_range(-0.18, 0.22)),
			"is_spark": i % 3 == 0,
		})
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	for c: Dictionary in _chunks:
		var v: Vector2 = c["vel"] as Vector2
		v.y += 380.0 * tile_scale * delta
		v *= exp(-delta * 2.4)
		c["vel"] = v
		c["pos"] = (c["pos"] as Vector2) + v * delta
		c["rot"] = float(c["rot"]) + float(c["vrot"]) * delta
	queue_redraw()
	if _elapsed >= LIFETIME_SECONDS:
		queue_free()


func _draw() -> void:
	var t: float = clampf(_elapsed / LIFETIME_SECONDS, 0.0, 1.0)
	var fade: float = 1.0 - t * t
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0

	# 碎箱瞬间闪光环与柔和尘雾
	if t < 0.55:
		var ring_t: float = t / 0.55
		draw_arc(
			Vector2.ZERO,
			(10.0 + 26.0 * ring_t) * tile_scale,
			0.0,
			TAU,
			20,
			Color(1.0, 0.94, 0.72, (1.0 - ring_t) * 0.72),
			2.8 * tile_scale,
			true,
		)
		draw_circle(Vector2.ZERO, (18.0 + 10.0 * ring_t) * tile_scale, Color(1.0, 0.96, 0.84, (1.0 - ring_t) * 0.28))

	# 飞散旋转木片与星火
	for c: Dictionary in _chunks:
		var pos: Vector2 = c["pos"] as Vector2
		var col: Color = c["col"] as Color
		col.a = fade
		if bool(c["is_spark"]):
			draw_circle(pos, 3.2 * tile_scale * fade, Color(1.0, 0.96, 0.78, fade))
		else:
			var sz: Vector2 = (c["size"] as Vector2) * (0.6 + 0.4 * fade)
			draw_set_transform(pos, float(c["rot"]), Vector2.ONE)
			draw_rect(Rect2(-sz * 0.5, sz), col)
			draw_rect(Rect2(-sz * 0.5, sz), Color(0.24, 0.14, 0.08, fade * 0.8), false, 1.2)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
