extends RefCounted

# Same solid geometry for both the rendered city and the dedicated room.
const BOTH := [-1.0, 1.0]
const CHUNK_COUNT := 8
const CHUNK_DIR := "res://assets/world/mondstadt/chunks/"
static var _trimesh_cache: Dictionary = {}

static func build_server(root: Node3D) -> bool:
	for ci in CHUNK_COUNT:
		var mesh := load(CHUNK_DIR + "chunk_%d.res" % ci) as ArrayMesh
		if not mesh:
			return false
		add_district(root, mesh, ci)
	var boxes := MeshBatcher.new()
	boxes.col_root = root
	boxes.collision_only = true
	build_extras(boxes)
	return true

static func add_district(arch_root: Node3D, mesh: ArrayMesh, ci: int) -> void:
	var body := StaticBody3D.new()
	body.name = "CityCollider_%d" % ci
	body.collision_layer = 1
	body.collision_mask = 0
	body.set_meta("surface", "concrete")
	var cs := CollisionShape3D.new()
	var shape: Shape3D = _trimesh_cache.get(ci) as Shape3D
	if shape == null:
		shape = mesh.create_trimesh_shape()
		_trimesh_cache[ci] = shape
	cs.shape = shape
	body.add_child(cs)
	arch_root.add_child(body)

static func build_extras(b: MeshBatcher) -> void:
	# Solid shallow lakebed safety floor + distant perimeter bounds so players never fall into void
	b.add_box_collider(Vector3(0.0, -3.5, 0.0), Vector3(580.0, 1.4, 580.0))
	b.add_box_collider(Vector3(0.0, 65.0, -250.0), Vector3(560.0, 150.0, 4.0))
	b.add_box_collider(Vector3(0.0, 65.0, 245.0), Vector3(560.0, 150.0, 4.0))
	b.add_box_collider(Vector3(-250.0, 65.0, 0.0), Vector3(4.0, 150.0, 520.0))
	b.add_box_collider(Vector3(250.0, 65.0, 0.0), Vector3(4.0, 150.0, 520.0))

	# Iconic Mondstadt Stone Bridge extending seamlessly straight out of the Main Gate (X=0, Z=114..206)
	const BX := 0.0
	const Z0 := 114.5
	const LEN := 92.0
	const W := 9.4
	const ZC := Z0 + LEN * 0.5

	# Cobblestone bridge deck flush with Main Gate entry (top at Y = -0.02m) + stone arch underside
	b.add_box(Vector3(BX, -0.47, ZC), Vector3(W, 0.90, LEN), "plaza_pad", true, false)
	b.add_box(Vector3(BX, -1.25, ZC), Vector3(W + 0.5, 0.66, LEN), "concrete", false, false)

	# Left & right medieval stone bridge parapets + coping ledges
	for side: float in BOTH:
		var px := BX + side * (W * 0.5 - 0.35)
		b.add_box(Vector3(px, 0.50, ZC), Vector3(0.70, 1.04, LEN), "concrete", true, false)
		b.add_box(Vector3(px, 1.08, ZC), Vector3(0.86, 0.14, LEN), "coping", false, false)

	for i: int in 6:
		var pz := Z0 + 6.0 + float(i) * 16.0
		# Heavy stone pier submerged deep into Cider Lake
		b.add_chamfered_box(Vector3(BX, -2.6, pz), Vector3(W + 1.5, 4.4, 3.3), 0.18, "concrete", true, false)
		for side: float in BOTH:
			var px := BX + side * (W * 0.5 - 0.35)
			b.add_chamfered_box(Vector3(px, 0.93, pz), Vector3(1.12, 1.90, 1.12), 0.10, "white_panel", true, false)
			b.add_box(Vector3(px, 2.53, pz), Vector3(0.14, 1.35, 0.14), "dark_steel", false, false)
			b.add_box(Vector3(px, 3.28, pz), Vector3(0.42, 0.44, 0.42), "strip_gold", false, false)
			b.add_box(Vector3(px, 3.56, pz), Vector3(0.56, 0.14, 0.56), "dark_steel", false, false)

	# Bridgehead arrival plaza on the Cider Lake south shore
	b.add_box(Vector3(BX, -0.47, Z0 + LEN + 8.0), Vector3(18.0, 0.90, 16.0), "plaza_pad", true, false)
