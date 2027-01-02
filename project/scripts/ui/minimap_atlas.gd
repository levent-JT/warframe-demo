extends RefCounted

# Offline projections of the stage collision geometry. City uses the eight
# architectural chunks plus the fountain surfaces and solid gate bridge.
# X points right, Z down. Bounds are the outer texel edges in metres.
const Maps = preload("res://scripts/world/circuit_maps.gd")
const SOURCES := {
	"range": "res://assets/world/minimap_range.res",
	"mondstadt": "res://assets/world/minimap_city.res",
}
static var _maps := {}

static func get_map(map_id: int) -> Dictionary:
	var theme: String = Maps.get_spec(map_id).theme
	if not SOURCES.has(theme): return {}
	if not _maps.has(theme):
		var image := load(SOURCES[theme]) as Image
		if not image or image.is_empty(): return {}
		var bounds: Rect2 = image.get_meta("world_rect")
		image.generate_mipmaps()
		_maps[theme] = {"texture": ImageTexture.create_from_image(image), "bounds": bounds}
	return _maps[theme]
