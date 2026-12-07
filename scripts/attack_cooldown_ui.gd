class_name AttackCooldownUI
extends Control

var _player: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player = get_tree().get_first_node_in_group("player")


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.5 - 6.0
	var fraction := 0.0
	if _player != null and _player.attack_cooldown > 0.0:
		fraction = clampf(_player.attack_cooldown_fraction(), 0.0, 1.0)
	var ready := fraction <= 0.0

	draw_circle(center, radius, Color(0.07, 0.07, 0.1, 0.65))

	var tint := 1.0 if ready else 0.55
	var blade_color := Color(0.92 * tint, 0.94 * tint, 1.0 * tint, 0.95)
	var handle_color := Color(0.45 * tint, 0.32 * tint, 0.2 * tint, 0.95)
	var u := Vector2(1.0, -1.0).normalized()
	var v := Vector2(1.0, 1.0).normalized()
	var tip := center + u * radius * 0.55
	var guard := center - u * radius * 0.05
	draw_line(tip, guard, blade_color, 6.0)
	draw_line(guard - v * radius * 0.24, guard + v * radius * 0.24, blade_color, 5.0)
	draw_line(guard, center - u * radius * 0.34, handle_color, 6.0)
	draw_circle(center - u * radius * 0.36, 4.0, handle_color)

	if fraction > 0.0:
		var points := PackedVector2Array()
		points.append(center)
		var steps := 48
		for i in range(steps + 1):
			var a := -PI * 0.5 + TAU * fraction * float(i) / float(steps)
			points.append(center + Vector2(cos(a), sin(a)) * (radius + 2.0))
		draw_colored_polygon(points, Color(0.0, 0.0, 0.0, 0.55))

	draw_arc(center, radius, 0.0, TAU, 64,
		Color(1.0, 1.0, 1.0, 0.85 if ready else 0.3), 3.0, true)
