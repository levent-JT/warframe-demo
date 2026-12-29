extends RefCounted

# Bind pose in metres. The origin is the hip centre. Forward points along -Z.
const NAMES := [&"Pelvis", &"Thorax", &"Head",
	&"Thigh_L", &"Calf_L", &"Foot_L", &"UpperArm_L", &"Forearm_L", &"Hand_L",
	&"Thigh_R", &"Calf_R", &"Foot_R", &"UpperArm_R", &"Forearm_R", &"Hand_R"]
const PARENT := [-1, 0, 1, 0, 3, 4, 1, 6, 7, 0, 9, 10, 1, 12, 13]
const HIP := 0.094
const THIGH := 0.445
const CALF := 0.435
const ANKLE := 0.090
const SHOULDER := 0.207
const ARM := 0.315
const FOREARM := 0.284
const SPINE := 0.177
const CLAVICLE := 0.508
const SKULL := 0.690
const REST := [Vector3.ZERO, Vector3(0,SPINE,0), Vector3(0,SKULL,-0.018),
	Vector3(-HIP,0,0), Vector3(-HIP,-THIGH,0), Vector3(-HIP,-THIGH-CALF,0),
	Vector3(-SHOULDER,CLAVICLE,0), Vector3(-SHOULDER,CLAVICLE-ARM,0), Vector3(-SHOULDER,CLAVICLE-ARM-FOREARM,0),
	Vector3(HIP,0,0), Vector3(HIP,-THIGH,0), Vector3(HIP,-THIGH-CALF,0),
	Vector3(SHOULDER,CLAVICLE,0), Vector3(SHOULDER,CLAVICLE-ARM,0), Vector3(SHOULDER,CLAVICLE-ARM-FOREARM,0)]

static func bind(skeleton: Skeleton3D, suit: MeshInstance3D) -> void:
	var skin := Skin.new()
	for i in NAMES.size():
		skeleton.add_bone(NAMES[i])
		var parent: int = PARENT[i]
		var anchor: Vector3 = REST[i]
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
			anchor -= REST[parent]
		skeleton.set_bone_rest(i, Transform3D(Basis.IDENTITY,anchor))
		skin.add_bind(i, Transform3D(Basis.IDENTITY,-REST[i]))
	skeleton.reset_bone_poses()
	skeleton.add_child(suit)
	suit.skeleton = NodePath("..")
	suit.skin = skin
