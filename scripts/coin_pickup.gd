class_name CoinPickup
extends Node3D

@export var rest_height: float = 0.06
@export var bounce_damping: float = 0.35
@export var spin_speed: float = 7.0
@export var settle_tilt: float = 0.12

var _velocity := Vector3.ZERO
var _settled := false
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _model: Node3D = $Model


func _ready() -> void:
	var dir := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.RIGHT
	_velocity = Vector3(
		dir.x * randf_range(0.5, 1.2),
		randf_range(2.6, 3.4),
		dir.z * randf_range(0.5, 1.2)
	)
	_model.rotation.y = randf() * TAU


func _physics_process(delta: float) -> void:
	if _settled:
		return

	_velocity.y -= _gravity * delta
	position += _velocity * delta
	_model.rotation.y += spin_speed * delta

	if position.y <= rest_height and _velocity.y < 0.0:
		position.y = rest_height
		if absf(_velocity.y) < 0.9:
			_settle()
		else:
			_velocity.y = -_velocity.y * bounce_damping
			_velocity.x *= 0.5
			_velocity.z *= 0.5


func _settle() -> void:
	_settled = true
	_velocity = Vector3.ZERO
	position.y = rest_height
	rotation = Vector3(
		randf_range(-settle_tilt, settle_tilt),
		0.0,
		randf_range(-settle_tilt, settle_tilt)
	)
