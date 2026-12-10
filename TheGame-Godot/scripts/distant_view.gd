extends Control
## The sky behind the rooms. Far away, in the top corner, you can see a tiny
## copy of the OTHER player's rooms with a tiny figure walking around in it.
## It is drawn on a CanvasLayer behind the world, so it shows through the empty
## space around the room you are standing in.

## How small the far-away copy is (screen pixels per world pixel).
@export var mini_scale: float = 0.05
## Gap from the top-right corner of the screen.
@export var margin: Vector2 = Vector2(28.0, 16.0)
@export var top_color: Color = Color(0.09, 0.11, 0.24)
@export var bottom_color: Color = Color(0.02, 0.03, 0.07)

var _stars: PackedVector2Array = PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 90:
		_stars.append(Vector2(rng.randf(), rng.randf()))


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_polygon(
		PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]),
		PackedColorArray([top_color, top_color, bottom_color, bottom_color]))
	for s in _stars:
		draw_circle(s * size, 1.2, Color(1, 1, 1, 0.35))
	_draw_far_track()


func _draw_far_track() -> void:
	var local: Player = null
	var partner: Player = null
	for p in get_tree().get_nodes_in_group("player"):
		if p.is_multiplayer_authority():
			local = p as Player
		else:
			partner = p as Player
	var local_side: int = local.get_side() if local != null else 0
	var far_side := 1 - local_side

	var rects: Array[Rect2] = []
	for room in get_tree().get_nodes_in_group("rooms"):
		if (room as PuzzleRoom).side == far_side:
			rects.append((room as PuzzleRoom).get_rect())
	if rects.is_empty():
		return
	rects.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.x < b.position.x)

	var bounds := rects[0]
	for r in rects:
		bounds = bounds.merge(r)
	var mini_size := bounds.size * mini_scale
	var origin := Vector2(size.x - margin.x - mini_size.x, margin.y)

	# a soft haze so it reads as far away
	draw_rect(Rect2(origin - Vector2(12.0, 10.0), mini_size + Vector2(24.0, 20.0)), Color(0.5, 0.6, 1.0, 0.07))
	var previous := Rect2()
	for i in rects.size():
		var mr := Rect2(origin + (rects[i].position - bounds.position) * mini_scale, rects[i].size * mini_scale)
		draw_rect(mr, Color(0.30, 0.36, 0.55, 0.9))
		draw_rect(mr, Color(0.70, 0.80, 1.0, 0.8), false, 1.0)
		if i > 0:
			draw_line(previous.get_center() + Vector2(previous.size.x * 0.5, 0.0),
					mr.get_center() - Vector2(mr.size.x * 0.5, 0.0), Color(0.70, 0.80, 1.0, 0.8), 1.0)
		previous = mr

	if partner != null:
		_draw_tiny_player(partner, origin + (partner.global_position - bounds.position) * mini_scale)


func _draw_tiny_player(player: Player, feet: Vector2) -> void:
	draw_circle(feet + Vector2(0.0, -6.0), 8.0, Color(1.0, 0.95, 0.7, 0.14))
	var sprite: AnimatedSprite2D = player.animated_sprite_2d
	var texture: Texture2D = null
	if sprite != null and sprite.sprite_frames != null:
		texture = sprite.sprite_frames.get_frame_texture(sprite.animation, sprite.frame)
	if texture == null:
		draw_circle(feet + Vector2(0.0, -4.0), 3.0, Color.WHITE)
		return
	var tiny := 10.0 * mini_scale   # the real sprite is drawn at 10x
	var tex_size := texture.get_size() * tiny
	draw_texture_rect(texture, Rect2(feet - Vector2(tex_size.x * 0.5, tex_size.y), tex_size), false)
