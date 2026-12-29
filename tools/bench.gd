extends SceneTree

# A fixed 360° pan at spawn. Exclude startup and shader warmup from timings.
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	seed(10)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	var args := OS.get_cmdline_user_args()
	game.world.process_mode = Node.PROCESS_MODE_INHERIT
	game.hud.set_start_overlay(false)
	game.player.pitch = 0.0
	game.player.set_perspective("--first" not in args)
	var live := "--live" in args
	if live:
		if not game.session:
			push_error("--live requires a match map from 1 to 10")
			quit(1)
			return
		game.session.active = true
		game.player.mouse_captured = true
		game.player.position = Vector3(0,3.02,0)
		game.player.pitch = -0.18
		game.player.snap_camera()
		await create_timer(6.0).timeout
	var links := "--links" in args
	if links:
		game.player.config.reset_defaults()
		game.player.mouse_captured = true
		game.player.spawn_pos = Vector3(0,0.08,22)
		game.player.reset_position()
		await create_timer(0.5).timeout
	var samples := PackedFloat64Array()
	var calls := 0
	var actor_frames := 0
	var last := Time.get_ticks_usec()
	var last_launch := -2.0
	var launch_count := 0
	var stage := 0
	var frames := 0
	var started := last
	var was_alive := true
	while samples.size()<180 or ((links or live) and Time.get_ticks_usec()-started<8500000):
		if live and (not game.session.active or Time.get_ticks_usec()-started>30000000):
			push_error("Not enough frames playing the match")
			quit(1)
			return
		if links:
			var age := 0.000001*(Time.get_ticks_usec()-started)
			if age-last_launch>1.32:
				game.player.reset_position()
				game.player.pitch = 0.33
				last_launch = age
				stage = 0
			if age-last_launch>0.18 and stage==0:
				game.player.input_buf.crouch_tap_timer = 0.1
				game.player.input_buf.jump_buffer = 0.12
				stage = 1
			if age-last_launch>0.29 and stage==1 and game.player.locomotion=="BULLET_JUMP":
				if launch_count%2:
					game.player.input_buf.roll_buffer = 0.1
				else:
					game.player.input_buf.jump_buffer = 0.1
				launch_count += 1
				stage = 2
		else:
			game.player.yaw = TAU * float(frames % 120) / 120.0
		frames += 1
		await process_frame
		var now := Time.get_ticks_usec()
		# Respawn hides the player mesh and pauses the local controller.
		var alive: bool = not live or game.session.respawn<=0.0
		if frames>120 and alive and was_alive:
			if game.player.avatar.is_visible_in_tree(): actor_frames += 1
			samples.append((now - last) * 0.001)
			calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		was_alive = alive
		last = now
	if live:
		print("Live ",game.session.seconds," s ",game.session.scores," hp ",game.session.hp)
	if links:
		print("Air transitions ",launch_count)
	print("Measured ",game.player.avatar.hero," visible ",actor_frames," / ",samples.size())
	samples.sort()
	var total := 0.0
	for value in samples:
		total += value
	print("PAN   %s   scale=%.2f   FPS %.1f   frame ms p50=%.2f p95=%.2f p99=%.2f   calls=%.1f" % [
		root.size, root.scaling_3d_scale, samples.size() * 1000.0 / total,
		samples[int(samples.size()*0.5)], samples[int(samples.size()*0.95)], samples[int(samples.size()*0.99)], float(calls) / samples.size()])
	quit()
