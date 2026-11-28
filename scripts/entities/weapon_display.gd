class_name WeaponDisplay
extends Node2D

const LASER_TEX: Texture2D = preload("res://art/pickups/pickup_laser.png")
const FREEZE_TEX: Texture2D = preload("res://art/pickups/pickup_freeze.png")
const FIREBALL_TEX: Texture2D = preload("res://art/pickups/pickup_fireball.png")

var _weapon_kind: StringName = &""
var _charges: int = 0
var _facing: Vector2i = Vector2i.DOWN
var _elapsed: float = 0.0
var _pop: float = 0.0
var _recoil: float = 0.0
var _sprite: Sprite2D = null


func _ready() -> void:
	z_index = 2
	visible = false
	_sprite = Sprite2D.new()
	_sprite.name = "WeaponSprite"
	add_child(_sprite)


func sync_weapon(laser_charges: int, freeze_charges: int, fireball_charges: int, facing: Vector2i, actor_alive: bool) -> void:
	_facing = facing if facing != Vector2i.ZERO else Vector2i.DOWN
	var next_kind: StringName = &""
	var next_charges: int = 0
	if actor_alive:
		if laser_charges > 0:
			next_kind = &"laser"
			next_charges = laser_charges
		elif freeze_charges > 0:
			next_kind = &"freeze"
			next_charges = freeze_charges
		elif fireball_charges > 0:
			next_kind = &"fireball"
			next_charges = fireball_charges

	if next_kind != _weapon_kind:
		_weapon_kind = next_kind
		if _weapon_kind != &"":
			_pop = 1.0
			_apply_weapon_texture()
	elif next_charges < _charges and next_kind != &"":
		_recoil = 1.0
	_charges = next_charges
	visible = _weapon_kind != &"" and _charges > 0


func get_active_weapon_kind() -> StringName:
	return _weapon_kind


func _apply_weapon_texture() -> void:
	if _sprite == null:
		return
	match _weapon_kind:
		&"laser":
			_sprite.texture = LASER_TEX
		&"freeze":
			_sprite.texture = FREEZE_TEX
		&"fireball":
			_sprite.texture = FIREBALL_TEX
		_:
			_sprite.texture = null


func _process(delta: float) -> void:
	if not visible or _sprite == null:
		return
	_elapsed += delta
	_pop = maxf(_pop - delta * 4.5, 0.0)
	_recoil = maxf(_recoil - delta * 7.0, 0.0)

	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	var bob: float = sin(_elapsed * 5.2) * 2.4 * tile_scale
	var anchor: Vector2 = _compute_anchor(tile_scale)
	var recoil_off: Vector2 = -Vector2(_facing) * (6.0 * _recoil * tile_scale)
	_sprite.position = anchor + Vector2(0.0, bob) + recoil_off

	var base_scale: float = 0.62 * tile_scale
	var scale_mult: float = 1.0 + sin(_pop * PI) * 0.32 + _recoil * 0.14
	_sprite.scale = Vector2.ONE * (base_scale * scale_mult)

	# 激光枪本身枪口朝左（美术原图朝向），按角色面朝方向自然翻转/旋转瞄准
	if _weapon_kind == &"laser":
		_sprite.flip_h = _facing == Vector2i.RIGHT
		if _facing == Vector2i.UP:
			_sprite.rotation = PI * 0.42
		elif _facing == Vector2i.DOWN:
			_sprite.rotation = -PI * 0.42
		else:
			_sprite.rotation = 0.0
	else:
		_sprite.flip_h = _facing == Vector2i.LEFT
		_sprite.rotation = sin(_elapsed * 3.0) * 0.10

	queue_redraw()


func _compute_anchor(tile_scale: float) -> Vector2:
	match _facing:
		Vector2i.LEFT:
			return Vector2(-23.0, 1.0) * tile_scale
		Vector2i.RIGHT:
			return Vector2(23.0, 1.0) * tile_scale
		Vector2i.UP:
			return Vector2(20.0, -9.0) * tile_scale
		_:
			return Vector2(20.0, 5.0) * tile_scale


func _draw() -> void:
	if not visible or _sprite == null:
		return
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	var pos: Vector2 = _sprite.position
	var glow_col: Color = _get_glow_color()
	var pulse: float = 0.86 + 0.14 * sin(_elapsed * 6.0)

	# 武器背后的明亮元素光晕与精致微光环（确保在草地/石砖上一眼看清所持武器）
	draw_circle(pos, 16.5 * tile_scale * pulse, Color(glow_col.r, glow_col.g, glow_col.b, 0.34))
	draw_arc(pos, 15.0 * tile_scale * pulse, _elapsed * 2.8, _elapsed * 2.8 + PI * 1.35, 16, Color(glow_col.r, glow_col.g, glow_col.b, 0.85), 1.8, true)

	# 武器下方清晰弹药点数指示（最多 3 发，让玩家无需转头看 HUD 即知剩余发数）
	var pip_count: int = clampi(_charges, 1, 5)
	var spacing: float = 6.2 * tile_scale
	var start_x: float = pos.x - float(pip_count - 1) * spacing * 0.5
	var pip_y: float = pos.y + 15.0 * tile_scale
	for i: int in range(pip_count):
		var pc := Vector2(start_x + float(i) * spacing, pip_y)
		draw_circle(pc, 3.0 * tile_scale, Color(0.08, 0.14, 0.14, 0.88))
		draw_circle(pc, 2.0 * tile_scale, glow_col.lightened(0.32))


func _get_glow_color() -> Color:
	match _weapon_kind:
		&"laser":
			return Color(0.28, 0.94, 1.0)
		&"freeze":
			return Color(0.52, 0.82, 1.0)
		&"fireball":
			return Color(1.0, 0.52, 0.20)
		_:
			return Color.WHITE
