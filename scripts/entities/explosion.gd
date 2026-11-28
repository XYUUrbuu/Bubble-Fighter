class_name Explosion
extends Node2D

enum Piece { CENTER, ARM, END }

const LIFETIME_SECONDS: float = 0.6
const CENTER_TEXTURES: Array[Texture2D] = [
	preload("res://art/vfx/blast_center_01.png"),
	preload("res://art/vfx/blast_center_02.png"),
	preload("res://art/vfx/blast_center_03.png"),
]
const ARM_TEXTURES: Array[Texture2D] = [
	preload("res://art/vfx/blast_arm_01.png"),
	preload("res://art/vfx/blast_arm_02.png"),
	preload("res://art/vfx/blast_arm_03.png"),
]
const END_TEXTURES: Array[Texture2D] = [
	preload("res://art/vfx/blast_end_01.png"),
	preload("res://art/vfx/blast_end_02.png"),
	preload("res://art/vfx/blast_end_03.png"),
]

var _remaining: float = LIFETIME_SECONDS
var _elapsed: float = 0.0
var _piece: int = Piece.CENTER
var _direction: Vector2i = Vector2i.ZERO
var _sprite: AnimatedSprite2D = null
var _embers: Array[Dictionary] = []


func setup(piece: int, direction: Vector2i) -> void:
	z_index = 22
	_piece = piece
	_direction = direction
	_elapsed = 0.0
	var textures: Array[Texture2D] = CENTER_TEXTURES
	if piece == Piece.ARM:
		textures = ARM_TEXTURES
	elif piece == Piece.END:
		textures = END_TEXTURES

	var frames := SpriteFrames.new()
	frames.add_animation(&"blast")
	frames.set_animation_loop(&"blast", false)
	frames.set_animation_speed(&"blast", 6.5)
	for texture in textures:
		frames.add_frame(&"blast", texture)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.animation = &"blast"
	_sprite.scale = Vector2.ONE * (float(Constants.TILE_SIZE) / 64.0)
	if piece != Piece.CENTER:
		_sprite.rotation = Vector2(direction).angle()
	add_child(_sprite)
	_sprite.play()

	# 为爆炸中心与末端生成飞溅火星颗粒
	_embers.clear()
	if piece == Piece.CENTER or piece == Piece.END:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var count: int = 8 if piece == Piece.CENTER else 4
		var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
		for i: int in range(count):
			var base_ang: float = (TAU * float(i) / float(count)) if piece == Piece.CENTER else (Vector2(direction).angle() + rng.randf_range(-0.9, 0.9))
			_embers.append({
				"pos": Vector2.ZERO,
				"vel": Vector2.RIGHT.rotated(base_ang) * rng.randf_range(55.0, 145.0) * tile_scale,
				"r": rng.randf_range(2.2, 4.4) * tile_scale,
				"hot": i % 2 == 0,
			})
	queue_redraw()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_remaining = maxf(_remaining - delta, 0.0)
	var progress: float = clampf(_elapsed / LIFETIME_SECONDS, 0.0, 1.0)
	for e: Dictionary in _embers:
		var v: Vector2 = (e["vel"] as Vector2) * exp(-delta * 4.2)
		e["vel"] = v
		e["pos"] = (e["pos"] as Vector2) + v * delta
	if _sprite != null:
		var base_s: float = float(Constants.TILE_SIZE) / 64.0
		var pop: float = 1.0 + sin(minf(progress * 4.5, 1.0) * PI) * 0.14
		_sprite.scale = Vector2.ONE * (base_s * pop)
		if _remaining < 0.22:
			_sprite.modulate.a = clampf(_remaining / 0.22, 0.0, 1.0)
	queue_redraw()
	if _remaining <= 0.0:
		queue_free()


func _draw() -> void:
	var progress: float = clampf(_elapsed / LIFETIME_SECONDS, 0.0, 1.0)
	var alpha: float = clampf(1.0 - progress * 1.15, 0.0, 1.0)
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	var half_t: float = float(Constants.TILE_SIZE) * 0.5

	if _piece == Piece.CENTER:
		# 炽白核心能量球 + 扩散冲击波光环
		var core_r: float = (22.0 * (1.0 - progress * 0.55)) * tile_scale
		draw_circle(Vector2.ZERO, core_r * 1.45, Color(1.0, 0.58, 0.16, 0.36 * alpha))
		draw_circle(Vector2.ZERO, core_r * 0.85, Color(1.0, 0.96, 0.78, 0.72 * alpha))
		if progress < 0.6:
			var rt: float = progress / 0.6
			draw_arc(Vector2.ZERO, (14.0 + 30.0 * rt) * tile_scale, 0.0, TAU, 24, Color(1.0, 0.92, 0.56, (1.0 - rt) * 0.82), 3.0 * tile_scale, true)
	else:
		# 炽热等离子核心光轴（增强现代流光爆发感）
		var dir_vec: Vector2 = Vector2(_direction)
		var start_p: Vector2 = -dir_vec * half_t
		var end_p: Vector2 = dir_vec * (half_t * (0.65 if _piece == Piece.END else 1.0))
		var w: float = (16.0 * (1.0 - progress * 0.75)) * tile_scale
		draw_line(start_p, end_p, Color(1.0, 0.64, 0.18, 0.34 * alpha), w * 1.6, true)
		draw_line(start_p, end_p, Color(1.0, 0.96, 0.76, 0.68 * alpha), w * 0.68, true)

	# 飞溅余烬火星
	for e: Dictionary in _embers:
		var pos: Vector2 = e["pos"] as Vector2
		var r: float = float(e["r"]) * (1.0 - progress * 0.7)
		var col: Color = Color(1.0, 0.96, 0.72, alpha) if bool(e["hot"]) else Color(1.0, 0.52, 0.18, alpha)
		draw_circle(pos, r * 1.8, Color(col.r, col.g, col.b, col.a * 0.35))
		draw_circle(pos, r, col)