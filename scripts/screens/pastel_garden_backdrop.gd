class_name PastelGardenBackdrop
extends Control

var _elapsed: float = 0.0
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 20261123
	_particles.clear()
	var palette: Array[Color] = [
		Color(0.98, 0.72, 0.80, 0.42),
		Color(0.74, 0.88, 0.56, 0.40),
		Color(0.99, 0.86, 0.46, 0.42),
		Color(0.66, 0.86, 0.96, 0.38),
		Color(0.84, 0.76, 0.96, 0.38),
	]
	for i: int in range(26):
		_particles.append({
			"x": _rng.randf_range(0.0, 1280.0),
			"y": _rng.randf_range(0.0, 800.0),
			"vx": _rng.randf_range(10.0, 26.0),
			"vy": _rng.randf_range(8.0, 20.0),
			"r": _rng.randf_range(4.0, 9.5),
			"phase": float(i) * 0.65,
			"kind": i % 3,
			"color": palette[i % palette.size()],
		})


func _process(delta: float) -> void:
	_elapsed += delta
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 800.0)
	for p: Dictionary in _particles:
		var x: float = float(p["x"]) + float(p["vx"]) * delta
		var y: float = float(p["y"]) + float(p["vy"]) * delta
		x += sin(_elapsed * 1.4 + float(p["phase"])) * 8.0 * delta
		p["x"] = fposmod(x, w + 40.0) - 20.0
		p["y"] = fposmod(y, h + 40.0) - 20.0
	queue_redraw()


func _draw() -> void:
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 800.0)

	# 柔和四角暖光晕与精致点阵底纹
	draw_circle(Vector2(w * 0.84, h * 0.16), 240.0, Color(0.82, 0.92, 0.70, 0.22))
	draw_circle(Vector2(w * 0.12, h * 0.86), 210.0, Color(0.99, 0.88, 0.72, 0.20))
	draw_circle(Vector2(w * 0.50, h * 0.45), 320.0, Color(1.0, 0.99, 0.94, 0.25))

	var dot_col := Color(0.54, 0.66, 0.48, 0.10)
	for gx: int in range(32, int(w), 64):
		for gy: int in range(32, int(h), 64):
			draw_circle(Vector2(float(gx), float(gy)), 1.6, dot_col)

	# 轻盈漂浮的花瓣、四芒星与光泡
	for p: Dictionary in _particles:
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var r: float = float(p["r"])
		var col: Color = p["color"] as Color
		var kind: int = int(p["kind"])
		if kind == 0:
			# 粉彩小花瓣
			var ang: float = _elapsed * 0.9 + float(p["phase"])
			draw_set_transform(pos, ang, Vector2(1.35, 0.72))
			draw_circle(Vector2.ZERO, r, col)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif kind == 1:
			# 微光星芒
			var s: float = r * (0.85 + 0.25 * sin(_elapsed * 3.2 + float(p["phase"])))
			draw_line(pos - Vector2(s, 0.0), pos + Vector2(s, 0.0), col, 2.0, true)
			draw_line(pos - Vector2(0.0, s), pos + Vector2(0.0, s), col, 2.0, true)
			draw_circle(pos, s * 0.32, Color(1.0, 1.0, 0.96, col.a * 1.2))
		else:
			# 柔和气泡圈
			draw_arc(pos, r * 1.1, 0.0, TAU, 18, col, 1.8, true)
