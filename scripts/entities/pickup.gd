class_name Pickup
extends Node2D

enum Type { RANGE, CAPACITY, SPEED, KICK, SHIELD, LASER, HEAL, FREEZE, FIREBALL }

const TEXTURES: Dictionary = {
	Type.RANGE: preload("res://art/pickups/pickup_range.png"),
	Type.CAPACITY: preload("res://art/pickups/pickup_capacity.png"),
	Type.SPEED: preload("res://art/pickups/pickup_speed.png"),
	Type.KICK: preload("res://art/pickups/pickup_kick.png"),
	Type.SHIELD: preload("res://art/pickups/pickup_shield.png"),
	Type.LASER: preload("res://art/pickups/pickup_laser.png"),
	Type.HEAL: preload("res://art/pickups/pickup_heal.png"),
	Type.FREEZE: preload("res://art/pickups/pickup_freeze.png"),
	Type.FIREBALL: preload("res://art/pickups/pickup_fireball.png"),
}
const GLOW_COLORS: Dictionary = {
	Type.RANGE: Color(1.0, 0.72, 0.42, 0.34),
	Type.CAPACITY: Color(0.55, 0.78, 1.0, 0.34),
	Type.SPEED: Color(0.66, 0.90, 0.52, 0.34),
	Type.KICK: Color(0.96, 0.56, 0.66, 0.40),
	Type.SHIELD: Color(0.76, 0.62, 1.0, 0.40),
	Type.LASER: Color(0.32, 0.90, 1.0, 0.44),
	Type.HEAL: Color(1.0, 0.76, 0.56, 0.44),
	Type.FREEZE: Color(0.46, 0.84, 1.0, 0.44),
	Type.FIREBALL: Color(1.0, 0.48, 0.28, 0.44),
}

var pickup_type: int
var lifetime_remaining: float = Constants.PICKUP_LIFETIME_SECONDS

var _sprite: Sprite2D = null
var _elapsed: float = 0.0


func setup(pickup_type: int) -> void:
	self.pickup_type = pickup_type
	match pickup_type:
		Type.KICK:
			lifetime_remaining = Constants.PICKUP_KICK_LIFETIME_SECONDS
		Type.SHIELD:
			lifetime_remaining = Constants.PICKUP_SHIELD_LIFETIME_SECONDS
		Type.LASER:
			lifetime_remaining = Constants.PICKUP_LASER_LIFETIME_SECONDS
		Type.HEAL:
			lifetime_remaining = Constants.PICKUP_HEAL_LIFETIME_SECONDS
		Type.FREEZE:
			lifetime_remaining = Constants.PICKUP_FREEZE_LIFETIME_SECONDS
		Type.FIREBALL:
			lifetime_remaining = Constants.PICKUP_FIREBALL_LIFETIME_SECONDS
		_:
			lifetime_remaining = Constants.PICKUP_LIFETIME_SECONDS
	z_index = 1
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	_sprite = Sprite2D.new()
	_sprite.texture = TEXTURES[pickup_type] as Texture2D
	_sprite.scale = Vector2.ONE * (tile_scale * 0.5)
	add_child(_sprite)
	var pop_tween: Tween = create_tween()
	pop_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	pop_tween.tween_property(_sprite, "scale", Vector2.ONE * tile_scale, 0.18)
	queue_redraw()


func _process(delta: float) -> void:
	_elapsed += delta
	if _sprite != null:
		# 仅微调子精灵局部 Y 坐标实现轻盈浮动，节点本身严格保持在格中心。
		_sprite.position.y = sin(_elapsed * 4.5) * 2.8
	if lifetime_remaining <= Constants.PICKUP_BLINK_WARNING_SECONDS and lifetime_remaining > 0.0:
		modulate.a = 0.25 if int(lifetime_remaining * 10.0) % 2 == 0 else 1.0
	else:
		modulate.a = 1.0
	queue_redraw()


func _draw() -> void:
	var base_color: Color = GLOW_COLORS.get(pickup_type, Color(1.0, 0.96, 0.80, 0.30)) as Color
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	var pulse: float = (0.85 + 0.15 * sin(_elapsed * 4.5)) * tile_scale
	draw_circle(Vector2.ZERO, 22.0 * pulse, base_color)
	draw_circle(Vector2.ZERO, 15.0 * pulse, Color(1.0, 1.0, 1.0, 0.22))