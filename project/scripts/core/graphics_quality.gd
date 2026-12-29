extends RefCounted

# Two streamlined quality presets:
#   0 = 性能 (Performance): native 100% sharp res, FXAA only, 2048 2-split shadows,
#       no SSAO/SSIL/Glow, _play.res meshes — still uses full 2K VRAM-compressed PBR
#       arena textures with baked ORM AO so visual fidelity stays high at low GPU load.
#   1 = 满配 (Maxed / RTX 5080): 133% supersampling, 4x MSAA + FXAA, 8192 4-split
#       high-soft shadows (140m), High SSAO + Medium SSIL, crisp Bloom, _detail.res meshes.
const PERFORMANCE := 0
const MAXED := 1
const PRESET_NAMES := ["性能", "满配"]

static func clamp_level(level: int) -> int:
	return MAXED if level >= MAXED else PERFORMANCE

# Compatibility entry point for standalone scenes.
static func apply(lvl: int, vp: Viewport, svp: SubViewport, world: Node3D) -> void:
	apply_global(lvl)
	apply_viewport(lvl,vp,svp)
	apply_world(lvl,world)

static func apply_global(lvl: int) -> void:
	var maxed := clamp_level(lvl)==MAXED
	# Forward+ Directional Shadow Atlas (2048 Performance vs 8192 Maxed)
	RenderingServer.directional_shadow_atlas_set_size(8192 if maxed else 2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(
		RenderingServer.SHADOW_QUALITY_SOFT_HIGH if maxed else RenderingServer.SHADOW_QUALITY_SOFT_LOW
	)

	# Forward+ SSAO & SSIL (Maxed only; Performance relies on baked ORM texture AO)
	if maxed:
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_HIGH, false, 0.7, 2, 75.0, 240.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 45.0, 140.0)

static func apply_viewport(lvl: int, vp: Viewport, svp: SubViewport) -> void:
	var maxed := clamp_level(lvl)==MAXED
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = 1.33 if maxed else 1.0
	vp.msaa_3d = Viewport.MSAA_4X if maxed else Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA

	if svp:
		svp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		svp.scaling_3d_scale = vp.scaling_3d_scale
		svp.msaa_3d = Viewport.MSAA_4X if maxed else Viewport.MSAA_DISABLED

static func apply_world(lvl: int, world: Node3D) -> void:
	var maxed := clamp_level(lvl)==MAXED
	if world:
		var sun := world.get_node_or_null("StadiumSun") as DirectionalLight3D
		if sun:
			var large_world: bool = (world is WorldBuilder) and (world as WorldBuilder).arena != null and (world as WorldBuilder).arena.is_large_world
			sun.directional_shadow_mode = (
				DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if maxed
				else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			)
			sun.directional_shadow_blend_splits = true
			sun.directional_shadow_max_distance = (195.0 if large_world else 140.0) if maxed else (105.0 if large_world else 72.0)
			sun.shadow_blur = 1.25 if maxed else 1.00

		var we := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we and we.environment:
			var env := we.environment
			env.ssao_enabled = maxed
			env.ssao_intensity = 1.35
			env.ssil_enabled = maxed
			env.glow_enabled = maxed
