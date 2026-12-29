extends RefCounted

# Pre-imported 2K VRAM-compressed (BC7/BC5) CC0 PBR arena texture sets (zero runtime CPU generation).
# Each PBR set returns [albedo_tex, normal_gl_tex, arm_tex] where ARM packs:
#   R = Ambient Occlusion, G = Roughness, B = Metallic. StandardMaterial3D can bind one ARM texture to multiple slots.

const _BASE := "res://assets/textures/arena/"

const CONCRETE_PANEL := [
	preload(_BASE + "concrete_panel_albedo.jpg"),
	preload(_BASE + "concrete_panel_nor_gl.jpg"),
	preload(_BASE + "concrete_panel_arm.jpg"),
]
const WHITE_PLASTER := [
	preload(_BASE + "white_plaster_albedo.jpg"),
	preload(_BASE + "white_plaster_nor_gl.jpg"),
	preload(_BASE + "white_plaster_arm.jpg"),
]
const PLAZA_FLOOR := [
	preload(_BASE + "plaza_floor_albedo.jpg"),
	preload(_BASE + "plaza_floor_nor_gl.jpg"),
	preload(_BASE + "plaza_floor_arm.jpg"),
]
const PLAZA_PAD := [
	preload(_BASE + "plaza_pad_albedo.jpg"),
	preload(_BASE + "plaza_pad_nor_gl.jpg"),
	preload(_BASE + "plaza_pad_arm.jpg"),
]
const TACTILE_RAMP := [
	preload(_BASE + "tactile_ramp_albedo.jpg"),
	preload(_BASE + "tactile_ramp_nor_gl.jpg"),
	preload(_BASE + "tactile_ramp_arm.jpg"),
]
const WALL_GRIP := [
	preload(_BASE + "wall_grip_albedo.jpg"),
	preload(_BASE + "wall_grip_nor_gl.jpg"),
	preload(_BASE + "wall_grip_arm.jpg"),
]
const METAL_PANEL := [
	preload(_BASE + "metal_panel_albedo.jpg"),
	preload(_BASE + "metal_panel_nor_gl.jpg"),
	preload(_BASE + "metal_panel_arm.jpg"),
]
const DARK_STEEL := [
	preload(_BASE + "dark_steel_albedo.jpg"),
	preload(_BASE + "metal_panel_nor_gl.jpg"),
	preload(_BASE + "metal_panel_arm.jpg"),
]
const GRATE_DECK := [
	preload(_BASE + "grate_deck_albedo.jpg"),
	preload(_BASE + "grate_deck_nor_gl.jpg"),
	preload(_BASE + "grate_deck_arm.jpg"),
]
const SKYLINE_LIGHT := [
	preload(_BASE + "skyline_facade_albedo.jpg"),
	preload(_BASE + "skyline_facade_nor_gl.jpg"),
	preload(_BASE + "skyline_facade_arm.jpg"),
]
const SKYLINE_DARK := [
	preload(_BASE + "skyline_dark_albedo.jpg"),
	preload(_BASE + "skyline_facade_nor_gl.jpg"),
	preload(_BASE + "skyline_facade_arm.jpg"),
]
const CHEVRON_PAIR := [
	preload(_BASE + "chevron_albedo.png"),
	preload(_BASE + "chevron_mask.png"),
]

static func chevron() -> Array:
	return CHEVRON_PAIR
