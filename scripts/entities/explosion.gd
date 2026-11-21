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
var _sprite: AnimatedSprite2D = null


func setup(piece: int, direction: Vector2i) -> void:
	z_index = 22
	var textures: Array[Texture2D] = CENTER_TEXTURES
	if piece == Piece.ARM:
		textures = ARM_TEXTURES
	elif piece == Piece.END:
		textures = END_TEXTURES

	var frames := SpriteFrames.new()
	frames.add_animation(&"blast")
	frames.set_animation_loop(&"blast", false)
	frames.set_animation_speed(&"blast", 5.0)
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


func _physics_process(delta: float) -> void:
	_remaining = maxf(_remaining - delta, 0.0)
	if _sprite != null and _remaining < 0.20:
		_sprite.modulate.a = clampf(_remaining / 0.20, 0.0, 1.0)
	if _remaining <= 0.0:
		queue_free()