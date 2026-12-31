extends RefCounted

# Immutable meshes are shared. Every mount owns its transforms and visibility.
const C = preload("res://scripts/weapons/geometry/weapon_components.gd")
const P = preload("res://scripts/weapons/geometry/rifle_profiles.gd")
static var _meshes := {}

static func get_mesh(key: StringName) -> ArrayMesh:
	if not _meshes.has(key):
		var m := C.new()
		match key:
			&"Round":
				P.tube(m, C.SCARLET_PLATE, 0, -32, 23, 9.2)
				P.tube(m, C.GOLD, 0, 23, 31, 9.5)
				P.tube(m, C.GOLD, 0, 31, 33, 10.3)
				P.tube(m, C.SEAL, 0, 33, 33.4, 3.6)
				P.tube(m, C.EDGE, 0, 33.4, 33.6, 2.7)
			&"Chamber":
				P.tube(m, C.IRON, 0, -1, 0, 11.8)
				P.tube(m, C.SEAL, 0, 0, .35, 10)
			&"FeedPort":
				m._prism(Vector3.ZERO, Vector3(.010,.034,.091), C.IRON)
				m._prism(Vector3(-.005,0,0), Vector3(.002,.025,.078), C.SEAL)
				for z in [-.042,.042]:
					P.disc(m, C.EDGE, 0, z*1000, -6, -5, 1.6)
			&"PowerCell":
				m._prism(Vector3.ZERO, Vector3(.026,.046,.104), C.ANODIZED)
				m._prism(Vector3(-.013,0,0), Vector3(.004,.037,.096), C.IRON)
				m._prism(Vector3(-.015,0,0), Vector3(.002,.006,.068), C.GLOW)
				for z in [-.043,.043]:
					m._prism(Vector3(-.013,0,z), Vector3(.009,.044,.009), C.BLACK)
				for i in 5:
					P.disc(m, C.GOLD, 0, -32 + i*16, 12, 17, 4)
		_meshes[key] = m.commit_mesh()
	return _meshes[key]

static func mount(root: Node3D, part: StringName, material: Material, mesh_key := &"Round") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = get_mesh(mesh_key)
	node.material_override = material
	node.visible = false
	root.add_child(node)
	return node
