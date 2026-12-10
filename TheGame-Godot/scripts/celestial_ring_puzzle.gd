class_name CelestialRingPuzzle
extends Control
## Three sliding rings of shapes. The result is "sun" or "moon".
##
## The player is GIVEN A NUMBER (for example 354) by somebody else, such as the
## other player. Each digit says how many SIDES the shape on one ring must have:
## the first digit is the outer ring, then the middle ring, then the inner ring.
## The player slides each ring until the right shape sits in the gate at the top,
## then activates the hub in the middle.
##
## The rings only look at the shapes in the gate, not at the number the player was
## given. So if the number was a lie, the player can still end up with the other
## result (sun instead of moon, or the reverse). Edit SUN_CODES and MOON_CODES
## below to decide which numbers lead where. Any other combination just fizzles
## and the player can try again.
##
## Controls:
##   drag a ring, or scroll over it   slide it
##   Up / Down  (or 1 2 3)            pick a ring
##   Left / Right                     slide the picked ring one shape
##   click the hub, or Enter / Space  activate
##   R                                scramble the rings again
##
## Signals:
##   result_chosen("sun" or "moon")   what the rings produced
##   solved                           same moment, no arguments, so
##                                    puzzle_trigger.gd can connect to it directly
##
## Attach this script to a Control node. It draws its own interface.

signal result_chosen(result: String)
signal solved

const RING_COUNT: int = 3
const SLOT_COUNT: int = 6
const SLOT_STEP: float = TAU / float(SLOT_COUNT)
const PUZZLE_SIZE := Vector2(760.0, 780.0)
const CENTER := Vector2(380.0, 380.0)
const RING_RADII: Array[float] = [250.0, 180.0, 110.0]   # outer, middle, inner
const BAND_HALF: float = 31.0
const HUB_RADIUS: float = 62.0
const SYMBOL_RADIUS: float = 23.0
const GATE_HALF_WIDTH: float = 38.0
const RING_NAMES: Array[String] = ["OUTER", "MIDDLE", "INNER"]
const RING_COLORS: Array[Color] = [
	Color(0.90, 0.72, 0.40),
	Color(0.58, 0.76, 0.90),
	Color(0.76, 0.66, 0.92),
]

## Each ring holds one of every shape from 3 to 8 sides, in a different order.
## Index = slot around the ring, value = number of sides.
const RING_ORDER := [
	[5, 3, 8, 4, 7, 6],   # outer
	[6, 8, 4, 7, 3, 5],   # middle
	[4, 7, 6, 3, 8, 5],   # inner
]

## Numbers (outer, middle, inner) that make the sun rise or the moon rise.
## Each digit must be 3-8. Add or change rows freely, but a number must not
## appear in both lists.
const SUN_CODES := [
	[3, 5, 4],
	[8, 6, 3],
	[5, 7, 6],
]
const MOON_CODES := [
	[6, 4, 7],
	[4, 8, 5],
	[7, 3, 8],
]

## The number the player was told. Change it from your game with
## set_given_sequence(). Turn the on-screen copy off once the number comes from
## the other player.
@export var given_sequence: Array[int] = [3, 5, 4]
@export var show_given_sequence: bool = true
@export_group("Colors")
@export var background_color: Color = Color(0.05, 0.06, 0.11)
@export var text_color: Color = Color(0.92, 0.93, 0.97)
@export var sun_color: Color = Color(0.98, 0.80, 0.30)
@export var moon_color: Color = Color(0.78, 0.86, 1.00)
@export var fizzle_color: Color = Color(0.95, 0.50, 0.45)

var ring_angles: Array[float] = [0.0, 0.0, 0.0]   # how far each ring is turned
var ring_slots: Array[int] = [0, 0, 0]            # slot sitting in the gate (the target while sliding)
var selected_ring: int = 0
var dragging_ring: int = -1
var last_drag_angle: float = 0.0
var tweens: Array[Tween] = [null, null, null]
var result: String = ""
var is_solved: bool = false
var message: String = ""
var glow: float = 0.0
var stars: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	custom_minimum_size = PUZZLE_SIZE
	size = PUZZLE_SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 70:
		stars.append(Vector2(rng.randf_range(8.0, PUZZLE_SIZE.x - 8.0), rng.randf_range(8.0, PUZZLE_SIZE.y - 8.0)))
	reset_puzzle()


## Call this when the other player (or anything else) supplies the number.
## Example: $CelestialRingPuzzle.set_given_sequence([6, 4, 7])
func set_given_sequence(numbers: Array[int]) -> void:
	if numbers.size() != RING_COUNT:
		push_warning("The ring puzzle needs exactly three digits.")
		return
	for n in numbers:
		if n < 3 or n > 8:
			push_warning("Each digit must be between 3 and 8.")
			return
	given_sequence = numbers.duplicate()
	queue_redraw()


## Scramble the rings and clear any result.
func reset_puzzle() -> void:
	for i in RING_COUNT:
		if tweens[i] != null and tweens[i].is_valid():
			tweens[i].kill()
	result = ""
	is_solved = false
	glow = 0.0
	dragging_ring = -1
	message = "Slide the rings, then activate the center."
	# Random start, but never already on a working number or the given one.
	for attempt in 100:
		for i in RING_COUNT:
			ring_slots[i] = randi_range(0, SLOT_COUNT - 1)
			ring_angles[i] = -ring_slots[i] * SLOT_STEP
		var aligned := _aligned_digits()
		if _outcome_for(aligned) == "" and not _same_digits(aligned, given_sequence):
			break
	queue_redraw()


# ---------------------------------------------------------------- logic

func _digit_at(ring: int, slot: int) -> int:
	return RING_ORDER[ring][slot]


## The number of sides of the shape in the gate on each ring, outer to inner.
func _aligned_digits() -> Array[int]:
	var out: Array[int] = []
	for i in RING_COUNT:
		out.append(_digit_at(i, ring_slots[i]))
	return out


func _same_digits(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i] != b[i]:
			return false
	return true


## "sun", "moon", or "" if the aligned number does nothing.
func _outcome_for(digits: Array[int]) -> String:
	for code in SUN_CODES:
		if _same_digits(code, digits):
			return "sun"
	for code in MOON_CODES:
		if _same_digits(code, digits):
			return "moon"
	return ""


func _activate() -> void:
	if is_solved or dragging_ring != -1:
		return
	var outcome := _outcome_for(_aligned_digits())
	if outcome == "":
		message = "The rings hum, but nothing happens."
		queue_redraw()
		return
	result = outcome
	is_solved = true
	message = "The sun rises." if outcome == "sun" else "The moon rises."
	var tw := create_tween()
	tw.tween_method(_set_glow, 0.0, 1.0, 0.7)
	queue_redraw()
	result_chosen.emit(result)
	solved.emit()


func _set_glow(value: float) -> void:
	glow = value
	queue_redraw()


func _set_ring_angle(value: float, ring: int) -> void:
	ring_angles[ring] = value
	queue_redraw()


## Slide a ring to a resting angle (a multiple of one slot).
func _slide_ring_to(ring: int, target: float) -> void:
	if tweens[ring] != null and tweens[ring].is_valid():
		tweens[ring].kill()
	ring_slots[ring] = posmod(roundi(-target / SLOT_STEP), SLOT_COUNT)
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_method(_set_ring_angle.bind(ring), ring_angles[ring], target, 0.18)
	tweens[ring] = tw


func _turn_ring(ring: int, steps: int) -> void:
	if is_solved:
		return
	var rest := roundf(ring_angles[ring] / SLOT_STEP) * SLOT_STEP
	selected_ring = ring
	message = ""
	_slide_ring_to(ring, rest + float(steps) * SLOT_STEP)


func _ring_at(pos: Vector2) -> int:
	var d := pos.distance_to(CENTER)
	for i in RING_COUNT:
		if absf(d - RING_RADII[i]) <= BAND_HALF:
			return i
	return -1


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if is_solved:
		return

	var mb := event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.position.distance_to(CENTER) <= HUB_RADIUS:
					_activate()
					return
				var ring := _ring_at(mb.position)
				if ring != -1:
					dragging_ring = ring
					selected_ring = ring
					message = ""
					last_drag_angle = (mb.position - CENTER).angle()
					if tweens[ring] != null and tweens[ring].is_valid():
						tweens[ring].kill()
					queue_redraw()
			elif dragging_ring != -1:
				var done := dragging_ring
				dragging_ring = -1
				_slide_ring_to(done, roundf(ring_angles[done] / SLOT_STEP) * SLOT_STEP)
		elif mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			var wheel_ring := _ring_at(mb.position)
			if wheel_ring != -1:
				_turn_ring(wheel_ring, 1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else -1)
		return

	var mm := event as InputEventMouseMotion
	if mm != null and dragging_ring != -1:
		var a := (mm.position - CENTER).angle()
		ring_angles[dragging_ring] += angle_difference(last_drag_angle, a)
		last_drag_angle = a
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_solved:
		return
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	match k.keycode:
		KEY_UP: selected_ring = posmod(selected_ring - 1, RING_COUNT)
		KEY_DOWN: selected_ring = posmod(selected_ring + 1, RING_COUNT)
		KEY_1: selected_ring = 0
		KEY_2: selected_ring = 1
		KEY_3: selected_ring = 2
		KEY_LEFT: _turn_ring(selected_ring, -1)
		KEY_RIGHT: _turn_ring(selected_ring, 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _activate()
		KEY_R: reset_puzzle()
		_: return
	queue_redraw()
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- drawing

func _text(pos: Vector2, text: String, font_size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, width: float = PUZZLE_SIZE.x) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, align, width, font_size, color)


func _result_color() -> Color:
	return sun_color if result == "sun" else moon_color


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, PUZZLE_SIZE), background_color)
	for s in stars:
		draw_circle(s, 1.4, Color(1, 1, 1, 0.25))

	_draw_header()
	for i in RING_COUNT:
		_draw_ring(i)
	_draw_gate()
	_draw_hub()
	_draw_status()


func _draw_header() -> void:
	if show_given_sequence:
		var digits := ""
		for n in given_sequence:
			digits += str(n) + "   "
		_text(Vector2(0, 40), "Your number:   " + digits.strip_edges(), 28, text_color)
		_text(Vector2(0, 66), "Outer, middle, inner. Each digit is the number of sides.", 15,
				Color(text_color, 0.55))


func _draw_ring(ring: int) -> void:
	var radius := RING_RADII[ring]
	var tint := RING_COLORS[ring]
	var selected := (ring == selected_ring and not is_solved)

	draw_arc(CENTER, radius, 0.0, TAU, 128, Color(tint, 0.13 if not selected else 0.22), BAND_HALF * 2.0, true)
	var edge := Color(tint, 0.9 if selected else 0.45)
	draw_arc(CENTER, radius - BAND_HALF, 0.0, TAU, 128, edge, 2.0, true)
	draw_arc(CENTER, radius + BAND_HALF, 0.0, TAU, 128, edge, 2.0, true)

	for k in SLOT_COUNT:
		var a := -PI / 2.0 + (float(k) + 0.5) * SLOT_STEP + ring_angles[ring]
		var dir := Vector2.from_angle(a)
		draw_line(CENTER + dir * (radius - BAND_HALF), CENTER + dir * (radius + BAND_HALF),
				Color(tint, 0.25), 1.5)

	# The highlighted shape is whichever one is closest to the gate right now,
	# so it follows the ring while it is dragged or sliding.
	var nearest := posmod(roundi(-ring_angles[ring] / SLOT_STEP), SLOT_COUNT)
	for k in SLOT_COUNT:
		var a := -PI / 2.0 + float(k) * SLOT_STEP + ring_angles[ring]
		_draw_shape(CENTER + Vector2.from_angle(a) * radius, _digit_at(ring, k), a, tint, k == nearest)


## A regular polygon with one corner pointing away from the center.
func _draw_shape(center: Vector2, sides: int, facing: float, tint: Color, lit: bool) -> void:
	var points := PackedVector2Array()
	for j in sides:
		points.append(center + Vector2.from_angle(facing + TAU * float(j) / float(sides)) * SYMBOL_RADIUS)
	draw_colored_polygon(points, Color(tint, 0.55 if lit else 0.22))
	points.append(points[0])
	draw_polyline(points, Color(1, 1, 1, 0.95) if lit else Color(tint, 0.9), 3.0 if lit else 2.0, true)


func _draw_gate() -> void:
	var top := CENTER.y - RING_RADII[0] - BAND_HALF - 6.0
	var bottom := CENTER.y - RING_RADII[RING_COUNT - 1] + BAND_HALF + 6.0
	var rect := Rect2(CENTER.x - GATE_HALF_WIDTH, top, GATE_HALF_WIDTH * 2.0, bottom - top)
	draw_rect(rect, Color(1, 1, 1, 0.04))
	draw_rect(rect, Color(1, 1, 1, 0.5), false, 2.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(CENTER.x - 11.0, top - 18.0),
		Vector2(CENTER.x + 11.0, top - 18.0),
		Vector2(CENTER.x, top - 3.0),
	]), Color(1, 1, 1, 0.8))


func _draw_hub() -> void:
	draw_circle(CENTER, HUB_RADIUS, Color(0.03, 0.04, 0.08))
	if is_solved:
		var col := _result_color()
		# soft light spreading over the rings
		for r in 4:
			draw_arc(CENTER, HUB_RADIUS + 10.0 + float(r) * 62.0 * glow, 0.0, TAU, 96,
					Color(col, 0.35 * (1.0 - float(r) / 4.0) * glow), 3.0, true)
		draw_arc(CENTER, HUB_RADIUS, 0.0, TAU, 64, col, 3.0, true)
		if result == "sun":
			draw_circle(CENTER, 22.0, col)
			for k in 12:
				var dir := Vector2.from_angle(float(k) * TAU / 12.0)
				draw_line(CENTER + dir * 30.0, CENTER + dir * 44.0, col, 4.0, true)
		else:
			draw_circle(CENTER, 30.0, col)
			draw_circle(CENTER + Vector2(12.0, -9.0), 26.0, Color(0.03, 0.04, 0.08))
	else:
		draw_arc(CENTER, HUB_RADIUS, 0.0, TAU, 64, Color(1, 1, 1, 0.6), 3.0, true)
		_text(CENTER + Vector2(-HUB_RADIUS, 5.0), "ACTIVATE", 15, text_color,
				HORIZONTAL_ALIGNMENT_CENTER, HUB_RADIUS * 2.0)


func _draw_status() -> void:
	var col := text_color
	if is_solved:
		col = _result_color()
	elif message.begins_with("The rings hum"):
		col = fizzle_color
	_text(Vector2(0, 706), message, 22, col)
	_text(Vector2(0, 748), "Drag or scroll a ring   |   Up / Down pick   Left / Right slide   |   Enter activates",
			14, Color(text_color, 0.45))
