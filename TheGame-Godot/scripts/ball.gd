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
## The ball never goes faster than this (pixels per second).
@export var max_speed: float = 1800.0

var _home: Vector2
var _respawn_pending: bool = false


func _ready() -> void:
	_home = global_position


## Put the ball back where it started, standing still (used after a goal).
func respawn() -> void:
	_respawn_pending = true


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if _respawn_pending:
		_respawn_pending = false
		state.transform = Transform2D(0.0, _home)
		state.linear_velocity = Vector2.ZERO
		state.angular_velocity = 0.0
		return
	if state.linear_velocity.length() > max_speed:
		state.linear_velocity = state.linear_velocity.normalized() * max_speed


func _draw() -> void:
	# The node turns as the ball rolls, so the stripes show the spin.
	draw_circle(Vector2.ZERO, radius, color)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(0, 0, 0, 0.5), 3.0)
	draw_line(Vector2(-radius * 0.9, 0.0), Vector2(radius * 0.9, 0.0), stripe_color, 8.0)
	draw_circle(Vector2(0.0, -radius * 0.45), radius * 0.16, stripe_color)
