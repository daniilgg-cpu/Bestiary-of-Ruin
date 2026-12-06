class_name Wolf
extends CharacterBody3D

const BOOK_SCENE := preload("res://scenes/book_pickup.tscn")
const COIN_SCENE := preload("res://scenes/coin_pickup.tscn")

@export var max_health: int = 3
@export var move_speed: float = 4.0
@export var aggro_range: float = 9.0
@export var attack_range: float = 2.4
@export var attack_damage: int = 12
@export var attack_cooldown: float = 1.4

var health: int
var _aggro := false
var _attack_timer: float = 0.0
var _bob_time: float = 0.0
var _base_pivot_y: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _mesh_pivot: Node3D = $MeshPivot
@onready var _player: Node3D = get_tree().get_first_node_in_group("player")


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	_mesh_pivot.rotation.y = deg_to_rad(-90.0)
	_base_pivot_y = _mesh_pivot.position.y


func _physics_process(delta: float) -> void:
	_attack_timer = maxf(_attack_timer - delta, 0.0)

	if not is_on_floor():
		velocity.y -= _gravity * delta

	if not is_instance_valid(_player):
		velocity.x = 0.0
		velocity.z = 0.0
		move_and_slide()
		return

	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	if not _aggro and distance < aggro_range:
		_aggro = true

	var moving := false
	if _aggro and distance > 0.1:
		var target_angle := atan2(to_player.x, to_player.z)
		rotation.y = lerp_angle(rotation.y, target_angle, 8.0 * delta)

		if distance > attack_range:
			var dir := to_player.normalized()
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			moving = true
		else:
			velocity.x = move_toward(velocity.x, 0.0, move_speed * 4.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, move_speed * 4.0 * delta)
			if _attack_timer <= 0.0:
				_attack_timer = attack_cooldown
				_attack()
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 4.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 4.0 * delta)

	move_and_slide()

	if moving:
		_bob_time += delta * 14.0
		_mesh_pivot.position.y = _base_pivot_y + absf(sin(_bob_time)) * 0.09
		_mesh_pivot.rotation.z = sin(_bob_time) * 0.08
		_mesh_pivot.rotation.x = sin(_bob_time * 0.5) * 0.12
	else:
		_mesh_pivot.position.y = lerpf(_mesh_pivot.position.y, _base_pivot_y, 8.0 * delta)
		_mesh_pivot.rotation.z = lerpf(_mesh_pivot.rotation.z, 0.0, 8.0 * delta)
		_mesh_pivot.rotation.x = lerpf(_mesh_pivot.rotation.x, 0.0, 8.0 * delta)


func _attack() -> void:
	var forward := -global_transform.basis.z
	var tween := create_tween()
	tween.tween_property(_mesh_pivot, "position", Vector3(0.0, _base_pivot_y, 0.35), 0.12) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_mesh_pivot, "position", Vector3(0.0, _base_pivot_y, 0.0), 0.25) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	var hit_timer := get_tree().create_timer(0.12)
	hit_timer.timeout.connect(func() -> void:
		if not is_instance_valid(_player):
			return
		var to_player := _player.global_position - global_position
		to_player.y = 0.0
		if to_player.length() <= attack_range + 1.0 and _player.has_method("take_damage"):
			_player.take_damage(attack_damage)
	)

func take_damage(amount: int) -> void:
	if health <= 0:
		return
	health -= amount
	_hurt_flash()
	if health <= 0:
		_die()


func _hurt_flash() -> void:
	var tween := create_tween()
	tween.tween_property(_mesh_pivot, "scale", Vector3(1.2, 1.2, 1.2), 0.06)
	tween.tween_property(_mesh_pivot, "scale", Vector3.ONE, 0.12)


func _die() -> void:
	_drop_coins()
	var book: Node3D = BOOK_SCENE.instantiate()
	get_parent().add_child(book)
	book.global_position = global_position + Vector3.UP * 0.3
	queue_free()


func _drop_coins() -> void:
	var count := randi_range(1, 2)
	for i in count:
		var coin: Node3D = COIN_SCENE.instantiate()
		get_parent().add_child(coin)
		var side := 1.0 if i == 0 else -1.0
		coin.global_position = global_position + Vector3(
			side * randf_range(0.35, 0.6),
			0.6,
			randf_range(-0.25, 0.25)
		)
