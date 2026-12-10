class_name Goal
extends Area2D
## A goal for the ball. Kick the ball in and the goal counts it, flashes, and the
## ball goes back to where it started. Needs a CollisionShape2D child (see goal.tscn).

signal scored(total: int)

@export var size: Vector2 = Vector2(60.0, 120.0)   ## keep equal to the collision shape
@export var color: Color = Color(0.95, 0.85, 0.35)
@export var respawn_delay: float = 1.2
## Places (relative to the room centre) the goal can jump to after a score. They stay
## clear of the puzzle station, the player's start and the ball's start.
@export var spots: Array[Vector2] = [
	Vector2(-640.0, -290.0), Vector2(-640.0, 290.0), Vector2(-250.0, -340.0), Vector2(-250.0, 340.0),
	Vector2(100.0, 340.0), Vector2(450.0, -330.0), Vector2(450.0, 330.0), Vector2(620.0, -300.0),
	Vector2(620.0, 300.0), Vector2(-300.0, -100.0), Vector2(300.0, 100.0),
]

var goals: int = 0
var _flash: float = 0.0
var _busy: bool = false
var _label: Label


func _ready() -> void:
	collision_layer = 0
	body_entered.connect(_on_body_entered)
	_label = Label.new()
	_label.position = Vector2(-size.x * 0.5 - 60.0, -size.y * 0.5 - 56.0)
	_label.custom_minimum_size = Vector2(size.x + 120.0, 0.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 36)
	_label.text = "GOALS: 0"
	add_child(_label)


func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		queue_redraw()


func _on_body_entered(body: Node) -> void:
	if _busy or not body is Ball:
		return
	_busy = true
	goals += 1
	_flash = 1.0
	_label.text = "GOAL!  (%d)" % goals
	scored.emit(goals)
	await get_tree().create_timer(respawn_delay).timeout
	(body as Ball).respawn()
	_jump_to_new_spot()
	_label.text = "GOALS: %d" % goals
	_busy = false


func _draw() -> void:
	var rect := Rect2(-size * 0.5, size)
	draw_rect(rect, Color(color.r, color.g, color.b, 0.18 + 0.5 * _flash))
	var step := 25.0
	var x := rect.position.x
	while x <= rect.end.x:
		draw_line(Vector2(x, rect.position.y), Vector2(x, rect.end.y), Color(1, 1, 1, 0.25), 2.0)
		x += step
	var y := rect.position.y
	while y <= rect.end.y:
		draw_line(Vector2(rect.position.x, y), Vector2(rect.end.x, y), Color(1, 1, 1, 0.25), 2.0)
		y += step
	draw_rect(rect, color, false, 6.0)


## Move to a different spot in the room than the one we are at now.
func _jump_to_new_spot() -> void:
	var options: Array[Vector2] = []
	for spot in spots:
		if spot.distance_to(position) > 1.0:
			options.append(spot)
	if not options.is_empty():
		position = options.pick_random()
