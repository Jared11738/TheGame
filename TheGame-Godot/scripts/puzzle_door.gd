class_name PuzzleDoor
extends StaticBody2D
## A door that blocks the way out of a room until its puzzle is solved.
## In world.tscn the station's `puzzle_completed` signal is connected to unlock().
## Needs two children: a CollisionShape2D called "Shape" and a Polygon2D called "Look".

signal opened

var unlocked: bool = false


func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	$Shape.set_deferred("disabled", true)
	var tween := create_tween()
	tween.tween_property($Look, "modulate:a", 0.0, 0.8)
	tween.tween_callback($Look.hide)
	opened.emit()
