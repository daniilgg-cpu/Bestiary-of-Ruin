class_name Crosshair
extends Control

var _player: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	visible = _player != null and _player.is_aiming()
	if visible:
		queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var gap := 5.0
	var tick := 7.0
	var col := Color(1.0, 1.0, 1.0, 0.9)
	draw_line(c + Vector2(gap, 0), c + Vector2(gap + tick, 0), col, 2.0)
	draw_line(c - Vector2(gap, 0), c - Vector2(gap + tick, 0), col, 2.0)
	draw_line(c + Vector2(0, gap), c + Vector2(0, gap + tick), col, 2.0)
	draw_line(c - Vector2(0, gap), c - Vector2(0, gap + tick), col, 2.0)
	draw_circle(c, 1.5, col)
