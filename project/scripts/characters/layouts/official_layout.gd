extends RefCounted

# Data-driven official Honkai: Star Rail & Genshin Impact character rigs:
# Exact official PMX 15-joint rest pivots + 4-strand XPBD back hair + 16x4 periodic PBD Panel skirt/coat.

const PROFILES := {
	"firefly": {
		"scale": 1.00,
		"core": [Vector3(0, 0.9718, 0.0289), Vector3(0, 1.1158, 0.0353), Vector3(0, 1.4021, -0.0077)],
		"limb": [
			Vector3(0.0701, 0.9718, 0.0289), Vector3(0.0709, 0.5528, 0.0088), Vector3(0.0706, 0.1185, -0.0316),
			Vector3(0.1004, 1.3181, -0.0100), Vector3(0.2870, 1.1812, -0.0182), Vector3(0.4471, 1.0620, -0.0144),
		],
		"panel_top": 1.080, "panel_bottom": 0.780, "panel_z": 0.029, "r_top": 0.128, "r_bot": 0.220,
		"hair_in": [
			Vector3(0.050, 1.472, -0.069), Vector3(0.056, 1.405, -0.080), Vector3(0.064, 1.337, -0.107),
			Vector3(0.062, 1.270, -0.138), Vector3(0.053, 1.203, -0.142), Vector3(0.050, 1.135, -0.151),
		],
		"hair_out": [
			Vector3(0.101, 1.472, -0.054), Vector3(0.124, 1.405, -0.065), Vector3(0.182, 1.337, -0.092),
			Vector3(0.186, 1.270, -0.123), Vector3(0.149, 1.203, -0.127), Vector3(0.128, 1.135, -0.136),
		],
		"bang": [Vector3(0.080, 1.460, 0.060), Vector3(0.088, 1.300, 0.068)],
		"head_focus": 1.54,
	},
	"kafka": {
		"scale": 0.99,
		"core": [Vector3(0, 1.0155, 0.0053), Vector3(0, 1.1635, 0.0110), Vector3(0, 1.4569, -0.0217)],
		"limb": [
			Vector3(0.0685, 1.0155, 0.0053), Vector3(0.0796, 0.5855, -0.0139), Vector3(0.0931, 0.1337, -0.0341),
			Vector3(0.1005, 1.3856, -0.0298), Vector3(0.2871, 1.2480, -0.0341), Vector3(0.4723, 1.1111, -0.0267),
		],
		"panel_top": 1.130, "panel_bottom": 0.760, "panel_z": 0.005, "r_top": 0.145, "r_bot": 0.285,
		"hair_in": [
			Vector3(0.035, 1.548, -0.125), Vector3(0.035, 1.490, -0.115), Vector3(0.038, 1.430, -0.135),
			Vector3(0.040, 1.370, -0.165), Vector3(0.042, 1.310, -0.185), Vector3(0.044, 1.250, -0.192),
		],
		"hair_out": [
			Vector3(0.109, 1.548, -0.110), Vector3(0.095, 1.490, -0.100), Vector3(0.092, 1.430, -0.120),
			Vector3(0.088, 1.370, -0.150), Vector3(0.082, 1.310, -0.170), Vector3(0.080, 1.250, -0.177),
		],
		"bang": [Vector3(0.078, 1.520, 0.055), Vector3(0.085, 1.360, 0.062)],
		"head_focus": 1.57,
	},
	"acheron": {
		"scale": 0.96,
		"core": [Vector3(0, 1.0396, 0.0051), Vector3(0, 1.1750, 0.0119), Vector3(0, 1.4933, -0.0221)],
		"limb": [
			Vector3(0.0702, 1.0396, 0.0051), Vector3(0.0827, 0.5984, -0.0015), Vector3(0.0959, 0.1360, -0.0512),
			Vector3(0.1025, 1.4203, -0.0306), Vector3(0.2869, 1.2633, -0.0348), Vector3(0.4644, 1.1119, -0.0275),
		],
		"panel_top": 1.120, "panel_bottom": 0.440, "panel_z": 0.005, "r_top": 0.126, "r_bot": 0.285,
		"hair_in": [
			Vector3(0.052, 1.523, -0.051), Vector3(0.053, 1.410, -0.084), Vector3(0.064, 1.297, -0.139),
			Vector3(0.074, 1.184, -0.198), Vector3(0.080, 1.071, -0.229), Vector3(0.075, 0.958, -0.238),
		],
		"hair_out": [
			Vector3(0.087, 1.523, -0.036), Vector3(0.108, 1.410, -0.069), Vector3(0.124, 1.297, -0.124),
			Vector3(0.167, 1.184, -0.183), Vector3(0.196, 1.071, -0.214), Vector3(0.206, 0.958, -0.223),
		],
		"bang": [Vector3(0.082, 1.550, 0.055), Vector3(0.090, 1.380, 0.065)],
		"head_focus": 1.56,
	},
	"furina": {
		"scale": 1.05,
		"core": [Vector3(0, 0.8901, 0.0384), Vector3(0, 1.0375, 0.0542), Vector3(0, 1.3034, 0.0058)],
		"limb": [
			Vector3(0.0758, 0.8901, 0.0384), Vector3(0.0512, 0.4972, 0.0232), Vector3(0.0246, 0.0873, -0.0110),
			Vector3(0.1025, 1.2178, -0.0051), Vector3(0.2684, 1.0868, -0.0095), Vector3(0.4096, 0.9751, -0.0013),
		],
		"panel_top": 1.020, "panel_bottom": 0.480, "panel_z": 0.038, "r_top": 0.145, "r_bot": 0.340,
		"hair_in": [
			Vector3(0.030, 1.285, -0.100), Vector3(0.036, 1.196, -0.133), Vector3(0.059, 1.106, -0.216),
			Vector3(0.087, 1.017, -0.306), Vector3(0.075, 0.928, -0.388), Vector3(0.070, 0.839, -0.410),
		],
		"hair_out": [
			Vector3(0.089, 1.285, -0.085), Vector3(0.104, 1.196, -0.118), Vector3(0.150, 1.106, -0.201),
			Vector3(0.153, 1.017, -0.291), Vector3(0.135, 0.928, -0.373), Vector3(0.121, 0.839, -0.395),
		],
		"bang": [Vector3(0.088, 1.380, 0.060), Vector3(0.094, 1.240, 0.068)],
		"head_focus": 1.52,
	},
	"raiden": {
		"scale": 0.99,
		"core": [Vector3(0, 0.9944, 0.0363), Vector3(0, 1.1709, 0.0644), Vector3(0, 1.4610, 0.0215)],
		"limb": [
			Vector3(0.0852, 0.9944, 0.0363), Vector3(0.0738, 0.5811, 0.0463), Vector3(0.0602, 0.1504, -0.0094),
			Vector3(0.1145, 1.3657, 0.0005), Vector3(0.2900, 1.2281, -0.0096), Vector3(0.4515, 1.1047, -0.0026),
		],
		"panel_top": 1.110, "panel_bottom": 0.420, "panel_z": 0.036, "r_top": 0.132, "r_bot": 0.295,
		"hair_in": [
			Vector3(0.038, 1.527, -0.063), Vector3(0.029, 1.335, -0.087), Vector3(0.026, 1.142, -0.230),
			Vector3(0.026, 0.950, -0.459), Vector3(0.026, 0.758, -0.507), Vector3(0.026, 0.565, -0.552),
		],
		"hair_out": [
			Vector3(0.125, 1.527, -0.048), Vector3(0.116, 1.335, -0.072), Vector3(0.068, 1.142, -0.215),
			Vector3(0.065, 0.950, -0.444), Vector3(0.065, 0.758, -0.492), Vector3(0.065, 0.565, -0.537),
		],
		"bang": [Vector3(0.088, 1.540, 0.078), Vector3(0.095, 1.390, 0.086)],
		"head_focus": 1.56,
	},
	"hutao": {
		"scale": 1.07,
		"core": [Vector3(0, 0.8596, 0.0377), Vector3(0, 1.0046, 0.0533), Vector3(0, 1.2713, 0.0057)],
		"limb": [
			Vector3(0.0746, 0.8596, 0.0377), Vector3(0.0582, 0.4723, 0.0323), Vector3(0.0402, 0.0695, -0.0108),
			Vector3(0.1009, 1.1820, -0.0050), Vector3(0.2629, 1.0516, -0.0093), Vector3(0.4009, 0.9406, -0.0012),
		],
		"panel_top": 0.940, "panel_bottom": 0.360, "panel_z": 0.038, "r_top": 0.138, "r_bot": 0.310,
		"hair_in": [
			Vector3(0.095, 1.357, -0.029), Vector3(0.101, 1.206, -0.074), Vector3(0.159, 1.055, -0.202),
			Vector3(0.181, 0.904, -0.217), Vector3(0.173, 0.753, -0.198), Vector3(0.179, 0.603, -0.196),
		],
		"hair_out": [
			Vector3(0.137, 1.357, -0.014), Vector3(0.175, 1.206, -0.059), Vector3(0.263, 1.055, -0.187),
			Vector3(0.278, 0.904, -0.202), Vector3(0.279, 0.753, -0.183), Vector3(0.277, 0.603, -0.181),
		],
		"bang": [Vector3(0.080, 1.340, 0.058), Vector3(0.086, 1.210, 0.064)],
		"head_focus": 1.50,
	},
}

static func has_profile(id: String) -> bool:
	return PROFILES.has(id)

static func get_profile(id: String) -> Dictionary:
	return PROFILES[id]

static func populate(layout, id: String) -> void:
	var p: Dictionary = PROFILES[id]
	var hair_in: Array = p.hair_in
	var hair_out: Array = p.hair_out
	# 4 layered XPBD back hair strands (HairL0/L1, HairR0/R1) with legacy Tail0/Tail1 GLB bindings
	layout._chain("HairL0", layout.HAIR, 2, -1.0, hair_in, ["Tail0_0","Tail0_1","Tail0_2","Tail0_3","Tail0_4","Tail0_5"], 0.94)
	layout._chain("HairL1", layout.HAIR, 2, -1.0, hair_out, [], 1.14)
	layout._chain("HairR0", layout.HAIR, 2, 1.0, hair_in, ["Tail1_0","Tail1_1","Tail1_2","Tail1_3","Tail1_4","Tail1_5"], 0.94)
	layout._chain("HairR1", layout.HAIR, 2, 1.0, hair_out, [], 1.14)
	var hip_y: float = (p.core[0] as Vector3).y
	var hip_z: float = p.panel_z
	for i in 2:
		var s := i * 2.0 - 1.0
		var k := str(i)
		layout._chain("Bang" + k, layout.FRINGE, 2, s, p.bang, ["Bang" + k + "_0", "Bang" + k + "_1"])
		layout._chain("Front" + k, layout.HEM, 0, s, [
			Vector3(0.082, hip_y + 0.03, hip_z + 0.095), Vector3(0.105, hip_y - 0.11, hip_z + 0.135)
		], ["Front" + k + "_0", "Front" + k + "_1"])
		layout._chain("Back" + k, layout.HEM, 0, s, [
			Vector3(0.092, hip_y + 0.03, hip_z - 0.095), Vector3(0.120, hip_y - 0.11, hip_z - 0.140)
		], ["Back" + k + "_0", "Back" + k + "_1"])
	# 16x4 periodic PBD Panel skirt / waist drape calibrated to exact character geometry
	layout.panel_top = p.panel_top
	layout.panel_bottom = p.panel_bottom
	layout.panel_center_z = hip_z
	layout.grid = layout.names.size()
	var r_top: float = p.r_top
	var r_bot: float = p.r_bot
	for j in layout.ROWS:
		var f: float = j / (layout.ROWS - 1.0)
		var y := lerpf(layout.panel_top, layout.panel_bottom, f)
		var flare := pow(f, 0.85)
		for i in layout.COLUMNS:
			var a: float = i * TAU / layout.COLUMNS
			var r := lerpf(r_top, r_bot, flare)
			layout.names.append("Panel_%02d_%d" % [i, j])
			layout.pivots.append(Vector3(r * sin(a), y, hip_z + r * cos(a)))
