class_name CelestialRingPuzzle
extends Control
## Three-ring geometric puzzle for Godot 4.x.
##
## The player aligns one polygon on each ring with the fixed pointer.
## The number sequence gives the required number of sides for each ring.
## Each symbol also has a small route marker (one of six lanes). The three
## selected route markers must match to form a continuous path.
## Lane 0 leads to the Sun; lane 3 leads to the Moon.
##
## Demo sequences:
##   [3, 5, 4] -> Sun
##   [6, 4, 7] -> Moon
##
## Attach this script to a Control node. It draws its own interface.

signal result_chosen(result: String)
signal solved(result: String)

const RING_COUNT: int = 3
const SYMBOL_COUNT: int = 6
const SYMBOL_STEP: float = TAU / float(SYMBOL_COUNT)
const PUZZLE_SIZE := Vector2(760.0, 780.0)
const PUZZLE_CENTER := Vector2(380.0, 350.0)
const RING_RADII: Array[float] = [245.0, 175.0, 105.0]
const RING_NAMES: Array[String] = ["OUTER", "MIDDLE", "INNER"]
const RING_COLORS: Array[Color] = [
	Color(0.72, 0.57, 0.32),
	Color(0.55, 0.67, 0.75),
	Color(0.66, 0.58, 0.78)
]
const SUN_LANE: int = 0
const MOON_LANE: int = 3

# Every ring contains six symbols, one for each polygon from 3 to 8 sides.
# A symbol's "lane" is the small engraved route mark shown around its center.
# Matching lanes across all three rings create a continuous route.
# The assignments below make [3, 5, 4] the Sun route and [6, 4, 7] the Moon route.
const RING_SYMBOLS := [
	[
		{"sides": 3, "lane": 0}, {"sides": 4, "lane": 1},
		{"sides": 5, "lane": 2}, {"sides": 6, "lane": 3},
		{"sides": 7, "lane": 4}, {"sides": 8, "lane": 5}
	],
	[
		{"sides": 5, "lane": 0}, {"sides": 6, "lane": 1},
		{"sides": 7, "lane": 2}, {"sides": 4, "lane": 3},
		{"sides": 8, "lane": 4}, {"sides": 3, "lane": 5}
	],
	[
		{"sides": 4, "lane": 0}, {"sides": 8, "lane": 1},
		{"sides": 6, "lane": 2}, {"sides": 7, "lane": 3},
		{"sides": 5, "lane": 4}, {"sides": 3, "lane": 5}
	]
]

@export var given_sequence: Array[int] = [3, 5, 4]
@export var allow_mouse_drag: bool = true
@export var allow_rotation_buttons: bool = true

var ring_angles: Array[float] = [SYMBOL_STEP, SYMBOL_STEP * 2.0, SYMBOL_STEP * 4.0]
var dragging_ring: int = -1
var last_drag_angle: float = 0.0
var result: String = ""
var message: String = "Align the three shapes, then activate the mechanism."
var last_path_valid: bool = false


func _ready() -> void:
	custom_minimum_size = PUZZLE_SIZE
	size = PUZZLE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


## Call this from another script when the other person supplies a sequence.
## Example: $CelestialRingPuzzle.set_given_sequence([6, 4, 7])
func set_given_sequence(numbers: Array[int]) -> void:
	if numbers.size() != RING_COUNT:
		push_warning("The celestial puzzle needs exactly three numbers.")
		return
	for number in numbers:
		if number < 3 or number > 8:
			push_warning("Each sequence number must be between 3 and 8.")
			return
	given_sequence = numbers.duplicate()
	_clear_attempt("New sequence received. Align the three shapes.")


func reset_puzzle() -> void:
	ring_angles = [SYMBOL_STEP, SYMBOL_STEP * 2.0, SYMBOL_STEP * 4.0]
	dragging_ring = -1
	_clear_attempt("Puzzle reset. Align the three shapes, then activate.")


func _clear_attempt(new_message: String) -> void:
	result = ""
	last_path_valid = false
	message = new_message
	queue_redraw()


func _selected_symbol_index(ring_index: int) -> int:
	return posmod(roundi(-ring_angles[ring_index] / SYMBOL_STEP), SYMBOL_COUNT)


func _selected_symbol(ring_index: int) -> Dictionary:
	var symbol_index: int = _selected_symbol_index(ring_index)
	return RING_SYMBOLS[ring_index][symbol_index]


func _selected_symbol_center(ring_index: int) -> Vector2:
	return PUZZLE_CENTER + Vector2(0.0, -RING_RADII[ring_index])


func _ring_button_rect(ring_index: int, clockwise: bool) -> Rect2:
	var group_x: float = 24.0 + float(ring_index) * 240.0
	var button_x: float = group_x + (148.0 if clockwise else 0.0)
	return Rect2(button_x, 665.0, 48.0, 42.0)


func _activate_rect() -> Rect2:
	return Rect2(280.0, 720.0, 200.0, 42.0)


func _reset_rect() -> Rect2:
	return Rect2(24.0, 720.0, 120.0, 42.0)


func _rotate_ring(ring_index: int, direction: int) -> void:
	if ring_index < 0 or ring_index >= RING_COUNT:
		return
	ring_angles[ring_index] = wrapf(
		ring_angles[ring_index] + float(direction) * SYMBOL_STEP,
		-PI,
		PI
	)
	_clear_attempt("Ring moved. Check the three shapes and activate when ready.")


func _ring_at_position(mouse_position: Vector2) -> int:
	var distance: float = mouse_position.distance_to(PUZZLE_CENTER)
	for i in range(RING_COUNT):
		if absf(distance - RING_RADII[i]) <= 29.0:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	var mouse_button := event as InputEventMouseButton
	if mouse_button != null:
		if mouse_button.button_index != MOUSE_BUTTON_LEFT:
			return

		if mouse_button.pressed:
			if _activate_rect().has_point(mouse_button.position):
				_activate_puzzle()
				accept_event()
				return
			if _reset_rect().has_point(mouse_button.position):
				reset_puzzle()
				accept_event()
				return

			if allow_rotation_buttons:
				for i in range(RING_COUNT):
					if _ring_button_rect(i, false).has_point(mouse_button.position):
						_rotate_ring(i, -1)
						accept_event()
						return
					if _ring_button_rect(i, true).has_point(mouse_button.position):
						_rotate_ring(i, 1)
						accept_event()
						return

			if allow_mouse_drag:
				dragging_ring = _ring_at_position(mouse_button.position)
				if dragging_ring != -1:
					last_drag_angle = (mouse_button.position - PUZZLE_CENTER).angle()
					accept_event()
				return
		else:
			if dragging_ring != -1:
				ring_angles[dragging_ring] = roundf(ring_angles[dragging_ring] / SYMBOL_STEP) * SYMBOL_STEP
				ring_angles[dragging_ring] = wrapf(ring_angles[dragging_ring], -PI, PI)
				dragging_ring = -1
				queue_redraw()
				accept_event()
			return

	var mouse_motion := event as InputEventMouseMotion
	if mouse_motion != null and dragging_ring != -1:
		var current_angle: float = (mouse_motion.position - PUZZLE_CENTER).angle()
		var angle_delta: float = wrapf(current_angle - last_drag_angle, -PI, PI)
		ring_angles[dragging_ring] = wrapf(ring_angles[dragging_ring] + angle_delta, -PI, PI)
		last_drag_angle = current_angle
		_clear_attempt("Ring moved. Check the three shapes and activate when ready.")
		accept_event()


func _activate_puzzle() -> void:
	if given_sequence.size() != RING_COUNT:
		_clear_attempt("The puzzle needs a three-number sequence.")
		return

	var selected: Array[Dictionary] = []
	for ring_index in range(RING_COUNT):
		selected.append(_selected_symbol(ring_index))
		if int(selected[ring_index]["sides"]) != given_sequence[ring_index]:
			_clear_attempt("The shapes do not match the number sequence.")
			return

	var first_lane: int = int(selected[0]["lane"])
	for ring_index in range(1, RING_COUNT):
		if int(selected[ring_index]["lane"]) != first_lane:
			_clear_attempt("The engraved paths do not connect. Adjust the rings and try again.")
			return

	if first_lane == SUN_LANE:
		result = "SUN"
		message = "The paths connect! The Sun awakens."
	elif first_lane == MOON_LANE:
		result = "MOON"
		message = "The paths connect! The Moon awakens."
	else:
		_clear_attempt("The path connects, but it leads to neither destination.")
		return

	last_path_valid = true
	queue_redraw()
	result_chosen.emit(result)
	solved.emit(result)


# -----------------------------------------------------------------------------
# Drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, PUZZLE_SIZE), Color(0.055, 0.065, 0.095))
	_draw_header()
	_draw_destinations()

	for ring_index in range(RING_COUNT):
		_draw_ring(ring_index)

	_draw_pointer()
	if last_path_valid:
		_draw_completed_path()
		_draw_result_pointer()
	_draw_controls()
	_draw_status()


func _draw_header() -> void:
	_draw_text(Vector2(0.0, 28.0), "THE CELESTIAL MECHANISM", 22, Color(0.92, 0.88, 0.76), HORIZONTAL_ALIGNMENT_CENTER, PUZZLE_SIZE.x)
	var sequence_text: String = "Sequence: %d  -  %d  -  %d" % [given_sequence[0], given_sequence[1], given_sequence[2]] if given_sequence.size() == 3 else "Sequence: not set"
	_draw_text(Vector2(0.0, 58.0), sequence_text, 18, Color(0.78, 0.82, 0.90), HORIZONTAL_ALIGNMENT_CENTER, PUZZLE_SIZE.x)


func _draw_ring(ring_index: int) -> void:
	var radius: float = RING_RADII[ring_index]
	var ring_color: Color = RING_COLORS[ring_index]
	draw_arc(PUZZLE_CENTER, radius - 30.0, 0.0, TAU, 120, ring_color.darkened(0.48), 3.0, true)
	draw_arc(PUZZLE_CENTER, radius + 30.0, 0.0, TAU, 120, ring_color, 4.0, true)

	var selected_index: int = _selected_symbol_index(ring_index)
	for slot in range(SYMBOL_COUNT):
		var angle: float = -PI * 0.5 + ring_angles[ring_index] + float(slot) * SYMBOL_STEP
		var symbol_center: Vector2 = PUZZLE_CENTER + Vector2.from_angle(angle) * radius
		var symbol: Dictionary = RING_SYMBOLS[ring_index][slot]
		_draw_symbol(symbol_center, int(symbol["sides"]), int(symbol["lane"]), ring_color, slot == selected_index)


func _draw_symbol(symbol_center: Vector2, sides: int, lane: int, ring_color: Color, selected: bool) -> void:
	var points := PackedVector2Array()
	var shape_radius: float = 22.0
	for point_index in range(sides):
		var angle: float = -PI * 0.5 + float(point_index) * TAU / float(sides)
		points.append(symbol_center + Vector2.from_angle(angle) * shape_radius)

	draw_colored_polygon(points, Color(0.12, 0.15, 0.20))
	var outline_points := points.duplicate()
	outline_points.append(points[0])
	draw_polyline(outline_points, ring_color.lightened(0.12), 2.5, true)

	# Six tiny marks show the symbol's route lane. The highlighted mark is its path.
	for lane_index in range(SYMBOL_COUNT):
		var marker_angle: float = -PI * 0.5 + float(lane_index) * SYMBOL_STEP
		var marker_position: Vector2 = symbol_center + Vector2.from_angle(marker_angle) * 13.0
		var marker_color: Color = Color(0.98, 0.82, 0.36) if lane_index == lane else Color(0.30, 0.34, 0.42)
		draw_circle(marker_position, 2.8 if lane_index == lane else 1.8, marker_color)

	_draw_text(symbol_center + Vector2(-14.0, 6.0), str(sides), 15, Color(0.96, 0.94, 0.88), HORIZONTAL_ALIGNMENT_CENTER, 28.0)
	if selected:
		draw_arc(symbol_center, 31.0, 0.0, TAU, 48, Color(1.0, 0.88, 0.48), 2.5, true)


func _draw_pointer() -> void:
	var tip: Vector2 = PUZZLE_CENTER + Vector2(0.0, -RING_RADII[0] - 12.0)
	var pointer := PackedVector2Array([
		tip,
		tip + Vector2(-10.0, -17.0),
		tip + Vector2(10.0, -17.0)
	])
	draw_colored_polygon(pointer, Color(1.0, 0.84, 0.38))


func _draw_completed_path() -> void:
	var path_points := PackedVector2Array()
	var lane: int = int(_selected_symbol(0)["lane"])
	var marker_angle: float = -PI * 0.5 + float(lane) * SYMBOL_STEP
	var marker_offset: Vector2 = Vector2.from_angle(marker_angle) * 13.0
	for ring_index in range(RING_COUNT):
		path_points.append(_selected_symbol_center(ring_index) + marker_offset)
	draw_polyline(path_points, Color(1.0, 0.82, 0.30), 5.0, true)
	for point in path_points:
		draw_circle(point, 5.0, Color(1.0, 0.91, 0.58))


func _draw_result_pointer() -> void:
	# The solved mechanism points across the board toward its chosen destination.
	var direction: Vector2 = Vector2.LEFT if result == "SUN" else Vector2.RIGHT
	var destination: Vector2 = Vector2(48.0, 350.0) if result == "SUN" else Vector2(712.0, 350.0)
	var start: Vector2 = PUZZLE_CENTER + direction * 28.0
	var finish: Vector2 = destination - direction * 30.0
	var pointer_color: Color = Color(1.0, 0.78, 0.22) if result == "SUN" else Color(0.68, 0.82, 1.0)

	# A dark outline keeps the pointer visible over the rings and symbols.
	draw_line(start, finish, Color(0.035, 0.045, 0.07, 0.92), 12.0, true)
	draw_line(start, finish, pointer_color, 6.0, true)
	var perpendicular: Vector2 = Vector2(-direction.y, direction.x)
	var arrow_head := PackedVector2Array([
		finish,
		finish - direction * 22.0 + perpendicular * 12.0,
		finish - direction * 22.0 - perpendicular * 12.0
	])
	draw_colored_polygon(arrow_head, pointer_color)
	draw_circle(PUZZLE_CENTER, 10.0, Color(0.94, 0.91, 0.82))
	draw_circle(PUZZLE_CENTER, 5.0, pointer_color)


func _draw_destinations() -> void:
	var sun_center := Vector2(48.0, 350.0)
	var moon_center := Vector2(712.0, 350.0)
	var sun_active: bool = result == "SUN"
	var moon_active: bool = result == "MOON"
	var sun_tint: Color = Color(1.0, 0.82, 0.30) if sun_active else Color(0.55, 0.48, 0.31)
	var moon_tint: Color = Color(0.72, 0.82, 1.0) if moon_active else Color(0.42, 0.48, 0.60)

	draw_circle(sun_center, 13.0, sun_tint)
	for ray in range(8):
		var direction := Vector2.from_angle(float(ray) * TAU / 8.0)
		draw_line(sun_center + direction * 18.0, sun_center + direction * 25.0, sun_tint, 3.0)
	draw_circle(moon_center, 19.0, moon_tint)
	draw_circle(moon_center + Vector2(9.0, -7.0), 17.0, Color(0.055, 0.065, 0.095))
	_draw_text(Vector2(12.0, 395.0), "SUN", 13, sun_tint, HORIZONTAL_ALIGNMENT_CENTER, 72.0)
	_draw_text(Vector2(676.0, 395.0), "MOON", 13, moon_tint, HORIZONTAL_ALIGNMENT_CENTER, 72.0)


func _draw_controls() -> void:
	for ring_index in range(RING_COUNT):
		var group_x: float = 24.0 + float(ring_index) * 240.0
		_draw_text(Vector2(group_x, 650.0), RING_NAMES[ring_index], 13, RING_COLORS[ring_index], HORIZONTAL_ALIGNMENT_CENTER, 200.0)
		_draw_button(_ring_button_rect(ring_index, false), "-", Color(0.20, 0.23, 0.30))
		_draw_button(_ring_button_rect(ring_index, true), "+", Color(0.20, 0.23, 0.30))

	_draw_button(_reset_rect(), "RESET", Color(0.25, 0.22, 0.22))
	_draw_button(_activate_rect(), "ACTIVATE", Color(0.34, 0.29, 0.17))


func _draw_button(rect: Rect2, label: String, color: Color) -> void:
	draw_rect(rect, color)
	draw_rect(rect, color.lightened(0.35), false, 2.0)
	_draw_text(rect.position + Vector2(0.0, 28.0), label, 17, Color(0.96, 0.94, 0.88), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x)


func _draw_status() -> void:
	var status_color: Color = Color(1.0, 0.86, 0.43) if result != "" else Color(0.82, 0.84, 0.89)
	_draw_text(Vector2(155.0, 632.0), message, 14, status_color, HORIZONTAL_ALIGNMENT_CENTER, 450.0)


func _draw_text(position: Vector2, text: String, font_size: int, color: Color,
		alignment: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(ThemeDB.fallback_font, position, text, alignment, width, font_size, color)
