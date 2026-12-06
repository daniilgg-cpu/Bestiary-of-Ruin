extends Node3D

@export var hover_height: float = 0.45
@export var bob_amplitude: float = 0.12
@export var bob_speed: float = 2.0
@export var rotate_speed: float = 1.2

var _time: float = 0.0


func _ready() -> void:
	_time = randf() * TAU


func _process(delta: float) -> void:
	_time += delta
	position.y = hover_height + sin(_time * bob_speed) * bob_amplitude
	rotate_y(rotate_speed * delta)
