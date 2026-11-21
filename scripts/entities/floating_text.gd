class_name FloatingText
extends Node2D

const BOLD_FONT: Font = preload("res://assets/fonts/SourceHanSansSC-Bold.otf")
const LIFETIME_SECONDS: float = 0.85
const FLOAT_DISTANCE_PX: float = 34.0

var _elapsed: float = 0.0
var _label: Label = null


func setup(text: String, color: Color, world_position: Vector2) -> void:
	z_index = 25
	global_position = world_position + Vector2(0.0, -24.0)

	_label = Label.new()
	_label.text = text
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", BOLD_FONT)
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_color", color)
	_label.add_theme_color_override("font_outline_color", Color(0.09, 0.16, 0.12, 0.92))
	_label.add_theme_constant_override("outline_size", 5)
	_label.custom_minimum_size = Vector2(120.0, 28.0)
	_label.position = Vector2(-60.0, -14.0)
	add_child(_label)

	scale = Vector2(0.65, 0.65)
	var pop_tween: Tween = create_tween()
	pop_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	pop_tween.tween_property(self, "scale", Vector2.ONE, 0.16)


func _process(delta: float) -> void:
	_elapsed += delta
	var progress: float = clampf(_elapsed / LIFETIME_SECONDS, 0.0, 1.0)
	global_position.y -= (FLOAT_DISTANCE_PX / LIFETIME_SECONDS) * delta * (1.15 - 0.5 * progress)
	if progress > 0.55:
		modulate.a = clampf(1.0 - (progress - 0.55) / 0.45, 0.0, 1.0)
	if _elapsed >= LIFETIME_SECONDS:
		queue_free()
