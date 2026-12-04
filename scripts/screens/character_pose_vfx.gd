class_name CharacterPoseVfx
extends Control

const DURATION: float = 0.88

var _character_id: StringName = &""
var _elapsed: float = DURATION
var _particles: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _portrait_ref: Control = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()


func bind_portrait(portrait: Control) -> void:
	_portrait_ref = portrait


func is_playing() -> bool:
	return _elapsed < DURATION


func get_active_pose_id() -> StringName:
	return _character_id if is_playing() else &""


func clear_pose() -> void:
	_character_id = &""
	_elapsed = DURATION
	_particles.clear()
	queue_redraw()


func trigger_pose(character_id: StringName) -> void:
	_character_id = character_id
	_elapsed = 0.0
	_particles.clear()
	var center: Vector2 = size * 0.5
	if center.length_squared() < 1.0:
		center = Vector2(115.0, 105.0)

	match character_id:
		&"gpt":
			for i: int in range(14):
				var ang: float = TAU * float(i) / 14.0 + _rng.randf_range(-0.2, 0.2)
				_particles.append({
					"pos": center + Vector2(cos(ang) * 52.0, sin(ang) * 42.0),
					"vel": Vector2(cos(ang) * 56.0, sin(ang) * 44.0 - 26.0),
					"r": _rng.randf_range(3.0, 5.8),
					"col": Color(1.0, 0.86, 0.48) if i % 2 == 0 else Color(0.86, 0.64, 1.0),
				})
		&"claude":
			for i: int in range(14):
				var ang: float = TAU * float(i) / 14.0
				_particles.append({
					"pos": center + Vector2(cos(ang) * 50.0, sin(ang) * 40.0),
					"vel": Vector2(cos(ang) * 50.0, sin(ang) * 40.0 - 28.0),
					"r": _rng.randf_range(3.2, 6.2),
					"col": Color(1.0, 0.88, 0.46) if i % 2 == 0 else Color(1.0, 0.70, 0.48),
				})
		&"grok":
			for i: int in range(14):
				var ang: float = TAU * float(i) / 14.0 + _rng.randf_range(-0.18, 0.18)
				_particles.append({
					"pos": center + Vector2(cos(ang) * 54.0, sin(ang) * 42.0),
					"vel": Vector2(cos(ang) * 62.0, sin(ang) * 48.0 - 24.0),
					"r": _rng.randf_range(3.2, 6.0),
					"col": Color(1.0, 0.86, 0.34) if i % 2 == 0 else Color(1.0, 0.58, 0.34),
				})
		&"deepseek":
			for i: int in range(16):
				var ang: float = -PI * 0.5 + _rng.randf_range(-1.35, 1.35)
				_particles.append({
					"pos": center + Vector2(_rng.randf_range(-62.0, 62.0), _rng.randf_range(-8.0, 48.0)),
					"vel": Vector2.RIGHT.rotated(ang) * _rng.randf_range(44.0, 108.0),
					"r": _rng.randf_range(3.4, 7.0),
					"col": Color(0.46, 0.88, 1.0) if i % 2 == 0 else Color(0.84, 0.97, 1.0),
				})
		&"chinatsu":
			# 千夏音浪天使：粉樱扩音音浪 + 薄荷星芒羽翼粒子扩散
			var sonic_palette: Array[Color] = [
				Color(0.96, 0.50, 0.70),
				Color(0.56, 0.90, 0.78),
				Color(1.0, 0.76, 0.86),
				Color(1.0, 0.96, 0.82),
			]
			for i: int in range(18):
				var a: float = (float(i) / 18.0) * TAU + _rng.randf_range(-0.14, 0.14)
				var sp: float = _rng.randf_range(76.0, 175.0)
				_particles.append({
					"kind": "star" if i % 2 == 0 else "orb",
					"pos": center + Vector2(cos(a), sin(a)) * _rng.randf_range(8.0, 22.0),
					"vel": Vector2(cos(a), sin(a)) * sp + Vector2(0.0, -34.0),
					"r": _rng.randf_range(4.2, 7.6),
					"rot": _rng.randf() * TAU,
					"col": sonic_palette[i % sonic_palette.size()],
				})
		&"doubao":
			# 豆包元气团子：呼应手绘欢呼立绘的暖金星芒 + 糖果彩纸欢庆喷射
			var candy_palette: Array[Color] = [
				Color(1.0, 0.86, 0.24),
				Color(1.0, 0.66, 0.34),
				Color(1.0, 0.72, 0.86),
				Color(0.62, 0.86, 1.0),
			]
			for i: int in range(18):
				var ang: float = TAU * float(i) / 18.0 + _rng.randf_range(-0.16, 0.16)
				_particles.append({
					"pos": center + Vector2(cos(ang) * 48.0, sin(ang) * 40.0),
					"vel": Vector2(cos(ang) * _rng.randf_range(54.0, 82.0), sin(ang) * _rng.randf_range(42.0, 66.0) - 30.0),
					"r": _rng.randf_range(3.4, 6.4),
					"col": candy_palette[i % candy_palette.size()],
					"confetti": i % 3 == 2,
				})
	queue_redraw()


func _process(delta: float) -> void:
	if _elapsed < DURATION:
		_elapsed += delta
		for p: Dictionary in _particles:
			var v: Vector2 = (p["vel"] as Vector2) * exp(-delta * 2.6)
			p["vel"] = v
			p["pos"] = (p["pos"] as Vector2) + v * delta
		queue_redraw()


func _draw() -> void:
	if _elapsed >= DURATION:
		return
	var t: float = clampf(_elapsed / DURATION, 0.0, 1.0)
	var fade: float = sin(minf(t * 3.4, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, (t - 0.55) / 0.45))
	var center: Vector2 = size * 0.5

	# 欢呼起跳瞬间的柔和星环波纹
	var ring_col: Color = Color(1.0, 0.88, 0.46)
	match _character_id:
		&"gpt":
			ring_col = Color(0.86, 0.66, 1.0)
		&"claude":
			ring_col = Color(1.0, 0.82, 0.46)
		&"grok":
			ring_col = Color(1.0, 0.78, 0.32)
		&"deepseek":
			ring_col = Color(0.46, 0.86, 1.0)
		&"doubao":
			ring_col = Color(1.0, 0.84, 0.24)
		&"chinatsu":
			ring_col = Color(0.95, 0.52, 0.70)
	var r1: float = lerpf(32.0, 96.0, t)
	draw_arc(center, r1, 0.0, TAU, 32, Color(ring_col.r, ring_col.g, ring_col.b, 0.48 * fade), 2.2, true)
	if _character_id == &"chinatsu":
		var rc2: float = lerpf(18.0, 78.0, t)
		draw_arc(center, rc2, 0.0, TAU, 28, Color(0.56, 0.90, 0.78, 0.45 * fade), 2.0, true)
	if _character_id == &"doubao":
		var r2: float = lerpf(20.0, 74.0, t)
		draw_arc(center, r2, 0.0, TAU, 28, Color(1.0, 0.70, 0.34, 0.42 * fade), 1.8, true)

	# 角色专属外围星芒 / 泡泡粒子（环绕外圈，完全不遮挡立绘与脚底跳跃阴影）
	for p: Dictionary in _particles:
		var pos: Vector2 = p["pos"] as Vector2
		var col: Color = p["col"] as Color
		col.a = fade * 0.92
		var r: float = float(p["r"]) * (0.5 + 0.5 * fade)
		if _character_id == &"deepseek":
			draw_arc(pos, r, 0.0, TAU, 14, col, 1.7, true)
			draw_circle(pos + Vector2(-r * 0.3, -r * 0.3), r * 0.25, Color(1.0, 1.0, 1.0, fade * 0.82))
		elif bool(p.get("confetti", false)):
			draw_circle(pos, r * 0.68, col)
			draw_circle(pos + Vector2(-r * 0.2, -r * 0.2), r * 0.26, Color(1.0, 1.0, 0.98, fade * 0.86))
		else:
			_draw_star4(pos, r * 1.32, col)


func _draw_star4(pos: Vector2, r: float, col: Color) -> void:
	draw_line(pos - Vector2(r, 0.0), pos + Vector2(r, 0.0), col, 1.9, true)
	draw_line(pos - Vector2(0.0, r), pos + Vector2(0.0, r), col, 1.9, true)
	draw_circle(pos, r * 0.28, Color(1.0, 1.0, 0.98, col.a))
