extends RefCounted

# Offline projections of the stage collision geometry. City uses the eight
# architectural chunks plus the fountain surfaces and solid gate bridge.
# X points right, Z down. Bounds are the outer texel edges in metres.
const Maps = preload("res://scripts/world/circuit_maps.gd")
const Deck = preload("res://scripts/world/maps/duel_layout.gd")
const SOURCES := {
	"range": "res://assets/world/minimap_range.res",
	"mondstadt": "res://assets/world/minimap_city.res",
}
static var _maps := {}

static func get_map(map_id: int) -> Dictionary:
	var theme: String = Maps.get_spec(map_id).theme
	if not _maps.has(theme):
		var image: Image
		if theme == "duel":
			image = _draw_deck()
		elif SOURCES.has(theme):
			image = load(SOURCES[theme]) as Image
		if not image or image.is_empty(): return {}
		var bounds: Rect2 = image.get_meta("world_rect")
		image.generate_mipmaps()
		_maps[theme] = {"texture": ImageTexture.create_from_image(image), "bounds": bounds}
	return _maps[theme]

# This flat deck needs no separate asset bake. Draw high and low cover
# with different values and keep a flat band of water beyond the rail.
static func _draw_deck() -> Image:
	const PIXELS := 8.0
	var bounds := Rect2(-Deck.HALF, Deck.HALF * 2.0).grow(4.0)
	var image := Image.create(int(bounds.size.x * PIXELS), int(bounds.size.y * PIXELS), false, Image.FORMAT_RGB8)
	image.fill(Color("0b2335"))
	image.set_meta("world_rect", bounds)
	for block in Deck.blocks():
		var rect := Deck.footprint(block)
		var box := Rect2i(Vector2i(((rect.position - bounds.position) * PIXELS).round()),
				Vector2i((rect.size * PIXELS).round()))
		match block.kind:
			"floor":
				image.fill_rect(box, Color("30485b"))
			"rim":
				image.fill_rect(box, Color("a7bac4"))
			_:
				var top := Color("8498a8") if block.size.y < 1.5 else Color("c7d9df")
				if block.kind in ["base", "wing"]:
					top = Color("65c9eb") if block.center.z > 0 else Color("ff9e70")
				image.fill_rect(box.grow(2), Color("102537"))
				image.fill_rect(box, top)
	return image
