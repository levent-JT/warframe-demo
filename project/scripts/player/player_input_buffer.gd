class_name PlayerInputBuffer
extends RefCounted

# Input capture, crouch toggle/hold state, wish-direction math, input buffers & coyote timer.

const InputFrame = preload("res://scripts/player/player_input_frame.gd")
signal movement_edge(edge: int)
const EDGE_JUMP := 1
const EDGE_CROUCH := 2
const EDGE_ROLL := 3
var command: InputFrame
var config: ParkourConfig
var keybinds: KeybindManager

var crouch_toggled: bool = false
var coyote_timer: float = 0.0
var jump_buffer: float = 0.0
var _next_jump := false
var _jumps_before_crouch := 0
var roll_after_jump_pair := false
var crouch_tap_timer: float = 0.0
var crouch_edge_timer: float = 0.0
var roll_buffer: float = 0.0
var melee_buffer: float = 0.0

func setup(cfg: ParkourConfig, kb: KeybindManager) -> void:
	config = cfg
	keybinds = kb

func reset() -> void:
	crouch_toggled = false
	clear_pending_actions()

func clear_pending_actions() -> void:
	_next_jump = false
	_jumps_before_crouch = 0
	roll_after_jump_pair = false
	coyote_timer = 0.0
	jump_buffer = 0.0
	crouch_tap_timer = 0.0
	crouch_edge_timer = 0.0
	roll_buffer = 0.0
	melee_buffer = 0.0

func tick_buffers(dt: float) -> void:
	jump_buffer = maxf(0.0, jump_buffer - dt)
	if jump_buffer<=0:
		_next_jump = false
		_jumps_before_crouch = 0
		roll_after_jump_pair = false
	crouch_tap_timer = maxf(0.0, crouch_tap_timer - dt)
	crouch_edge_timer = maxf(0.0, crouch_edge_timer - dt)
	roll_buffer = maxf(0.0, roll_buffer - dt)
	melee_buffer = maxf(0.0, melee_buffer - dt)

func update_coyote(grounded: bool, dt: float) -> void:
	if grounded:
		coyote_timer = config.coyote_time
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)

func consume_jump() -> void:
	# Two physical presses can arrive before the first physics step on a slow frame.
	jump_buffer = config.input_buffer_time if _next_jump else 0.0
	_jumps_before_crouch = maxi(0, _jumps_before_crouch - 1) if _next_jump else 0
	_next_jump = false
	coyote_timer = 0.0

func consume_bullet_jump() -> void:
	consume_jump()
	crouch_tap_timer = 0.0
	crouch_edge_timer = 0.0

func consume_crouch_edge() -> void:
	crouch_edge_timer = 0.0

func _begin_crouch() -> void:
	# A later crouch must not retroactively turn pending jumps into bullet jumps.
	if jump_buffer > 0.0 and crouch_tap_timer <= 0.0:
		_jumps_before_crouch = 2 if _next_jump else 1
	crouch_tap_timer = config.crouch_jump_grace
	crouch_edge_timer = config.jump_to_bj_grace

func wants_bullet_jump(low_stance: bool) -> bool:
	return _jumps_before_crouch == 0 and (low_stance or crouch_tap_timer > 0.0)

func consume_wall_hop() -> void:
	consume_jump()

func consume_roll() -> void:
	roll_buffer = 0.0
	roll_after_jump_pair = false

func consume_melee() -> void:
	melee_buffer = 0.0

func push_edge(edge: int) -> void:
	if edge == EDGE_JUMP:
		_next_jump = jump_buffer>0.0
		jump_buffer = config.input_buffer_time
	elif edge == EDGE_CROUCH:
		_begin_crouch()
	elif edge == EDGE_ROLL:
		roll_after_jump_pair = _next_jump
		roll_buffer = 0.14
	movement_edge.emit(edge)

func handle_event(event: InputEvent, viewport: Viewport) -> String:
	if event is InputEventMouseMotion:
		return "mouse_motion"

	# Mouse wheel follows WeaponSpecs.GUN_ORDER.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			return "wheel_next" if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else "wheel_prev"

	# Handle discrete press events through Custom KeybindManager (keys AND mouse buttons!)
	var is_press := false
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.echo:
			return ""
		is_press = ke.pressed
		if viewport and (ke.physical_keycode == KEY_ALT or ke.physical_keycode == KEY_CTRL or ke.physical_keycode == KEY_SPACE):
			viewport.set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb2 := event as InputEventMouseButton
		is_press = mb2.pressed
	else:
		return ""

	if not is_press:
		return ""

	if keybinds.matches_event("jump", event):
		push_edge(EDGE_JUMP)
	elif keybinds.matches_event("fire", event):
		return "fire_tap"
	elif keybinds.matches_event("crouch_slide", event):
		push_edge(EDGE_CROUCH)
		crouch_toggled = false
	elif keybinds.matches_event("crouch_toggle", event):
		crouch_toggled = not crouch_toggled
		if crouch_toggled:
			push_edge(EDGE_CROUCH)
	elif keybinds.matches_event("roll", event):
		push_edge(EDGE_ROLL)
	elif keybinds.matches_event("melee", event):
		melee_buffer = 0.18
		return "melee"
	elif keybinds.matches_event("reload", event):
		return "reload"
	elif keybinds.matches_event("perspective", event):
		return "perspective"
	elif keybinds.matches_event("shoulder", event):
		return "shoulder"
	elif keybinds.matches_event("toggle_autosprint", event):
		config.auto_sprint = not config.auto_sprint
		return "autosprint"
	elif keybinds.matches_event("reset_pos", event):
		return "reset_pos"
	else:
		for slot in WeaponSpecs.GUN_ORDER.size():
			var action := "weapon_%d" % (slot+1)
			if keybinds.matches_event(action, event):
				return action

	return ""

func move_axes() -> Vector2:
	if command:
		return command.move_axes
	var f := 0.0
	var r := 0.0
	if keybinds.is_action_pressed("move_forward"):
		f += 1.0
	if keybinds.is_action_pressed("move_back"):
		f -= 1.0
	if keybinds.is_action_pressed("move_right"):
		r += 1.0
	if keybinds.is_action_pressed("move_left"):
		r -= 1.0
	return Vector2(r, f)

func get_wish_dir(h_forward: Vector3, h_right: Vector3) -> Vector3:
	var axes := move_axes()
	var d := h_forward * axes.y + h_right * axes.x
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.ZERO

func wants_crouch() -> bool:
	if command:
		return command.has_button(InputFrame.BTN_CROUCH)
	return keybinds.is_action_pressed("crouch_slide") or crouch_toggled

func wants_sprint() -> bool:
	if command:
		return command.has_button(InputFrame.BTN_SPRINT)
	return config.auto_sprint or keybinds.is_action_pressed("sprint")

func is_jump_held() -> bool:
	if command:
		return command.has_button(InputFrame.BTN_JUMP)
	return keybinds.is_action_pressed("jump")

func is_aim_held() -> bool:
	if command:
		return command.has_button(InputFrame.BTN_AIM)
	return keybinds.is_action_pressed("aim")

func is_fire_held() -> bool:
	if command:
		return command.has_button(InputFrame.BTN_FIRE)
	return keybinds.is_action_pressed("fire")
