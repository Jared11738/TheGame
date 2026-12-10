class_name Ball
extends RigidBody2D
## A ball to kick around. Walk into it to push it; it rolls, bounces off the walls
## and slows down by itself. There is no gravity (the game is seen from above).
##
## Each machine simulates the balls and only the player on THIS machine pushes
## them (see round_fella.gd), so a ball in your own room is yours alone.

@export var radius: float = 45.0
@export var color: Color = Color(0.95, 0.35, 0.30)
@export var stripe_color: Color = Color(1.0, 0.95, 0.85)


func _draw() -> void:
	# The node turns as the ball rolls, so the stripes show the spin.
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0, 0, 0, 0.5), 3.0)
	draw_line(Vector2(-radius * 0.9, 0.0), Vector2(radius * 0.9, 0.0), stripe_color, 8.0)
	draw_circle(Vector2(0.0, -radius * 0.45), radius * 0.16, stripe_color)
