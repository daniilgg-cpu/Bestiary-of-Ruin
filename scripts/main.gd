extends Node3D

@onready var _player: Player = $Player
@onready var _hp_label: Label = $HUD/HPLabel


func _ready() -> void:
	_player.health_changed.connect(_on_health_changed)
	_on_health_changed(_player.max_health, _player.max_health)


func _on_health_changed(current: int, max: int) -> void:
	_hp_label.text = "HP: %d / %d" % [current, max]
