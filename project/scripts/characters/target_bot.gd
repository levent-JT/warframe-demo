class_name TargetBot
extends Node3D

# High-Resolution Genshin Impact Anime Character Combat Target (Keqing 刻晴 / Nahida 纳西妲).
# Thin combat entity orchestrator delegating to modular character subsystems:
# - CharacterRegistry: data-driven character definitions, palette & hitbox specs
# - CharacterVisualRig: model instantiation, Gen-2 daylight cel shaders, outlines & contact shadows
# - CharacterAnimator: Skeleton3D / vertex-shader posing, contrapposto, gaze, stride, flinch & hitboxes
# - CharacterFx: zero-allocation elemental geometric elimination burst, CRIT micro-sparks & respawn shimmer
# - DamagePopupPool: sleek THE FINALS minimalist floating HP bar & pooled 3D damage popups

const RESPAWN_DURATION := 3.5

@export var max_hp: float = 100.0
@export var max_shield: float = 100.0
var hp: float = 100.0
var shield: float = 100.0
var shield_delay: float = 0.0
var alive: bool = true
var char_kind: String = "keqing"

var patrol_axis: Vector3 = Vector3.ZERO
var patrol_distance: float = 0.0
var patrol_speed: float = 0.0
var _patrol_phase: float = 0.0
var _origin_pos: Vector3 = Vector3.ZERO
var _respawn_timer: float = 0.0
var _respawn_fx_played: bool = false
var _body_y: float = 0.958

var _visual_rig: CharacterVisualRig
var _animator: CharacterAnimator
var _fx: CharacterFx
var _popups: DamagePopupPool
var _body_col: CollisionShape3D
var _head_col: CollisionShape3D
var _legs: Array[CollisionShape3D] = []

func setup(kind: String, char_scene: PackedScene, ui_font: Font = null, p_axis: Vector3 = Vector3.ZERO, p_dist: float = 0.0, p_speed: float = 0.0) -> void:
	char_kind = kind
	hp = max_hp
	shield = max_shield
	shield_delay = 0.0
	alive = true
	_origin_pos = position
	patrol_axis = p_axis.normalized() if p_axis.length_squared() > 0.001 else Vector3.ZERO
	patrol_distance = p_dist
	patrol_speed = p_speed
	_patrol_phase = randf() * TAU

	var spec := CharacterRegistry.get_spec(kind)
	_body_y = float(spec.get("body_y", 0.958))
	_build_hitboxes(spec)

	_visual_rig = CharacterVisualRig.new()
	add_child(_visual_rig)
	_visual_rig.build(spec, char_scene)

	_animator = CharacterAnimator.new()
	_animator.setup(self, _visual_rig, spec, _body_col, _head_col, _legs)

	_fx = CharacterFx.new()
	add_child(_fx)
	_fx.setup(spec)

	_popups = DamagePopupPool.new()
	add_child(_popups)
	_popups.setup(spec, ui_font)

func _build_hitboxes(spec: Dictionary) -> void:
	# Body & Leg Hitboxes (Collision Layer 2, meta: bot=self, is_head=false)
	var body_static := StaticBody3D.new()
	body_static.collision_layer = 2
	body_static.collision_mask = 0
	body_static.set_meta("bot", self)
	body_static.set_meta("is_head", false)

	_body_col = CollisionShape3D.new()
	var bcap := CapsuleShape3D.new()
	bcap.radius = float(spec.get("body_radius", 0.146))
	bcap.height = float(spec.get("body_height", 0.62))
	_body_col.shape = bcap
	_body_col.position = Vector3(0.0, _body_y, 0.0)
	body_static.add_child(_body_col)

	var leg_r := float(spec.get("leg_radius", 0.074))
	var leg_h := float(spec.get("leg_height", 0.812))
	var leg_x := float(spec.get("stance_spread", 0.09))
	for i: int in 2:
		var leg := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = leg_r
		capsule.height = leg_h
		leg.shape = capsule
		leg.position = Vector3(leg_x if i == 0 else -leg_x, leg_h * 0.5, 0.015)
		body_static.add_child(leg)
		_legs.append(leg)
	add_child(body_static)

	# Headshot Hitbox (Collision Layer 2, meta: bot=self, is_head=true)
	var head_static := StaticBody3D.new()
	head_static.collision_layer = 2
	head_static.collision_mask = 0
	head_static.set_meta("bot", self)
	head_static.set_meta("is_head", true)

	_head_col = CollisionShape3D.new()
	var hsph := SphereShape3D.new()
	hsph.radius = float(spec.get("head_radius", 0.124))
	_head_col.shape = hsph
	_head_col.position = Vector3(0.0, float(spec.get("head_y", 1.376)), float(spec.get("head_z", 0.018)))
	head_static.add_child(_head_col)
	add_child(head_static)

func get_aim_point() -> Vector3:
	var chest_y: float = _body_col.position.y if _body_col != null else _body_y
	return global_position + Vector3(0.0, chest_y, 0.0)

func take_damage(amount: float, hit_dir: Vector3, force: float = 5.0, is_crit: bool = false, hit_world_pos: Vector3 = Vector3.ZERO) -> bool:
	if not alive:
		return false
	shield_delay = ParkourConfig.SHIELD_REGEN_DELAY
	var remaining := amount
	if shield > 0.0:
		var absorbed := minf(shield, remaining)
		shield -= absorbed
		remaining -= absorbed
	if remaining > 0.0:
		hp = maxf(0.0, hp - remaining)
	_visual_rig.trigger_hit_flash(is_crit)
	_animator.apply_impulse(hit_dir, force, is_crit)
	_popups.set_hp_ratio((hp + shield) / maxf(1.0, max_hp + max_shield), is_crit)

	var pop_pos := (hit_world_pos - global_position) if hit_world_pos != Vector3.ZERO else Vector3(0.0, 1.45 if is_crit else 1.05, 0.0)
	_popups.spawn_popup(int(roundf(amount)), is_crit, pop_pos)

	if hp <= 0.0:
		alive = false
		_respawn_timer = RESPAWN_DURATION
		_respawn_fx_played = false
		_fx.play_elimination(Vector3(0.0, _body_y, 0.0))
		_popups.set_bar_visible(false)
		_set_collision_enabled(false)
		return true

	if is_crit:
		_fx.play_crit_sparks(pop_pos)
	return false

func _process(delta: float) -> void:
	if _popups:
		_popups.tick(delta)
	if _fx:
		_fx.tick(delta)
	if _visual_rig:
		_visual_rig.update_visual_fx(delta)

	if not alive:
		_respawn_timer = maxf(0.0, _respawn_timer - delta)
		if not _respawn_fx_played and _respawn_timer <= CharacterVisualRig.RESPAWN_RISE_TIME:
			_respawn_fx_played = true
			_fx.play_respawn()
		_visual_rig.apply_death_respawn(_respawn_timer, RESPAWN_DURATION)
		if _respawn_timer > 0.0:
			return
		_respawn()
	else:
		if shield_delay > 0.0:
			shield_delay = maxf(0.0, shield_delay - delta)
		elif shield < max_shield:
			shield = minf(max_shield, shield + ParkourConfig.SHIELD_REGEN_RATE * delta)
			if _popups:
				_popups.set_hp_ratio((hp + shield) / maxf(1.0, max_hp + max_shield), false)

	var travel := 0.0
	if patrol_distance > 0.1:
		_patrol_phase += patrol_speed / maxf(1.0, patrol_distance) * delta
		position = _origin_pos + patrol_axis * (sin(_patrol_phase) * patrol_distance)
		travel = cos(_patrol_phase)

	_animator.update(delta, travel, patrol_speed, get_viewport().get_camera_3d())

func _respawn() -> void:
	alive = true
	hp = max_hp
	shield = max_shield
	shield_delay = 0.0
	_animator.reset_state()
	_visual_rig.reset_visual_pose()
	_popups.reset_hp()
	_set_collision_enabled(true)

func _set_collision_enabled(enabled: bool) -> void:
	_body_col.disabled = not enabled
	_head_col.disabled = not enabled
	for leg: CollisionShape3D in _legs:
		leg.disabled = not enabled
