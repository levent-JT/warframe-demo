extends Node3D

# Local, camera-space viewmodel. Each arm uses six independent skin matrices,
# so weapon animation cannot perturb the gameplay skeleton or the shot ray.
const Layout = preload("res://scripts/characters/avatar_layout.gd")
const ArmMesh = preload("res://scripts/characters/first_person_arm_mesh.gd")
const Characters = preload("res://scripts/characters/character_skins.gd")
const Roster = preload("res://scripts/characters/roster.gd")
var _layout: Layout
var _rig: Skeleton3D
var _model: MeshInstance3D
var _id := ""
var _detail := false
var _character_id := "default"
var _scale := 1.0

func setup(id: String, detail: bool, character_id: String = "default") -> bool:
	if id == _id and detail == _detail and character_id == _character_id and _layout != null:
		return true
	if not Roster.NAMES.has(id):
		return false
	var layout := Layout.new(id)
	var character := Characters.get_skin(id, character_id)
	var mesh := ArmMesh.get_arms(id, detail, layout, character)
	if not mesh:
		return false
	if not _rig:
		_rig = Skeleton3D.new()
		add_child(_rig)
		var skin := Skin.new()
		for i in ArmMesh.STRIDE * 2:
			_rig.add_bone("Arm%d" % i)
			skin.add_bind(i, Transform3D.IDENTITY)
		_model = MeshInstance3D.new()
		_model.layers = 2
		_model.skin = skin
		_model.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
		_rig.add_child(_model)
		_model.skeleton = NodePath("..")
	_layout = layout
	_model.mesh = mesh
	_character_id = character.id
	_id = id
	_detail = detail
	# Normalize the wrist-to-knuckle distance against a common grip. The
	# silhouette and individual finger proportions remain those of the costume.
	_scale = 0.073 / layout.pivots[8].distance_to(layout.pivots[-8])
	return true

# Wrist transforms are local to this node, fingers along -Z, thumb toward +Y.
func pose(left: Transform3D, right: Transform3D, trigger: float, relax_left: float, index_fit := Vector2.ZERO) -> void:
	if not _layout:
		return
	var release := clampf(relax_left, 0.0, 1.0)
	var pressure := clampf(trigger, 0.0, 1.0)
	_arm(0, left, lerpf(1.0, 0.12, release), 0.86)
	_arm(1, right, 0.99, lerpf(0.32, 0.57, pressure) + index_fit.y, index_fit.x)

func _arm(side: int, wrist: Transform3D, curl: float, index: float, lift := 0.0) -> void:
	var bone := side * ArmMesh.STRIDE
	var hand := 8 + side * 6
	var pivot := _layout.pivots[hand]
	var axis := wrist.basis.orthonormalized()
	var rest := _layout.rest_axis[hand]
	var basis := (axis * rest).scaled(Vector3.ONE * _scale)
	var palm := Transform3D(basis, wrist.origin - basis * pivot)
	_rig.set_bone_pose(bone + 1, palm)
	# Swing around the wrist to the virtual elbow below the screen, carrying
	# the wrist twist through to the sleeve without separating the seam.
	var sign_x := side * 2.0 - 1.0
	var elbow := Vector3(sign_x * 0.29, -0.58, -0.05)
	var back := (basis * (_layout.pivots[hand - 1] - pivot)).normalized()
	var swing := Quaternion(back, wrist.origin.direction_to(elbow))
	var forearm := Basis(swing) * basis
	_rig.set_bone_pose(bone, Transform3D(forearm, wrist.origin - forearm * pivot))
	for digit in 2:
		var parent := palm
		for joint in 2:
			var offset := digit * 2 + joint
			var pin := _layout.pivots[_layout.names.size() - 8 + side * 4 + offset]
			var angle := (1.08 + 0.97 * joint) * curl * sign_x
			if digit == 1:
				angle *= index
			var bend := Basis(Vector3.UP, angle)
			if digit == 1 and lift != 0.0:
				bend = Basis(Vector3.RIGHT, lift) * bend
			var flex := (axis * bend * rest).scaled(Vector3.ONE * _scale)
			parent = Transform3D(flex, parent * pin - flex * pin)
			_rig.set_bone_pose(bone + 2 + offset, parent)
