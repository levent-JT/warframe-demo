extends RefCounted

var _rng := RandomNumberGenerator.new()

const Feedback = preload("res://scripts/player/combat_feedback.gd")
const Surface = CombatVfxPool.Surface
var world: WorldBuilder
var hud: TacticalHud
var audio: TacticalAudio
var _player: PlayerController
var _impact_frame := -1

func bind_world(arena: WorldBuilder) -> void:
	world = arena
	_impact_frame = -1

func connect_player(player: PlayerController, display: TacticalHud, sound: TacticalAudio) -> void:
	_player = player
	hud = display
	audio = sound
	player.combat_sys.ballistics.discharge_started.connect(_begin_discharge)
	player.combat_feedback.connect(_hitmarker)
	player.victim_hit.connect(_victim)
	player.shot_fired.connect(_shot)
	player.wall_hop_fx.connect(_wall_hop)
	player.bullet_jump_fx.connect(_jump)
	player.double_jump_fx.connect(_double_jump)
	player.roll_fx.connect(_roll)
	player.slide_fx.connect(_slide)
	player.mantle_fx.connect(_mantle)
	player.slam_shockwave_fx.connect(_slam)
	player.slam_preview_updated.connect(_preview)
	player.melee_slash_fx.connect(_melee_slash)
	player.wall_attack_fx.connect(_wall_attack)

func _begin_discharge() -> void:
	if world: world.begin_discharge()

func _hitmarker(kind: int) -> void:
	hud.trigger_hitmarker(kind >= Feedback.Kind.KILL,kind == Feedback.Kind.HEADSHOT or kind == Feedback.Kind.HEADSHOT_KILL,kind == Feedback.Kind.HEAVY)

func _victim(_target: TargetBot,kind: int,point: Vector3) -> void:
	if world and kind>=Feedback.Kind.KILL:
		world.spawn_sparks(point,Vector3.UP,12 if kind==Feedback.Kind.HEADSHOT_KILL else 6,Color.GOLD,Surface.METAL)

func _shot(a: Vector3,b: Vector3,n: Vector3,hit_world: bool,surf: String) -> void:
	if not world: return
	var tint := Color(1.0, 1.0, 1.0, 0.0)
	if _player != null and WeaponSpecs.has_skin_fx_color(_player.selected_gun, "tracer_color"):
		var tc := WeaponSpecs.get_skin_fx_color(_player.selected_gun, "tracer_color", Color.WHITE)
		tint = Color(tc.r, tc.g, tc.b, 1.0)
	world.spawn_tracer(a, b, tint)
	if hit_world:
		world.spawn_bullet_hole(b,n,surf)
		var metal := surf=="metal"
		var frame := Engine.get_process_frames()
		if _impact_frame!=frame:
			_impact_frame = frame
			if metal:
				audio.play_at("impact_metal",b,-10.5,_rng.randf_range(0.86,1.14))
			else:
				audio.play_at("impact_concrete",b,-11.5,_rng.randf_range(0.88,1.12))
		if world.accept_impact(b,n):
			world.spawn_sparks(b,n,9 if metal else 6,Color.WHITE,Surface.METAL if metal else Surface.CONCRETE)
	elif surf=="armor" and world.accept_impact(b,n):
		world.spawn_sparks(b,n,10,Color.WHITE,Surface.ARMOR)

func _wall_hop(point: Vector3,n: Vector3) -> void:
	if world: world.spawn_sparks(point,n,8,Color.ORANGE,Surface.ARMOR)

func _jump(point: Vector3,dir: Vector3) -> void:
	if world: world.spawn_bullet_jump_ring(point,dir)

func _double_jump(point: Vector3) -> void:
	if world: world.spawn_double_jump_ring(point)

func _roll(point: Vector3,dir: Vector3,kind: String) -> void:
	if world: world.spawn_roll_ring(point,dir,kind)

func _slide(point: Vector3,dir: Vector3) -> void:
	if world: world.spawn_slide_burst(point,dir)

func _mantle(point: Vector3,n: Vector3) -> void:
	if world: world.spawn_mantle_dust(point,n)

func _slam(point: Vector3) -> void:
	if world: world.spawn_slam_shockwave(point)

func _preview(visible: bool,point: Vector3) -> void:
	if world: world.set_slam_preview(visible,point)

func _melee_slash(pos: Vector3, basis: Basis, kind: String, color: Color, slash_scale: float = 1.0, slash_alpha: float = 0.92) -> void:
	if world: world.spawn_melee_slash(pos, basis, kind, color, slash_scale, slash_alpha)

func _wall_attack(pos: Vector3, dir: Vector3) -> void:
	if world: world.spawn_wall_attack_burst(pos, dir)
