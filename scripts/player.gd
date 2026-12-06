class_name Player
extends CharacterBody3D

signal health_changed(current: int, max: int)

const SWORD_REST_ROTATION := Vector3(0.45, 0.55, 0.2)
const SWORD_SWING_ROTATION := Vector3(-0.6, -1.1, 0.35)

@export var max_health: int = 5
@export var move_speed: float = 6.0
@export var sprint_multiplier: float = 1.6
@export var acceleration: float = 12.0
@export var jump_velocity: float = 5.5
@export var attack_damage: int = 1
@export var attack_cooldown: float = 0.7
@export var mouse_sensitivity: float = 0.003

var health: int
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _attack_timer: float = 0.0
var _attacking := false

@onready var _mesh: Node3D = $MeshPivot
@onready var _camera_pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _sword_pivot: Node3D = $SwordPivot


func _ready() -> void:
	add_to_group("player")
	health = max_health
	_sword_pivot.rotation = SWORD_REST_ROTATION
	$SwordPivot/Sword.rotation = Vector3(deg_to_rad(-90.0), 0.0, 0.0)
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
	var tween := create_tween()
	tween.tween_property(_sword_pivot, "rotation", SWORD_SWING_ROTATION, 0.18) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_deal_damage)
	tween.tween_property(_sword_pivot, "rotation", SWORD_REST_ROTATION, 0.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void: _attacking = false)


func _deal_damage() -> void:
	var shape := SphereShape3D.new()
	shape.radius = 1.3
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(
		Basis.IDENTITY,
		global_position + -_mesh.global_transform.basis.z * 1.2 + Vector3.UP * 0.9
	)
	query.exclude = [get_rid()]
	query.collide_with_areas = false

	var hits := get_world_3d().direct_space_state.intersect_shape(query, 8)
	for hit in hits:
		var collider: Object = hit.get("collider")
		if collider != null and collider.is_in_group("enemies") and collider.has_method("take_damage"):
			collider.take_damage(attack_damage)


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	if health == 0:
		get_tree().reload_current_scene()
