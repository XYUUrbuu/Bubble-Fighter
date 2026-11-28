class_name PastelGardenBackdrop
extends Control

const BG_SHADER: Shader = preload("res://shaders/interactive_garden_bg.gdshader")
const NODE_COUNT: int = 24
const PARTICLE_COUNT: int = 44
const TRAIL_MAX_POINTS: int = 16

var overlay_only: bool = false

var _elapsed: float = 0.0
var _shader_rect: ColorRect = null
var _shader_mat: ShaderMaterial = null
var _rng := RandomNumberGenerator.new()

var _mouse_target: Vector2 = Vector2(640.0, 400.0)
var _mouse_smooth: Vector2 = Vector2(640.0, 400.0)
var _mouse_vel: Vector2 = Vector2.ZERO
var _mouse_active: bool = false

var _accent_current: Color = Color(0.45, 0.78, 0.52)
var _accent_target: Color = Color(0.45, 0.78, 0.52)
var _secondary_current: Color = Color(0.52, 0.78, 0.92)
var _secondary_target: Color = Color(0.52, 0.78, 0.92)

var _pulse_uv: Vector2 = Vector2(0.5, 0.5)
var _pulse_progress: float = 1.0

var _nodes: Array[Dictionary] = []
var _particles: Array[Dictionary] = []
var _trail: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.seed = 20261123

	_shader_rect = ColorRect.new()
	_shader_rect.name = "AuroraShaderLayer"
	_shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shader_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shader_rect.show_behind_parent = true
	_shader_mat = ShaderMaterial.new()
	_shader_mat.shader = BG_SHADER
	_shader_rect.material = _shader_mat
	if overlay_only:
		_shader_rect.modulate.a = 0.0
	add_child(_shader_rect)

	_init_pollen_motes()
	_init_particles()
	_sync_shader_uniforms()


func set_overlay_only(enabled: bool) -> void:
	overlay_only = enabled
	if _shader_rect != null:
		_shader_rect.modulate.a = 0.0 if enabled else 1.0


func set_theme_accent(primary: Color, secondary: Color = Color(-1.0, 0.0, 0.0)) -> void:
	_accent_target = primary.lightened(0.06)
	if secondary.r < 0.0:
		var h: float = fposmod(primary.h + 0.12, 1.0)
		_secondary_target = Color.from_hsv(h, clampf(primary.s * 0.75, 0.25, 0.75), clampf(primary.v * 0.98, 0.72, 0.98))
	else:
		_secondary_target = secondary


func trigger_pulse(global_pos: Vector2, color: Color = Color(-1.0, 0.0, 0.0)) -> void:
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 800.0)
	var local_pos: Vector2 = global_pos - global_position
	_pulse_uv = Vector2(clampf(local_pos.x / w, 0.0, 1.0), clampf(local_pos.y / h, 0.0, 1.0))
	_pulse_progress = 0.0
	var burst_col: Color = _accent_target if color.r < 0.0 else color
	for i: int in range(12):
		var ang: float = TAU * float(i) / 12.0 + _rng.randf_range(-0.18, 0.18)
		var spd: float = _rng.randf_range(85.0, 210.0)
		_sparks.append({
			"pos": local_pos,
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"life": 0.0,
			"max_life": _rng.randf_range(0.45, 0.78),
			"r": _rng.randf_range(2.8, 5.4),
			"color": burst_col.lerp(Color(1.0, 0.88, 0.56), 0.35),
		})


func get_parallax_offset(strength: float = 16.0) -> Vector2:
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 800.0)
	var norm := Vector2((_mouse_smooth.x / w) - 0.5, (_mouse_smooth.y / h) - 0.5)
	return -norm * strength


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_mouse_target = mm.position - global_position
		_mouse_active = true
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_target = mb.position - global_position
			_mouse_active = true
			trigger_pulse(mb.position)


func _init_pollen_motes() -> void:
	_nodes.clear()
	for i: int in range(NODE_COUNT):
		var depth: float = _rng.randf_range(0.35, 1.0)
		_nodes.append({
			"base": Vector2(_rng.randf_range(40.0, 1240.0), _rng.randf_range(40.0, 760.0)),
			"pos": Vector2.ZERO,
			"vel": Vector2(_rng.randf_range(-10.0, 14.0), _rng.randf_range(-10.0, 8.0)),
			"depth": depth,
			"phase": _rng.randf_range(0.0, TAU),
			"radius": lerpf(2.2, 4.8, depth),
		})


func _init_particles() -> void:
	_particles.clear()
	for i: int in range(PARTICLE_COUNT):
		var depth: float = _rng.randf_range(0.45, 1.0)
		_particles.append({
			"x": _rng.randf_range(0.0, 1280.0),
			"y": _rng.randf_range(0.0, 800.0),
			"vx": _rng.randf_range(12.0, 28.0) * depth,
			"vy": _rng.randf_range(6.0, 18.0) * depth,
			"ix": 0.0,
			"iy": 0.0,
			"r": _rng.randf_range(3.6, 7.8) * depth,
			"phase": float(i) * 0.71,
			"depth": depth,
			"kind": i % 3,
			"tint": _rng.randf(),
		})


func _process(delta: float) -> void:
	_elapsed += delta
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 800.0)

	if not _mouse_active:
		_mouse_target = Vector2(
			w * (0.5 + 0.16 * sin(_elapsed * 0.42)),
			h * (0.48 + 0.12 * cos(_elapsed * 0.35))
		)
	var prev_mouse: Vector2 = _mouse_smooth
	_mouse_smooth = _mouse_smooth.lerp(_mouse_target, clampf(delta * 9.5, 0.0, 1.0))
	_mouse_vel = (_mouse_smooth - prev_mouse) / maxf(delta, 0.001)

	var col_t: float = clampf(delta * 4.5, 0.0, 1.0)
	_accent_current = _accent_current.lerp(_accent_target, col_t)
	_secondary_current = _secondary_current.lerp(_secondary_target, col_t)

	if _pulse_progress < 1.0:
		_pulse_progress = minf(_pulse_progress + delta * 1.45, 1.0)

	if _mouse_active and _mouse_vel.length() > 45.0:
		_trail.append({
			"pos": _mouse_smooth,
			"life": 0.0,
			"max_life": 0.28,
		})
		if _trail.size() > TRAIL_MAX_POINTS:
			_trail.pop_front()
	for idx: int in range(_trail.size() - 1, -1, -1):
		var item: Dictionary = _trail[idx]
		item["life"] = float(item["life"]) + delta
		if float(item["life"]) >= float(item["max_life"]):
			_trail.remove_at(idx)

	var norm_mouse := Vector2((_mouse_smooth.x / w) - 0.5, (_mouse_smooth.y / h) - 0.5)
	for n: Dictionary in _nodes:
		var base: Vector2 = n["base"] as Vector2
		var v: Vector2 = n["vel"] as Vector2
		base += v * delta
		if base.x < -30.0:
			base.x = w + 30.0
		elif base.x > w + 30.0:
			base.x = -30.0
		if base.y < -30.0:
			base.y = h + 30.0
		elif base.y > h + 30.0:
			base.y = -30.0
		n["base"] = base
		var depth: float = float(n["depth"])
		n["pos"] = base - norm_mouse * (34.0 * depth)

	var clamped_mvel: Vector2 = _mouse_vel.limit_length(850.0)
	for p: Dictionary in _particles:
		var depth: float = float(p["depth"])
		var px: float = float(p["x"])
		var py: float = float(p["y"])
		var ix: float = float(p["ix"])
		var iy: float = float(p["iy"])

		var d_vec := Vector2(px, py) - _mouse_smooth
		var d: float = d_vec.length()
		if d < 155.0 and d > 0.5:
			var influence: float = (1.0 - d / 155.0) * depth
			var push_dir: Vector2 = d_vec.normalized()
			ix += (push_dir.x * 210.0 + clamped_mvel.x * 0.36) * influence * delta
			iy += (push_dir.y * 210.0 + clamped_mvel.y * 0.36) * influence * delta

		var damp: float = exp(-delta * 2.8)
		ix *= damp
		iy *= damp
		px += (float(p["vx"]) + ix + sin(_elapsed * 1.4 + float(p["phase"])) * 14.0) * delta
		py += (float(p["vy"]) + iy + cos(_elapsed * 1.1 + float(p["phase"])) * 7.0) * delta
		p["x"] = fposmod(px + 24.0, w + 48.0) - 24.0
		p["y"] = fposmod(py + 24.0, h + 48.0) - 24.0
		p["ix"] = ix
		p["iy"] = iy

	for idx: int in range(_sparks.size() - 1, -1, -1):
		var sp: Dictionary = _sparks[idx]
		sp["life"] = float(sp["life"]) + delta
		if float(sp["life"]) >= float(sp["max_life"]):
			_sparks.remove_at(idx)
			continue
		var sv: Vector2 = (sp["vel"] as Vector2) * exp(-delta * 3.6)
		sp["vel"] = sv
		sp["pos"] = (sp["pos"] as Vector2) + sv * delta

	_sync_shader_uniforms()
	queue_redraw()


func _sync_shader_uniforms() -> void:
	if _shader_mat == null:
		return
	var w: float = maxf(size.x, 1280.0)
	var h: float = maxf(size.y, 800.0)
	_shader_mat.set_shader_parameter("u_time", _elapsed)
	_shader_mat.set_shader_parameter("u_resolution", Vector2(w, h))
	_shader_mat.set_shader_parameter("u_mouse", Vector2(clampf(_mouse_smooth.x / w, 0.0, 1.0), clampf(_mouse_smooth.y / h, 0.0, 1.0)))
	_shader_mat.set_shader_parameter("u_accent", Vector3(_accent_current.r, _accent_current.g, _accent_current.b))
	_shader_mat.set_shader_parameter("u_secondary", Vector3(_secondary_current.r, _secondary_current.g, _secondary_current.b))
	_shader_mat.set_shader_parameter("u_pulse_pos", _pulse_uv)
	_shader_mat.set_shader_parameter("u_pulse_progress", _pulse_progress)


func _draw() -> void:
	# 1. 柔和暖阳花粉微尘（无科技线条，保持温暖治愈绘本氛围）
	for n: Dictionary in _nodes:
		var pos: Vector2 = n["pos"] as Vector2
		var r: float = float(n["radius"])
		var pulse: float = 0.72 + 0.28 * sin(_elapsed * 2.2 + float(n["phase"]))
		draw_circle(pos, r * 2.4, Color(1.0, 0.96, 0.80, 0.16 * pulse))
		draw_circle(pos, r * 0.9, Color(1.0, 0.99, 0.92, 0.56 * pulse))

	# 2. 随微风与鼠标轻拂飘舞的樱粉/鹅黄花瓣与暖光星芒
	var petal_palette: Array[Color] = [
		Color(1.0, 0.78, 0.84, 1.0),
		Color(1.0, 0.92, 0.68, 1.0),
		Color(0.98, 0.96, 0.90, 1.0),
	]
	for p: Dictionary in _particles:
		var pos := Vector2(float(p["x"]), float(p["y"]))
		var r: float = float(p["r"])
		var tint: float = float(p["tint"])
		var base_c: Color = petal_palette[int(tint * 2.99) % petal_palette.size()]
		var col: Color = base_c.lerp(_accent_current.lightened(0.35), 0.28)
		col.a = lerpf(0.30, 0.62, float(p["depth"]))
		var kind: int = int(p["kind"])
		if kind == 0 or kind == 2:
			var ang: float = _elapsed * 0.95 + float(p["phase"])
			draw_set_transform(pos, ang, Vector2(1.45, 0.72))
			draw_circle(Vector2.ZERO, r * 0.92, col)
			draw_circle(Vector2(-r * 0.18, 0.0), r * 0.42, Color(1.0, 1.0, 0.98, col.a * 0.75))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			var s: float = r * (0.78 + 0.24 * sin(_elapsed * 3.0 + float(p["phase"])))
			draw_line(pos - Vector2(s, 0.0), pos + Vector2(s, 0.0), Color(1.0, 0.96, 0.76, col.a * 0.95), 1.6, true)
			draw_line(pos - Vector2(0.0, s), pos + Vector2(0.0, s), Color(1.0, 0.96, 0.76, col.a * 0.95), 1.6, true)
			draw_circle(pos, s * 0.26, Color(1.0, 1.0, 0.98, col.a))

	# 3. 轻盈暖金花尘拖尾
	if _trail.size() >= 2:
		for i: int in range(1, _trail.size()):
			var a: Dictionary = _trail[i - 1]
			var b: Dictionary = _trail[i]
			var life_ratio: float = 1.0 - float(b["life"]) / float(b["max_life"])
			var tc := Color(1.0, 0.92, 0.68, life_ratio * 0.34)
			draw_line(a["pos"] as Vector2, b["pos"] as Vector2, tc, 1.0 + life_ratio * 2.4, true)

	# 4. 点击绽放的暖阳花瓣星火
	for sp: Dictionary in _sparks:
		var t: float = 1.0 - float(sp["life"]) / float(sp["max_life"])
		var sc: Color = sp["color"] as Color
		sc.a = t * 0.88
		var sr: float = float(sp["r"]) * (0.45 + 0.55 * t)
		var pos: Vector2 = sp["pos"] as Vector2
		draw_circle(pos, sr * 1.6, Color(1.0, 0.96, 0.84, sc.a * 0.32))
		draw_circle(pos, sr, sc)
