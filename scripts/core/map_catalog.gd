class_name MapCatalog
extends RefCounted

const MAPS: Dictionary = {
	&"garden_arena": {
		"path": "res://data/maps/garden_arena.txt",
		"display_name": "花园竞技场",
		"english_name": "Garden Arena",
		"floor_set": "grass",
		"tile_theme": "garden",
		"floor_tint": Color.WHITE,
		"description": "石柱间布满木箱，中央十字路贯穿草坪。",
		"accent_color": Color(0.63, 0.78, 0.43),
	},
	&"rose_corridor": {
		"path": "res://data/maps/rose_corridor.txt",
		"display_name": "蔷薇回廊",
		"english_name": "Rose Corridor",
		"floor_set": "stone",
		"tile_theme": "rose",
		"floor_tint": Color(1.0, 0.90, 0.93),
		"description": "穿过拱门横跨回廊，趁滑门开启时抢进中庭。",
		"accent_color": Color(0.93, 0.70, 0.74),
	},
	&"terraced_nursery": {
		"path": "res://data/maps/terraced_nursery.txt",
		"display_name": "阶梯花圃",
		"english_name": "Terraced Nursery",
		"floor_set": "stone",
		"tile_theme": "nursery",
		"floor_tint": Color(0.90, 0.95, 1.0),
		"description": "把 Token 放在传送带，借带尾的加速板撤离。",
		"accent_color": Color(0.64, 0.80, 0.87),
	},
	&"starleaf_plaza": {
		"path": "res://data/maps/starleaf_plaza.txt",
		"display_name": "星叶广场",
		"english_name": "Starleaf Plaza",
		"floor_set": "grass",
		"tile_theme": "starleaf",
		"floor_tint": Color(0.92, 1.0, 0.88),
		"description": "推石块挡住爆炸，再从两翼的加速板绕后。",
		"accent_color": Color(0.86, 0.79, 0.52),
	},
}


static func get_map_info(map_id: StringName) -> Dictionary:
	return MAPS.get(map_id, {})


static func is_valid_map_id(map_id: StringName) -> bool:
	return MAPS.has(map_id)