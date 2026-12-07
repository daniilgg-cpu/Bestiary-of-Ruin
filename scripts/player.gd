class_name Player
extends CharacterBody3D

signal health_changed(current: int, max: int)

const SWORD_REST_ROTATION := Vector3(0.55, -0.35, 0.0)
const SWORD_REST_POS := Vector3(-0.5, 1.05, 0.45)
const SWORD_WINDUP_POS := Vector3(-0.8, 1.5, 0.25)
const SWORD_SLASH_POS := Vector3(0.95, 0.7, 0.85)
const SWORD_SLASH_CTRL := Vector3(0.05, 1.25, 1.25)
const SWORD_RETURN_CTRL := Vector3(0.1, 0.7, 0.85)
const SWORD_WINDUP_YAW := -0.28
const SWORD_SLASH_YAW := 0.35
const SWORD_WINDUP_PITCH := -0.22
const SWORD_SLASH_PITCH := 0.25
const SWORD_WINDUP_ROLL := -1.1
const SWORD_SLASH_ROLL := -1.57

@export var max_health: int = 100
@export var move_speed: float = 6.0
@export var sprint_multiplier: float = 1.6
@export var acceleration: float = 12.0
@export var jump_velocity: float = 5.5
@export var attack_damage: int = 1
@export var attack_reach: float = 2.6
@export var attack_arc_deg: float = 85.0
@export var attack_cleave_radius: float = 1.3
@export var attack_cooldown: float = 0.7
@export var mouse_sensitivity: float = 0.003

var health: int
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _attack_timer: float = 0.0
var _attacking := false

@onready var _mesh: Node3D = $MeshPivot
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _sword_pivot: Node3D = $MeshPivot/SwordPivot
@onready var _sword: Node3D = $MeshPivot/SwordPivot/Sword

var _sword_base_scale: Vector3


func _ready() -> void:
	add_to_group("player")
	health = max_health
	_sword_pivot.rotation = SWORD_REST_ROTATION
	$MeshPivot/SwordPivot/Sword.rotation = Vector3(deg_to_rad(90.0), 0.0, 0.0)
	_sword_base_scale = _sword.scale
	_sword.visible = false
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_camera_pivot.rotate_y(-event.relative.x * mouse_sensitivity)
		_spring_arm.rotation.x = clampf(
			_spring_arm.rotation.x - event.relative.y * mouse_sensitivity,
			deg_to_rad(-65.0), deg_to_rad(20.0)
		)
	elif event.is_action_pressed("attack"):
		_try_attack()
	elif event.is_action_pressed("ui_cancel"):
		_toggle_mouse()


func _toggle_mouse() -> void:
	if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _physics_process(delta: float) -> void:
	_attack_timer = maxf(_attack_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_pivot.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.01 else Vector3.ZERO

	var target_speed := move_speed
	if Input.is_action_pressed("dash") and direction != Vector3.ZERO:
		target_speed *= sprint_multiplier

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.lerp(direction * target_speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	if direction != Vector3.ZERO and not _attacking:
		var target_angle := atan2(direction.x, direction.z)
		_mesh.rotation.y = lerp_angle(_mesh.rotation.y, target_angle, 10.0 * delta)

	move_and_slide()


func _try_attack() -> void:
	if _attacking or _attack_timer > 0.0:
		return
	_attacking = true
	_attack_timer = attack_cooldown

	var forward := -_camera_pivot.global_transform.basis.z
	forward.y = 0.0
	if forward.length() > 0.01:
		_mesh.rotation.y = atan2(forward.x, forward.z)

	_sword_pivot.rotation = SWORD_REST_ROTATION
	_sword_pivot.position = SWORD_REST_POS
	_sword.visible = true
	_sword.scale = _sword_base_scale * 0.05
	var tween := create_tween()
	tween.tween_property(_sword, "scale", _sword_base_scale, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sword_pivot, "position", SWORD_WINDUP_POS, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sword_pivot, "rotation:y", SWORD_REST_ROTATION.y + SWORD_WINDUP_YAW, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sword_pivot, "rotation:x", SWORD_REST_ROTATION.x + SWORD_WINDUP_PITCH, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sword_pivot, "rotation:z", SWORD_REST_ROTATION.z + SWORD_WINDUP_ROLL, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_deal_damage)
	tween.tween_method(_slash_pose, 0.0, 1.0, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_method(_return_pose, 0.0, 1.0, 0.32) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_sword, "scale", _sword_base_scale * 0.02, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_sword.visible = false
		_attacking = false
	)


func _bezier(a: Vector3, ctrl: Vector3, b: Vector3, t: float) -> Vector3:
	var inv := 1.0 - t
	return inv * inv * a + 2.0 * inv * t * ctrl + t * t * b


func _slash_pose(t: float) -> void:
	_sword_pivot.position = _bezier(SWORD_WINDUP_POS, SWORD_SLASH_CTRL, SWORD_SLASH_POS, t)
	_sword_pivot.rotation.y = SWORD_REST_ROTATION.y + lerpf(SWORD_WINDUP_YAW, SWORD_SLASH_YAW, t)
	_sword_pivot.rotation.x = SWORD_REST_ROTATION.x + lerpf(SWORD_WINDUP_PITCH, SWORD_SLASH_PITCH, t)
	_sword_pivot.rotation.z = SWORD_REST_ROTATION.z + lerpf(SWORD_WINDUP_ROLL, SWORD_SLASH_ROLL, t)


func _return_pose(t: float) -> void:
	_sword_pivot.position = _bezier(SWORD_SLASH_POS, SWORD_RETURN_CTRL, SWORD_REST_POS, t)
	_sword_pivot.rotation.y = SWORD_REST_ROTATION.y + lerpf(SWORD_SLASH_YAW, 0.0, t)
	_sword_pivot.rotation.x = SWORD_REST_ROTATION.x + lerpf(SWORD_SLASH_PITCH, 0.0, t)
	_sword_pivot.rotation.z = SWORD_REST_ROTATION.z + lerpf(SWORD_SLASH_ROLL, 0.0, t)


func _deal_damage() -> void:
	var forward := _mesh.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var max_angle := deg_to_rad(attack_arc_deg)

	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0.0
		var distance := to.length()
		if distance > attack_reach:
			continue
		if distance > attack_cleave_radius and forward.angle_to(to.normalized()) > max_angle:
			continue
		if enemy.has_method("take_damage"):
			enemy.take_damage(attack_damage)


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	if health == 0:
		get_tree().reload_current_scene()
