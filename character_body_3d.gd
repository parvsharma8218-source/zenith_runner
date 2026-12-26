extends CharacterBody3D

signal lane_changed(new_lane: int)
signal player_jumped
signal player_dashed
signal player_died

@export var lane_width := 2.2
@export var base_speed := 12.0
@export var max_speed := 26.0
@export var speed_ramp_per_sec := 0.25
@export var lane_lerp_speed := 16.0
@export var jump_velocity := 11.5
@export var gravity := 28.0
@export var coyote_time := 0.12
@export var jump_buffer_time := 0.14
@export var dash_distance := 4.5
@export var dash_duration := 0.16
@export var dash_cooldown := 0.65
@export var swipe_threshold := 48.0

var current_lane := 0 # -1 = left, 0 = center, 1 = right
var current_speed := 12.0
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _dash_timer := 0.0
var _dash_cooldown_timer := 0.0
var _touch_active := false
var _touch_start := Vector2.ZERO
var _is_dead := false

func _ready() -> void:
	current_speed = base_speed

func _unhandled_input(event: InputEvent) -> void:
	if _is_dead:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			_touch_active = true
			_touch_start = event.position
		elif _touch_active:
			var delta_pos: Vector2 = event.position - _touch_start
			_touch_active = false
			_handle_swipe(delta_pos)
	elif event is InputEventScreenDrag and _touch_active:
		var delta_pos: Vector2 = event.position - _touch_start
		if delta_pos.length() >= swipe_threshold:
			_touch_active = false
			_handle_swipe(delta_pos)

	if event.is_action_pressed("ui_left"):
		_change_lane(-1)
	elif event.is_action_pressed("ui_right"):
		_change_lane(1)
	elif event.is_action_pressed("ui_up"):
		_jump_buffer_timer = jump_buffer_time
	elif event.is_action_pressed("ui_accept"):
		_try_dash()

func _handle_swipe(delta_pos: Vector2) -> void:
	if abs(delta_pos.x) > abs(delta_pos.y):
		if abs(delta_pos.x) >= swipe_threshold:
			_change_lane(-1 if delta_pos.x < 0.0 else 1)
	else:
		if delta_pos.y <= -swipe_threshold:
			_jump_buffer_timer = jump_buffer_time
		elif delta_pos.y >= swipe_threshold:
			_try_dash()

func _change_lane(step: int) -> void:
	var next_lane := clampi(current_lane + step, -1, 1)
	if next_lane != current_lane:
		current_lane = next_lane
		lane_changed.emit(current_lane)

func _try_dash() -> void:
	if _dash_cooldown_timer > 0.0 or _dash_timer > 0.0:
		return
	_dash_timer = dash_duration
	_dash_cooldown_timer = dash_cooldown
	player_dashed.emit()

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	current_speed = minf(max_speed, current_speed + speed_ramp_per_sec * delta)

	if _dash_cooldown_timer > 0.0:
		_dash_cooldown_timer = maxf(0.0, _dash_cooldown_timer - delta)

	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	if _jump_buffer_timer > 0.0:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		player_jumped.emit()

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var forward_speed := current_speed
	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)
		forward_speed += dash_distance / dash_duration

	var target_x := float(current_lane) * lane_width
	velocity.x = (target_x - global_position.x) * lane_lerp_speed
	velocity.z = -forward_speed

	move_and_slide()

func kill() -> void:
	if _is_dead:
		return
	_is_dead = true
	velocity = Vector3.ZERO
	player_died.emit()
