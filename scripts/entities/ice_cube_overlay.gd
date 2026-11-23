class_name IceCubeOverlay
extends Node2D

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
	var half: Vector2 = Vector2(21.0, 23.0) * tile_scale
	var rect := Rect2(-half, half * 2.0)
	var shimmer: float = 0.85 + 0.15 * sin(_elapsed * 9.0)

	# 半透明粉彩冰晶方块罩住角色精灵前方
	draw_rect(rect, Color(0.56, 0.88, 1.0, 0.38 * shimmer), true)
	draw_rect(rect, Color(0.86, 0.97, 1.0, 0.92), false, 2.6 * tile_scale)
	# 左上高光折面
	var hl: PackedVector2Array = PackedVector2Array([
		Vector2(-half.x + 3.0, -half.y + 3.0),
		Vector2(half.x * 0.2, -half.y + 3.0),
		Vector2(-half.x + 3.0, half.y * 0.15),
	])
	draw_colored_polygon(hl, Color(1.0, 1.0, 1.0, 0.55))
	# 冰棱斜裂纹与星点
	draw_line(Vector2(-half.x * 0.4, half.y * 0.5), Vector2(half.x * 0.45, -half.y * 0.25), Color(0.95, 0.99, 1.0, 0.75), 1.6)
	draw_circle(Vector2(half.x * 0.52, -half.y * 0.45), 3.0 * tile_scale * shimmer, Color(1.0, 1.0, 1.0, 0.92))
