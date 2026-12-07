class_name Player
extends CharacterBody3D

signal health_changed(current: int, max: int)

const SWORD_HOLD_POS := Vector3(0.15, 1.0, 0.5)
const SWORD_SPIN_PITCH := -0.1
const SWORD_SPIN_ROLL := -1.57
const SWORD_SPIN_TURNS := 1.0
const SWORD_SPIN_TIME := 0.45

@export var max_health: int = 100
@export var move_speed: float = 6.0
@export var sprint_multiplier: float = 1.6
@export var acceleration: float = 12.0
@export var jump_velocity: float = 5.5
@export var attack_damage: int = 1
@export var spin_reach: float = 2.2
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

	_sword_pivot.position = SWORD_HOLD_POS
	_sword_pivot.rotation = Vector3(SWORD_SPIN_PITCH, 0.0, SWORD_SPIN_ROLL)
	_sword.visible = true
	_sword.scale = _sword_base_scale * 0.05

	var tween := create_tween()
	tween.tween_property(_sword, "scale", _sword_base_scale, 0.15) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_method(_spin_pose, 0.0, 1.0, SWORD_SPIN_TIME) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(_sword, "scale", _sword_base_scale * 0.02, 0.15) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		_sword.visible = false
		_attacking = false
	)

	var damage_tween := create_tween()
	damage_tween.tween_interval(0.15 + SWORD_SPIN_TIME * 0.4)
	damage_tween.tween_callback(_deal_spin_damage)


func _spin_pose(t: float) -> void:
	_sword_pivot.position = SWORD_HOLD_POS
	_sword_pivot.rotation = Vector3(SWORD_SPIN_PITCH, t * TAU * SWORD_SPIN_TURNS, SWORD_SPIN_ROLL)


func _deal_spin_damage() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var to: Vector3 = enemy.global_position - global_position
		to.y = 0.0
		if to.length() <= spin_reach and enemy.has_method("take_damage"):
			enemy.take_damage(attack_damage)


func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	if health == 0:
		get_tree().reload_current_scene()
