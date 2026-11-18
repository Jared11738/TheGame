class_name StickPuzzle
extends Control
## Grid-snap line puzzle for Godot 4.x.
## A pile of distinct line pieces looks like a mess, but the pieces can be dragged
## and rotated into several different objects (a house, a sailboat, ...).
## Pieces left over in a given solution are the "unused lines".
##
## Controls:  left-drag = move (snaps to the grid)
##            mouse wheel / right-click = rotate the hovered or dragged piece 90 degrees
##            Q / E = rotate the last-clicked piece
##
## Solving: the board forms an object when every line of that object is covered by
## some piece's lines, anywhere on the board (position doesn't matter, rotation does).
## Objects are written as piece placements, so they are always buildable.
##
## Same signals as the other puzzles, so puzzle_trigger.gd works unchanged.
## NOTE: replace the old stick_puzzle.gd with this file (same class_name).

signal solved
signal solution_matched(solution_name: String)

# --- Pieces -------------------------------------------------------------------
# Each piece is a polyline of integer grid points around a pivot at (0,0).
# Rotation is in 90-degree steps about that pivot. Segments must be horizontal,
# vertical or exact diagonals (|dx| == |dy|).
const PIECES := {
	"caret": {   # a roof / sail: two diagonals
		"points": [Vector2i(-2, 1), Vector2i(0, -1), Vector2i(2, 1)],
		"color": Color(0.95, 0.60, 0.35),
	},
	"cup": {     # a U shape: two walls and a floor
		"points": [Vector2i(-2, -1), Vector2i(-2, 1), Vector2i(2, 1), Vector2i(2, -1)],
		"color": Color(0.45, 0.80, 0.95),
	},
	"line4": {   # a straight line, 4 long
		"points": [Vector2i(-2, 0), Vector2i(2, 0)],
		"color": Color(0.95, 0.85, 0.35),
	},
	"door": {    # a small upside-down U
		"points": [Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)],
		"color": Color(0.70, 0.95, 0.55),
	},
	"hull": {    # a shallow trapezoid cup
		"points": [Vector2i(-2, 0), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(2, 0)],
		"color": Color(0.85, 0.60, 0.95),
	},
}

# The pile the player starts with.
const PILE := ["caret", "cup", "line4", "line4", "door", "hull"]

# --- Objects ------------------------------------------------------------------
# Each object is a list of [piece type, pivot cell, quarter-turns clockwise].
# y points down. The two objects below share the caret and the line pieces
# (roof / sail, ceiling / deck / mast). Unused pieces can lie anywhere:
#   house:    caret + line4 + cup + door      (hull and one line4 left over)
#   sailboat: hull + line4 + line4 + caret    (cup and door left over)
const OBJECTS := [
	{
		"name": "house",
		"pieces": [
			["caret", Vector2i(2, 1), 0],   # roof
			["line4", Vector2i(2, 2), 0],   # ceiling
			["cup", Vector2i(2, 3), 0],     # walls and floor
			["door", Vector2i(1, 3), 0],
		],
	},
	{
		"name": "sailboat",
		"pieces": [
			["hull", Vector2i(2, 3), 0],
			["line4", Vector2i(2, 3), 0],   # deck
			["line4", Vector2i(2, 1), 1],   # mast (rotated to vertical)
			["caret", Vector2i(3, 1), 1],   # sail (rotated to point right)
		],
	},
]

@export var cols: int = 18
@export var rows: int = 12
@export var cell_px: int = 36
@export var grab_radius: float = 14.0
@export var line_width: float = 6.0
@export_group("Colors")
@export var background_color: Color = Color(0.08, 0.09, 0.13)
@export var dot_color: Color = Color(1, 1, 1, 0.12)
@export var highlight_color: Color = Color(1, 1, 1)
@export_group("Debug")
@export var debug_ghost_object: int = -1   ## index into OBJECTS; draws a faint outline for testing


class Piece:
	var type: String
	var local: Array            # polyline points around the pivot
	var cell: Vector2i          # where the pivot sits on the grid
	var rot: int = 0            # quarter-turns clockwise
	var color: Color

	func world_points() -> Array[Vector2i]:
		var out: Array[Vector2i] = []
		for p in local:
			out.append(cell + StickPuzzle.rotated(p, rot))
		return out


var pieces: Array[Piece] = []   # draw order: last = on top
var object_segments: Array = [] # [{"name": String, "segs": Array[Vector4i]}]
var dragged: Piece = null
var selected: Piece = null
var grab_offset: Vector2 = Vector2.ZERO
var is_solved: bool = false


func _ready() -> void:
	custom_minimum_size = Vector2(cols * cell_px, rows * cell_px)
	size = custom_minimum_size
	_prepare_objects()
	new_game()


func _prepare_objects() -> void:
	object_segments.clear()
	var pile_counts := {}
	for t in PILE:
		pile_counts[t] = pile_counts.get(t, 0) + 1
	for obj in OBJECTS:
		var used := {}
		for pl in obj["pieces"]:
			used[pl[0]] = used.get(pl[0], 0) + 1
		for t in used:
			if used[t] > pile_counts.get(t, 0):
				push_warning("Object '%s' needs %d x %s but the pile only has %d." % [obj["name"], used[t], t, pile_counts.get(t, 0)])
		object_segments.append({"name": obj["name"], "segs": _object_segments(obj)})


func new_game() -> void:
	pieces.clear()
	for type in PILE:
		var p := Piece.new()
		p.type = type
		p.local = PIECES[type]["points"]
		p.color = PIECES[type]["color"]
		pieces.append(p)
	for attempt in 20:   # re-scatter in the unlikely case it lands solved
		_scatter()
		if _find_match() == "":
			break
	dragged = null
	selected = null
	is_solved = false
	queue_redraw()


## Spread the pieces over a 3 x 2 set of regions with random turns and a little jitter.
func _scatter() -> void:
	var slots: Array[Vector2i] = []
	for r in 2:
		for c in 3:
			slots.append(Vector2i(int((c + 0.5) * cols / 3.0), int((r + 0.5) * rows / 2.0)))
	slots.shuffle()
	for i in pieces.size():
		var p := pieces[i]
		p.rot = randi_range(0, 3)
		p.cell = slots[i % slots.size()] + Vector2i(randi_range(-1, 1), randi_range(-1, 1))
		_clamp_into_board(p)


# ---------------------------------------------------------------- input

func _gui_input(event: InputEvent) -> void:
	if is_solved:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var p := _pick(mb.position)
				if p:
					dragged = p
					selected = p
					grab_offset = Vector2(p.cell) * cell_px - mb.position
					pieces.erase(p)
					pieces.append(p)   # bring to front
					queue_redraw()
			elif dragged:
				dragged = null
				queue_redraw()
				_check()
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var t: Piece = dragged if dragged else _pick(mb.position)
			if t:
				_rotate(t, -1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else 1)
	elif event is InputEventMouseMotion and dragged:
		var m := event as InputEventMouseMotion
		var target := (m.position + grab_offset) / float(cell_px)
		dragged.cell = Vector2i(roundi(target.x), roundi(target.y))
		_clamp_into_board(dragged)
		queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	if is_solved or not visible or selected == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_E:
			_rotate(selected, 1)
		elif event.keycode == KEY_Q:
			_rotate(selected, -1)


func _rotate(p: Piece, dir: int) -> void:
	p.rot = posmod(p.rot + dir, 4)
	_clamp_into_board(p)
	queue_redraw()
	if p != dragged:
		_check()


func _pick(at: Vector2) -> Piece:
	for i in range(pieces.size() - 1, -1, -1):
		var pts := pieces[i].world_points()
		for j in pts.size() - 1:
			var a := Vector2(pts[j]) * cell_px
			var b := Vector2(pts[j + 1]) * cell_px
			if Geometry2D.get_closest_point_to_segment(at, a, b).distance_to(at) <= grab_radius:
				return pieces[i]
	return null


## Keep every point of the piece inside the board by shifting its pivot.
func _clamp_into_board(p: Piece) -> void:
	var pts := p.world_points()
	var lo := pts[0]
	var hi := pts[0]
	for w in pts:
		lo = Vector2i(mini(lo.x, w.x), mini(lo.y, w.y))
		hi = Vector2i(maxi(hi.x, w.x), maxi(hi.y, w.y))
	var shift := Vector2i.ZERO
	if lo.x < 0:
		shift.x = -lo.x
	elif hi.x > cols:
		shift.x = cols - hi.x
	if lo.y < 0:
		shift.y = -lo.y
	elif hi.y > rows:
		shift.y = rows - hi.y
	p.cell += shift


# ---------------------------------------------------------------- geometry helpers

static func rotated(v: Vector2i, turns: int) -> Vector2i:
	var r := v
	for i in posmod(turns, 4):
		r = Vector2i(-r.y, r.x)   # 90 degrees clockwise with y pointing down
	return r


## Sorted endpoints so a segment looks the same whichever way it was drawn.
static func _canon(p: Vector2i, q: Vector2i) -> Vector4i:
	if p.x > q.x or (p.x == q.x and p.y > q.y):
		var t := p
		p = q
		q = t
	return Vector4i(p.x, p.y, q.x, q.y)


## Cut a polyline into length-1 segments (straight steps or diagonal steps).
static func _unit_segments(points: Array) -> Array:
	var out: Array = []
	for i in points.size() - 1:
		var a: Vector2i = points[i]
		var b: Vector2i = points[i + 1]
		var d := b - a
		var step := Vector2i(signi(d.x), signi(d.y))
		for k in maxi(absi(d.x), absi(d.y)):
			var p := a + step * k
			out.append(_canon(p, p + step))
	return out


func _object_segments(obj: Dictionary) -> Array:
	var out: Array = []
	for pl in obj["pieces"]:
		var pts: Array = []
		for lp in PIECES[pl[0]]["points"]:
			pts.append((pl[1] as Vector2i) + rotated(lp, pl[2]))
		out.append_array(_unit_segments(pts))
	return out


# ---------------------------------------------------------------- solving

func _check() -> void:
	var match_name := _find_match()
	if match_name != "":
		is_solved = true
		queue_redraw()
		solution_matched.emit(match_name)
		solved.emit()


## Name of the first object the board currently forms, or "".
func _find_match() -> String:
	var board := {}
	for p in pieces:
		for s in _unit_segments(p.world_points()):
			board[s] = true
	for o in object_segments:
		if _forms_object(o["segs"], board):
			return o["name"]
	return ""


## True if the object's lines, shifted by some offset, are all present on the board.
func _forms_object(segs: Array, board: Dictionary) -> bool:
	var first: Vector4i = segs[0]
	for key in board:
		var k: Vector4i = key
		if k.z - k.x != first.z - first.x or k.w - k.y != first.w - first.y:
			continue
		var t := Vector2i(k.x - first.x, k.y - first.y)
		var ok := true
		for s in segs:
			var sv: Vector4i = s
			if not board.has(Vector4i(sv.x + t.x, sv.y + t.y, sv.z + t.x, sv.w + t.y)):
				ok = false
				break
		if ok:
			return true
	return false


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), background_color)
	for x in cols + 1:
		for y in rows + 1:
			draw_circle(Vector2(x, y) * cell_px, 1.5, dot_color)

	if debug_ghost_object >= 0 and debug_ghost_object < object_segments.size():
		_draw_ghost(object_segments[debug_ghost_object]["segs"])

	for p in pieces:
		var col: Color = p.color
		if p == dragged or p == selected:
			col = col.lerp(highlight_color, 0.5)
		var pts := PackedVector2Array()
		for w in p.world_points():
			pts.append(Vector2(w) * cell_px)
		draw_polyline(pts, col, line_width, true)
		for v in pts:
			draw_circle(v, line_width * 0.5, col)


func _draw_ghost(segs: Array) -> void:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for s in segs:
		var sv: Vector4i = s
		lo = lo.min(Vector2(sv.x, sv.y)).min(Vector2(sv.z, sv.w))
		hi = hi.max(Vector2(sv.x, sv.y)).max(Vector2(sv.z, sv.w))
	var offset := size * 0.5 - (lo + hi) * 0.5 * cell_px
	for s in segs:
		var sv: Vector4i = s
		draw_line(Vector2(sv.x, sv.y) * cell_px + offset, Vector2(sv.z, sv.w) * cell_px + offset,
				Color(1, 1, 1, 0.15), 2.0)
