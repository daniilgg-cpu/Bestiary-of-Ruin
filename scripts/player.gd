class_name Player
extends CharacterBody3D

signal health_changed(current: int, max: int)

const SWORD_GRIP_POS := Vector3(0.35, 0.0, 0.0)
const SWORD_BASE_ROT_X := -75.455
const SWORD_SPAWN_DIST := 0.6
const SWORD_LAUNCH_DIST := 2.0
const SWORD_LAUNCH_FRAC := 0.25
const SWORD_SPIN_TILT := -0.08
const SWORD_SPIN_TURNS := 5.0
const SWORD_SPIN_TIME := 0.8
const AIMED_FLIGHT_DIST := 4.5
const AIMED_FLIGHT_TIME := 0.28
const AIMED_HIT_RADIUS := 0.9
const SWORD_THROW_ROLLS := 2.0
const AIM_ARM_LENGTH := 0.6
const HIP_ARM_LENGTH := 4.5

@export var max_health: int = 100
@export var move_speed: float = 6.0
@export var sprint_multiplier: float = 1.6
@export var acceleration: float = 12.0
@export var jump_velocity: float = 5.5
@export var attack_damage: int = 1
@export var aimed_damage: int = 3
@export var aim_move_multiplier: float = 0.5
@export var spin_reach: float = 1.4
@export var attack_cooldown: float = 1.2
@export var mouse_sensitivity: float = 0.003

var health: int
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _attack_timer: float = 0.0
var _attacking := false
var _aiming := false
var _spin_origin: Vector3
var _spin_center: Vector3

@onready var _mesh: Node3D = $MeshPivot
@onready var _body_mesh: MeshInstance3D = $MeshPivot/MeshInstance3D
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _sword_pivot: Node3D = $MeshPivot/SwordPivot
@onready var _sword: Node3D = $MeshPivot/SwordPivot/Sword

var _sword_base_scale: Vector3


func _ready() -> void:
	add_to_group("player")
	health = max_health
	var sword_base: Node3D = $MeshPivot/SwordPivot/Sword
	sword_base.rotation = Vector3(deg_to_rad(SWORD_BASE_ROT_X), 0.0, 0.0)
	var mesh_child := sword_base.find_child("*", true, false) as Node3D
	var mesh_offset := Vector3.ZERO
	if mesh_child != null:
		mesh_offset = sword_base.scale * mesh_child.position
	sword_base.position = SWORD_GRIP_POS \
		- Basis(Vector3.RIGHT, deg_to_rad(SWORD_BASE_ROT_X)) * mesh_offset
	_spring_arm.add_excluded_object(get_rid())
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
	elif event.is_action_pressed("aim"):
		_aiming = true
	elif event.is_action_released("aim"):
		_aiming = false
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
	if _aiming:
		target_speed *= aim_move_multiplier
	elif Input.is_action_pressed("dash") and direction != Vector3.ZERO:
		target_speed *= sprint_multiplier

	if _aiming:
		_body_mesh.visible = false
		var cam_fwd := -_camera_pivot.global_transform.basis.z
		cam_fwd.y = 0.0
		if cam_fwd.length() > 0.01:
			_mesh.rotation.y = atan2(cam_fwd.x, cam_fwd.z)
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, AIM_ARM_LENGTH, 8.0 * delta)
	else:
		_body_mesh.visible = true
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, HIP_ARM_LENGTH, 8.0 * delta)

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	horizontal = horizontal.lerp(direction * target_speed, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	if direction != Vector3.ZERO and not _attacking and not _aiming:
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
	if forward.length() < 0.01:
		forward = _mesh.global_transform.basis.z
		forward.y = 0.0
	_mesh.rotation.y = atan2(forward.x, forward.z)
	forward = forward.normalized()

	_sword.visible = true

	if _aiming:
		_launch_sword(forward)
	else:
		_whirlwind_attack(forward)


func _whirlwind_attack(forward: Vector3) -> void:
	_spin_origin = global_position + forward * SWORD_SPAWN_DIST + Vector3(0.0, 1.0, 0.0)
	_spin_center = _spin_origin + forward * SWORD_LAUNCH_DIST
	_sword.scale = _sword_base_scale * 0.05

	var tween := create_tween()
	tween.tween_method(_spin_pose, 0.0, 1.0, SWORD_SPIN_TIME)
	tween.parallel().tween_property(_sword, "scale", _sword_base_scale, 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sword, "scale", _sword_base_scale * 0.02, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_sword.visible = false
		_attacking = false
	)

	var damage_tween := create_tween()
	damage_tween.tween_interval(SWORD_SPIN_TIME * 0.5)
	damage_tween.tween_callback(_deal_spin_damage)


func _launch_sword(forward: Vector3) -> void:
	_spin_origin = global_position + forward * 0.5 + Vector3(0.0, 1.1, 0.0)
	_spin_center = _spin_origin + forward * AIMED_FLIGHT_DIST
	_sword.scale = _sword_base_scale

	var tween := create_tween()
	tween.tween_method(_aimed_pose, 0.0, 1.0, AIMED_FLIGHT_TIME)
	tween.tween_property(_sword, "scale", _sword_base_scale * 0.02, 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_sword.visible = false
		_attacking = false
	)

	var damage_tween := create_tween()
	damage_tween.tween_interval(AIMED_FLIGHT_TIME * 0.4)
	damage_tween.tween_callback(_deal_aimed_damage)


func _aimed_pose(t: float) -> void:
	var dir := (_spin_center - _spin_origin).normalized()
	var theta: float = atan2(dir.x, dir.z) + PI
	var rho: float = t * TAU * SWORD_THROW_ROLLS
	var basis := Basis(Vector3.UP, theta) * Basis(Vector3(0, 0, 1), rho)
	var line_point: Vector3 = _spin_origin.lerp(_spin_center, t)
	_sword_pivot.global_transform = Transform3D(basis, line_point - basis * SWORD_GRIP_POS)


func _deal_aimed_damage() -> void:
	var dir := (_spin_center - _spin_origin).normalized()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - _spin_origin
		to.y = 0.0
		var along := to.dot(dir)
		if along < -0.5 or along > AIMED_FLIGHT_DIST:
			continue
		if (to - dir * along).length() > AIMED_HIT_RADIUS:
			continue
		if enemy.has_method("take_damage"):
			enemy.take_damage(aimed_damage)


func _spin_pose(t: float) -> void:
	var pos := _spin_center
	if t < SWORD_LAUNCH_FRAC:
		pos = _spin_origin.lerp(_spin_center, t / SWORD_LAUNCH_FRAC)
	_sword_pivot.global_position = pos
	_sword_pivot.global_rotation = Vector3(0.0, t * TAU * SWORD_SPIN_TURNS, SWORD_SPIN_TILT)


func _deal_spin_damage() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - _spin_center
		to.y = 0.0
		if to.length() <= spin_reach and enemy.has_method("take_damage"):
			enemy.take_damage(attack_damage)


func is_aiming() -> bool:
	return _aiming


func attack_cooldown_fraction() -> float:
	return _attack_timer / attack_cooldown


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	if health == 0:
		get_tree().reload_current_scene()
