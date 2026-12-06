class_name Player
extends CharacterBody3D

signal attacked

@export var move_speed: float = 6.0
@export var sprint_multiplier: float = 1.6
@export var acceleration: float = 12.0
@export var jump_velocity: float = 5.5

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _mesh: Node3D = $MeshPivot


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	var target_speed := move_speed
	if Input.is_action_pressed("dash") and direction != Vector3.ZERO:
		target_speed *= sprint_multiplier

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var target := direction * target_speed
	horizontal = horizontal.lerp(target, acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	if direction != Vector3.ZERO:
		var target_angle := atan2(direction.x, direction.z)
		_mesh.rotation.y = lerp_angle(_mesh.rotation.y, target_angle, 10.0 * delta)

	move_and_slide()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("attack"):
		attacked.emit()
