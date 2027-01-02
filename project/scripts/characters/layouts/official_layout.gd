extends RefCounted

# Data-driven bespoke official Honkai: Star Rail & Genshin Impact character rigs:
# Exact official PMX 15-joint rest pivots + per-character decoupled cloth & hair topologies
# (multi-strand XPBD hair / unified central braid, 16x4 periodic PBD Panel skirts,
# independent open 2D XPBD twin swallowtails & Kafka's 5x5 draped shoulder coat).

const PROFILES := {
	"firefly": {
		"scale": 1.00,
		"core": [Vector3(0, 0.9718, 0.0289), Vector3(0, 1.1158, 0.0353), Vector3(0, 1.4021, -0.0077)],
		"limb": [
			Vector3(0.0701, 0.9718, 0.0289), Vector3(0.0709, 0.5528, 0.0088), Vector3(0.0706, 0.1185, -0.0316),
			Vector3(0.1004, 1.3181, -0.0100), Vector3(0.2870, 1.1812, -0.0182), Vector3(0.4471, 1.0620, -0.0144),
		],
		"panel_top": 1.090, "panel_bottom": 0.740, "panel_z": 0.029, "r_top": 0.152, "r_bot": 0.278,
		"hair_in": [
			Vector3(0.048, 1.475, -0.068), Vector3(0.054, 1.405, -0.082), Vector3(0.062, 1.335, -0.108),
			Vector3(0.060, 1.265, -0.138), Vector3(0.052, 1.195, -0.155), Vector3(0.048, 1.125, -0.175),
		],
		"hair_out": [
			Vector3(0.098, 1.475, -0.052), Vector3(0.124, 1.405, -0.066), Vector3(0.176, 1.335, -0.094),
			Vector3(0.184, 1.265, -0.124), Vector3(0.156, 1.195, -0.140), Vector3(0.135, 1.125, -0.160),
		],
		"bang": [Vector3(0.078, 1.462, 0.058), Vector3(0.086, 1.295, 0.066)],
		# Twin open 2x5 butterfly-wing back coat tails (pinned to Chest above pleated skirt!)
		"tail_base": 1,
		"tail_l": [
			Vector3(0.052, 1.080, -0.132), Vector3(0.162, 1.080, -0.128),
			Vector3(0.074, 0.990, -0.172), Vector3(0.220, 0.990, -0.184),
			Vector3(0.100, 0.900, -0.222), Vector3(0.280, 0.900, -0.248),
			Vector3(0.130, 0.810, -0.280), Vector3(0.328, 0.810, -0.315),
			Vector3(0.168, 0.715, -0.340), Vector3(0.358, 0.715, -0.380),
		],
		"head_focus": 1.54,
	},
	"kafka": {
		"scale": 0.99,
		"core": [Vector3(0, 1.0155, 0.0053), Vector3(0, 1.1635, 0.0110), Vector3(0, 1.4569, -0.0217)],
		"limb": [
			Vector3(0.0685, 1.0155, 0.0053), Vector3(0.0796, 0.5855, -0.0139), Vector3(0.0931, 0.1337, -0.0341),
			Vector3(0.1005, 1.3856, -0.0298), Vector3(0.2871, 1.2480, -0.0341), Vector3(0.4723, 1.1111, -0.0267),
		],
		"has_panel": false, "panel_top": 1.050, "panel_bottom": 0.840, "panel_z": 0.005,
		"hair_in": [
			Vector3(0.028, 1.565, -0.122), Vector3(0.028, 1.518, -0.138), Vector3(0.030, 1.470, -0.158),
			Vector3(0.032, 1.422, -0.178), Vector3(0.034, 1.374, -0.196), Vector3(0.036, 1.326, -0.212),
		],
		"hair_out": [
			Vector3(0.095, 1.565, -0.104), Vector3(0.088, 1.518, -0.120), Vector3(0.082, 1.470, -0.140),
			Vector3(0.076, 1.422, -0.160), Vector3(0.070, 1.374, -0.178), Vector3(0.065, 1.326, -0.194),
		],
		"bang": [Vector3(0.056, 1.545, 0.058), Vector3(0.062, 1.355, 0.082)],
		# Sleeve centres in mesh space. The relaxed pose rotates each under
		# the shoulder, independent of the five columns across the back.
		"loose_sleeve": [
			Vector3(0.143, 1.386, -0.038), Vector3(0.213, 1.298, -0.069), Vector3(0.263, 1.217, -0.103),
			Vector3(0.309, 1.136, -0.134), Vector3(0.374, 1.048, -0.171), Vector3(0.446, 0.966, -0.208),
			Vector3(0.483, 0.880, -0.247),
		],
		# Keep both linings on the same 5x5 grid, excluding the loose sleeves.
		"cloak_5x5": [
			Vector3(-0.155, 1.415, -0.045), Vector3(-0.080, 1.420, -0.072), Vector3(0.000, 1.425, -0.085), Vector3(0.080, 1.420, -0.072), Vector3(0.155, 1.415, -0.045),
			Vector3(-0.156, 1.260, -0.064), Vector3(-0.078, 1.260, -0.103), Vector3(0.000, 1.260, -0.122), Vector3(0.078, 1.260, -0.103), Vector3(0.156, 1.260, -0.064),
			Vector3(-0.174, 1.100, -0.066), Vector3(-0.087, 1.100, -0.135), Vector3(0.000, 1.100, -0.167), Vector3(0.087, 1.100, -0.135), Vector3(0.174, 1.100, -0.066),
			Vector3(-0.208, 0.940, -0.078), Vector3(-0.104, 0.940, -0.190), Vector3(0.000, 0.940, -0.215), Vector3(0.104, 0.940, -0.190), Vector3(0.208, 0.940, -0.078),
			Vector3(-0.246, 0.770, -0.074), Vector3(-0.123, 0.770, -0.219), Vector3(0.000, 0.770, -0.253), Vector3(0.123, 0.770, -0.219), Vector3(0.246, 0.770, -0.074),
		],
		"head_focus": 1.57,
	},
	"acheron": {
		"scale": 0.96,
		"core": [Vector3(0, 1.0396, 0.0051), Vector3(0, 1.1750, 0.0119), Vector3(0, 1.4933, -0.0221)],
		"limb": [
			Vector3(0.0702, 1.0396, 0.0051), Vector3(0.0827, 0.5984, -0.0015), Vector3(0.0959, 0.1360, -0.0512),
			Vector3(0.1025, 1.4203, -0.0306), Vector3(0.2869, 1.2633, -0.0348), Vector3(0.4644, 1.1119, -0.0275),
		],
		"panel_top": 1.155, "panel_bottom": 0.790, "panel_z": 0.005, "r_top": 0.160, "r_bot": 0.288,
		"hair_in": [
			Vector3(0.050, 1.535, -0.052), Vector3(0.054, 1.415, -0.086), Vector3(0.064, 1.295, -0.142),
			Vector3(0.074, 1.175, -0.200), Vector3(0.078, 1.055, -0.232), Vector3(0.074, 0.935, -0.252),
		],
		"hair_out": [
			Vector3(0.088, 1.535, -0.036), Vector3(0.110, 1.415, -0.070), Vector3(0.130, 1.295, -0.126),
			Vector3(0.172, 1.175, -0.184), Vector3(0.202, 1.055, -0.216), Vector3(0.212, 0.935, -0.236),
		],
		"bang": [Vector3(0.086, 1.545, 0.052), Vector3(0.094, 1.290, 0.062)],
		"sleeve_pin": 7,
		"cuff": [Vector3(0.224, 1.148, -0.118), Vector3(0.430, 1.130, -0.118)],
		"sleeve_tip": [Vector3(0.153, 0.837, -0.563), Vector3(0.350, 0.793, -0.563)],
		# Twin open 2x6 split rear coat-tails aligned cleanly to Panel hem cols 7 & 6
		"tail_base": 0,
		"tail_l": [
			Vector3(0.055, 0.785, -0.220), Vector3(0.238, 0.785, -0.070),
			Vector3(0.042, 0.680, -0.240), Vector3(0.265, 0.680, -0.051),
			Vector3(0.038, 0.575, -0.265), Vector3(0.278, 0.575, -0.035),
			Vector3(0.038, 0.470, -0.303), Vector3(0.291, 0.470, -0.020),
			Vector3(0.034, 0.365, -0.340), Vector3(0.299, 0.365, -0.006),
			Vector3(0.030, 0.260, -0.370), Vector3(0.270, 0.260, 0.010),
		],
		"head_focus": 1.56,
	},
	"furina": {
		"scale": 1.05,
		"core": [Vector3(0, 0.8901, 0.0384), Vector3(0, 1.0375, 0.0542), Vector3(0, 1.3034, 0.0058)],
		"limb": [
			Vector3(0.0758, 0.8901, 0.0384), Vector3(0.0512, 0.4972, 0.0232), Vector3(0.0246, 0.0873, -0.0110),
			Vector3(0.1025, 1.2178, -0.0051), Vector3(0.2684, 1.0868, -0.0095), Vector3(0.4096, 0.9751, -0.0013),
		],
		"panel_top": 0.975, "panel_bottom": 0.640, "panel_z": 0.038, "r_top": 0.148, "r_bot": 0.270,
		"hair_in": [
			Vector3(0.030, 1.325, -0.082), Vector3(0.042, 1.225, -0.125), Vector3(0.058, 1.125, -0.205),
			Vector3(0.074, 1.025, -0.295), Vector3(0.068, 0.925, -0.375), Vector3(0.058, 0.835, -0.415),
		],
		"hair_out": [
			Vector3(0.072, 1.325, -0.068), Vector3(0.102, 1.225, -0.110), Vector3(0.148, 1.125, -0.190),
			Vector3(0.178, 1.025, -0.280), Vector3(0.172, 0.925, -0.360), Vector3(0.128, 0.835, -0.400),
		],
		"bang": [Vector3(0.082, 1.390, 0.058), Vector3(0.086, 1.290, 0.065)],
		# Twin open 2x6 Fontaine swallowtail coat-trains aligned cleanly to Panel hem cols 7 & 6
		"tail_base": 0,
		"tail_l": [
			Vector3(0.105, 0.640, -0.210), Vector3(0.195, 0.640, -0.175),
			Vector3(0.108, 0.558, -0.255), Vector3(0.230, 0.558, -0.255),
			Vector3(0.112, 0.476, -0.300), Vector3(0.268, 0.476, -0.325),
			Vector3(0.116, 0.394, -0.345), Vector3(0.305, 0.394, -0.388),
			Vector3(0.120, 0.312, -0.390), Vector3(0.335, 0.312, -0.442),
			Vector3(0.125, 0.235, -0.430), Vector3(0.352, 0.235, -0.492),
		],
		"head_focus": 1.52,
	},
	"raiden": {
		"scale": 0.99,
		"core": [Vector3(0, 0.9944, 0.0363), Vector3(0, 1.1709, 0.0644), Vector3(0, 1.4610, 0.0215)],
		"limb": [
			Vector3(0.0852, 0.9944, 0.0363), Vector3(0.0738, 0.5811, 0.0463), Vector3(0.0602, 0.1504, -0.0094),
			Vector3(0.1145, 1.3657, 0.0005), Vector3(0.2900, 1.2281, -0.0096), Vector3(0.4515, 1.1047, -0.0026),
		],
		"panel_top": 1.095, "panel_bottom": 0.745, "panel_z": 0.036, "r_top": 0.156, "r_bot": 0.282,
		# Iconic unified 7-link thick braided ponytail (zero center-split!) + side framing locks
		"braid": [
			Vector3(0.000, 1.480, -0.082), Vector3(0.000, 1.320, -0.125), Vector3(0.000, 1.160, -0.222),
			Vector3(0.000, 1.000, -0.335), Vector3(0.000, 0.840, -0.475), Vector3(0.000, 0.680, -0.555),
			Vector3(0.000, 0.545, -0.608),
		],
		"side_hair": [
			Vector3(0.092, 1.500, 0.075), Vector3(0.098, 1.385, 0.108),
			Vector3(0.095, 1.275, 0.135), Vector3(0.085, 1.165, 0.162),
		],
		"bang": [Vector3(0.082, 1.540, 0.078), Vector3(0.088, 1.400, 0.092)],
		"sleeve_pin": 13,
		"cuff": [Vector3(-0.388, 1.100, -0.125), Vector3(-0.199, 1.117, -0.125)],
		"sleeve_tip": [Vector3(-0.163, 0.854, -0.465), Vector3(-0.012, 0.862, -0.465)],
		# Twin open 2x6 split rear kimono tails aligned cleanly to Panel hem cols 7 & 6
		"tail_base": 0,
		"tail_l": [
			Vector3(0.110, 0.745, -0.222), Vector3(0.202, 0.745, -0.172),
			Vector3(0.120, 0.653, -0.220), Vector3(0.220, 0.653, -0.184),
			Vector3(0.132, 0.561, -0.218), Vector3(0.238, 0.561, -0.194),
			Vector3(0.145, 0.469, -0.215), Vector3(0.254, 0.469, -0.204),
			Vector3(0.158, 0.377, -0.210), Vector3(0.268, 0.377, -0.214),
			Vector3(0.172, 0.285, -0.204), Vector3(0.278, 0.285, -0.222),
		],
		"head_focus": 1.56,
	},
	"hutao": {
		"scale": 1.07,
		"core": [Vector3(0, 0.8596, 0.0377), Vector3(0, 1.0046, 0.0533), Vector3(0, 1.2713, 0.0057)],
		"limb": [
			Vector3(0.0746, 0.8596, 0.0377), Vector3(0.0582, 0.4723, 0.0323), Vector3(0.0402, 0.0695, -0.0108),
			Vector3(0.1009, 1.1820, -0.0050), Vector3(0.2629, 1.0516, -0.0093), Vector3(0.4009, 0.9406, -0.0012),
		],
		"panel_top": 0.945, "panel_bottom": 0.620, "panel_z": 0.038, "r_top": 0.145, "r_bot": 0.262,
		"hair_in": [
			Vector3(0.095, 1.375, -0.040), Vector3(0.108, 1.220, -0.088), Vector3(0.158, 1.065, -0.198),
			Vector3(0.180, 0.910, -0.216), Vector3(0.175, 0.755, -0.198), Vector3(0.178, 0.595, -0.196),
		],
		"hair_out": [
			Vector3(0.138, 1.375, -0.024), Vector3(0.178, 1.220, -0.072), Vector3(0.262, 1.065, -0.182),
			Vector3(0.280, 0.910, -0.200), Vector3(0.282, 0.755, -0.182), Vector3(0.278, 0.595, -0.180),
		],
		"bang": [Vector3(0.080, 1.355, 0.056), Vector3(0.086, 1.185, 0.064)],
		"hat_ribbon": [
			Vector3(0.095, 1.324, -0.123), Vector3(0.145, 1.264, -0.154),
			Vector3(0.194, 1.207, -0.196), Vector3(0.243, 1.164, -0.226),
		],
		# Twin open 2x6 crimson-lined funeral coat swallowtails aligned cleanly to Panel hem cols 7 & 6
		"tail_base": 0,
		"tail_l": [
			Vector3(0.102, 0.620, -0.204), Vector3(0.188, 0.620, -0.156),
			Vector3(0.118, 0.546, -0.205), Vector3(0.220, 0.546, -0.178),
			Vector3(0.135, 0.472, -0.205), Vector3(0.250, 0.472, -0.202),
			Vector3(0.154, 0.398, -0.202), Vector3(0.276, 0.398, -0.220),
			Vector3(0.172, 0.324, -0.198), Vector3(0.292, 0.324, -0.228),
			Vector3(0.190, 0.250, -0.194), Vector3(0.286, 0.250, -0.218),
		],
		"head_focus": 1.50,
	},
}

static func has_profile(id: String) -> bool:
	return PROFILES.has(id)

static func get_profile(id: String) -> Dictionary:
	return PROFILES[id]

static func populate(layout, id: String) -> void:
	var p: Dictionary = PROFILES[id]
	if p.has("braid"):
		# Raiden Shogun: unified 7-link braided ponytail + twin 4-link side hair locks
		layout._chain("Braid", layout.HAIR, 2, 0.0, p.braid, [], 0.96)
		layout._chain("SideHairL", layout.HAIR, 2, -1.0, p.side_hair, [], 1.08)
		layout._chain("SideHairR", layout.HAIR, 2, 1.0, p.side_hair, [], 1.08)
	else:
		# 4 layered XPBD back hair strands (HairL0/L1, HairR0/R1)
		var hair_in: Array = p.hair_in
		var hair_out: Array = p.hair_out
		layout._chain("HairL0", layout.HAIR, 2, -1.0, hair_in, ["Tail0_0","Tail0_1","Tail0_2","Tail0_3","Tail0_4","Tail0_5"], 0.94)
		layout._chain("HairL1", layout.HAIR, 2, -1.0, hair_out, [], 1.14)
		layout._chain("HairR0", layout.HAIR, 2, 1.0, hair_in, ["Tail1_0","Tail1_1","Tail1_2","Tail1_3","Tail1_4","Tail1_5"], 0.94)
		layout._chain("HairR1", layout.HAIR, 2, 1.0, hair_out, [], 1.14)
	var hip_y: float = (p.core[0] as Vector3).y
	var hip_z: float = p.panel_z
	var use_panel: bool = bool(p.get("has_panel", true))
	for i in 2:
		var s := i * 2.0 - 1.0
		var k := str(i)
		layout._chain("Bang" + k, layout.FRINGE, 2, s, p.bang, ["Bang" + k + "_0", "Bang" + k + "_1"])
		if use_panel:
			layout._chain("Front" + k, layout.HEM, 0, s, [
				Vector3(0.085, hip_y + 0.042, hip_z + 0.120), Vector3(0.106, hip_y - 0.062, hip_z + 0.162)
			], ["Front" + k + "_0", "Front" + k + "_1"])
			layout._chain("Back" + k, layout.HEM, 0, s, [
				Vector3(0.095, hip_y + 0.042, hip_z - 0.112), Vector3(0.122, hip_y - 0.066, hip_z - 0.160)
			], ["Back" + k + "_0", "Back" + k + "_1"])
	var hem_row := -1
	if use_panel:
		# 16x4 periodic PBD Panel skirt cage calibrated to Aha/Keqing leg-clearance envelope
		layout.panel_top = p.panel_top
		layout.panel_bottom = p.panel_bottom
		layout.panel_center_z = hip_z
		layout.grid = layout.names.size()
		var r_top: float = p.r_top
		var r_bot: float = p.r_bot
		for j in layout.ROWS:
			var f: float = j / (layout.ROWS - 1.0)
			var y := lerpf(layout.panel_top, layout.panel_bottom, f)
			for i in layout.COLUMNS:
				var a: float = i * TAU / layout.COLUMNS
				var rear := smoothstep(-0.15, -0.85, cos(a))
				var side_flare := absf(sin(a))
				var r := lerpf(r_top + (r_bot - r_top) * f + 0.022 * side_flare * f, (r_top + 0.014) + (r_bot - r_top - 0.008) * f, rear)
				layout.names.append("Panel_%02d_%d" % [i, j])
				layout.pivots.append(Vector3(r * sin(a), y, hip_z + r * cos(a)))
		hem_row = layout.grid + (layout.ROWS - 1) * layout.COLUMNS
	# Per-character open 2D XPBD garment sheets (strict -X -> +X column order for outward normals!)
	if p.has("tail_l"):
		var tail_l: Array = p.tail_l
		var rows: int = tail_l.size() / 2
		var tail_r: Array = []
		for r in rows:
			var p_in: Vector3 = tail_l[r * 2]
			var p_out: Vector3 = tail_l[r * 2 + 1]
			tail_r.append(Vector3(-p_out.x, p_out.y, p_out.z))
			tail_r.append(Vector3(-p_in.x, p_in.y, p_in.z))
		var tbase: int = int(p.get("tail_base", 0))
		var pins_l := [1, 1] if tbase == 1 else [hem_row + 7, hem_row + 6]
		var pins_r := [1, 1] if tbase == 1 else [hem_row + 10, hem_row + 9]
		layout._xpbd_sheet("TailCoatL", layout.MANTLE, tbase, pins_l, 2, rows, tail_l, 1.15)
		layout._xpbd_sheet("TailCoatR", layout.MANTLE, tbase, pins_r, 2, rows, tail_r, 1.15)
	if p.has("cloak_5x5"):
		layout._xpbd_sheet("Cloak", layout.MANTLE, 1, [1, 1, 1, 1, 1], 5, 5, p.cloak_5x5, 1.22)
	if p.has("loose_sleeve"):
		for side in [-1, 1]:
			var points := []
			for point in p.loose_sleeve:
				points.append(point * Vector3(-side, 1, 1))
			var slot := "CoatSleeveL" if side < 0 else "CoatSleeveR"
			layout._xpbd_strand(slot, layout.MANTLE, 1, 1, side, points, 0.90, deg_to_rad(22.0) * side)
	if p.has("cuff"):
		# The cuff follows the forearm. The free rows use the chest frame
		# for scale and orientation when the arm folds across the body.
		var sleeve := []
		for row in 6:
			for c in 2:
				sleeve.append(p.cuff[c].lerp(p.sleeve_tip[c], row / 5.0))
		layout._xpbd_sheet("Sleeve", layout.MANTLE, 1, [p.sleeve_pin, p.sleeve_pin], 2, 6, sleeve)
	if p.has("hat_ribbon"):
		for side in [-1, 1]:
			var points := []
			for point in p.hat_ribbon:
				points.append(point * Vector3(-side, 1, 1))
			var slot := "HatRibbonL" if side < 0 else "HatRibbonR"
			layout._xpbd_strand(slot, layout.SASH, 2, 2, side, points)
