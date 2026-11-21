extends Node
signal crate_destroyed(cell: Vector2i)
signal explosion_resolved(cells: Array[Vector2i])
signal floating_text_requested(world_position: Vector2, text: String, color: Color)