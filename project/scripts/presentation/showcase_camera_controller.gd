class_name ShowcaseCameraController
extends RefCounted

# Owns main-menu 3D character showcase framing, zoom smoothing, auto-spin,
# fitting stage presentation, and arena sun toggle (extracted from main.gd).

const Roster = preload("res://scripts/characters/roster.gd")
const SIDEBAR_WIDTH := 522.0

var fitting := preload("res://scripts/characters/fitting_stage.gd").new()
var _display_zoom := 0.0
var _cached_world: WorldBuilder
var _cached_sun: DirectionalLight3D

func attach_to(camera: Camera3D, quality: int) -> void:
	camera.add_child(fitting)
	fitting.position.z = -1.0
	fitting.apply_quality(quality)

func apply_quality(level: int) -> void:
	fitting.apply_quality(level)

func _resolve_sun(world: WorldBuilder) -> DirectionalLight3D:
	if world != _cached_world or not is_instance_valid(_cached_sun):
		_cached_world = world
		_cached_sun = world.get_node_or_null("StadiumSun") as DirectionalLight3D if world != null else null
	return _cached_sun

func sync_arena_sun(world: WorldBuilder) -> void:
	var sun := _resolve_sun(world)
	if sun:
		fitting.set_arena_sun_direction(sun.basis.z.normalized())
	_sync_sun_visibility(world, fitting.visible)

func deactivate(camera: Camera3D, avatar: Node3D, world: WorldBuilder) -> void:
	fitting.present(camera, avatar, false)
	_sync_sun_visibility(world, false)

func update(
	dt: float,
	first_deployment: bool,
	overlay_visible: bool,
	spinning: bool,
	studio_backdrop: bool,
	player: PlayerController,
	viewport_height: float,
	world: WorldBuilder
) -> void:
	player.avatar.preview = first_deployment and overlay_visible and player.cam_rig.third_person
	if player.avatar.preview:
		if spinning:
			player.avatar.display_angle += dt * 0.72
		var camera := player.camera
		var prof := Roster.showcase_profile(player.avatar.hero)
		_display_zoom = lerpf(_display_zoom, player.avatar.display_zoom, 1.0 - exp(-16.0 * dt))
		var depth: float = float(prof.depth)
		var focus: float = lerpf(float(prof.body_focus), float(prof.head_focus), _display_zoom)
		camera.fov = lerpf(43.5, 13.0, _display_zoom)
		var panel_ratio := SIDEBAR_WIDTH / maxf(1.0, viewport_height)
		var offset := depth * tan(deg_to_rad(camera.fov * 0.5)) * panel_ratio
		camera.global_position = player.global_position + Vector3(-offset, focus + depth * 0.052, depth)
		camera.rotation = Vector3(-0.052, 0.0, 0.0)
	var studio_active: bool = player.avatar.preview and studio_backdrop
	fitting.present(player.camera, player.avatar, studio_active)
	_sync_sun_visibility(world, fitting.visible)

func _sync_sun_visibility(world: WorldBuilder, studio_active: bool) -> void:
	var sun := _resolve_sun(world)
	if sun:
		sun.visible = not studio_active
