class_name ShieldBubble
extends Node2D

const SHIELD_ICON: Texture2D = preload("res://art/pickups/pickup_shield.png")

var _elapsed: float = 0.0


func _ready() -> void:
	z_index = 2
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_elapsed += delta
	queue_redraw()


func _draw() -> void:
	if not visible:
		return
	var tile_scale: float = float(Constants.TILE_SIZE) / 64.0
	var center: Vector2 = Vector2(0.0, -3.0 * tile_scale)
	var pulse: float = 0.95 + 0.05 * sin(_elapsed * 6.0)
	var radius: float = 34.0 * tile_scale * pulse

	# 外层淡紫光晕 + 半透明水晶体护盾罩（绘制在角色精灵前方，套在身上清晰可见）。
	draw_circle(center, radius + 3.5 * tile_scale, Color(0.70, 0.56, 1.0, 0.16))
	draw_circle(center, radius, Color(0.78, 0.68, 1.0, 0.26))
	draw_arc(center, radius, 0.0, TAU, 36, Color(0.95, 0.90, 1.0, 0.95), 2.8)
	draw_arc(center, radius - 3.0 * tile_scale, 0.0, TAU, 36, Color(0.72, 0.92, 1.0, 0.55), 1.6)

	# 左上角泡泡高光弧（与 STYLE_BIBLE 左上打光一致）。
	draw_arc(center, radius - 5.5 * tile_scale, -PI * 0.85, -PI * 0.42, 14, Color(1.0, 1.0, 1.0, 0.85), 2.8)

	# 4 枚环绕旋转的花瓣光点。
	for i: int in range(4):
		var angle: float = _elapsed * 2.4 + float(i) * (TAU * 0.25)
		var dot_pos: Vector2 = center + Vector2(cos(angle), sin(angle)) * radius
		draw_circle(dot_pos, 3.2 * tile_scale, Color(1.0, 0.97, 1.0, 0.95))
		draw_circle(dot_pos, 5.2 * tile_scale, Color(0.80, 0.64, 1.0, 0.35))

	# 右上角微型护盾徽章，确保全图一眼识别。
	var icon_size: float = 18.0 * tile_scale
	var badge_pos: Vector2 = center + Vector2(radius * 0.65, -radius * 0.72)
	var badge_rect: Rect2 = Rect2(badge_pos - Vector2(icon_size, icon_size) * 0.5, Vector2(icon_size, icon_size))
	draw_texture_rect(SHIELD_ICON, badge_rect, false)
