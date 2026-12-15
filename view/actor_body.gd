class_name ActorBody
extends Node2D
## What one FULL actor looks like. A placeholder disc: swap in your own
## sprite. It holds no game state; CrowdView sets it every frame.

var _asleep := false


func set_asleep(value: bool) -> void:
	if value != _asleep:
		_asleep = value
		queue_redraw()


func _draw() -> void:
	var colour := CrowdView.FULL_COLOUR
	draw_circle(Vector2.ZERO, 5.0, colour.darkened(0.45) if _asleep else colour)
	draw_arc(Vector2.ZERO, 5.0, 0.0, TAU, 16, Color(0.07, 0.063, 0.11), 1.5)
