extends CharacterBody2D

class_name Player
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_timer: Timer = $interactionTimer

const SPEED = 400.0
## How hard walking into a ball kicks it (applied every physics frame of contact).
const PUSH_IMPULSE = 14.0

var lastDirection: Vector2
var currentCollider: Node2D

## Set by puzzle triggers while a puzzle is open, so the player stands still
## without the whole game being paused (the other player keeps moving).
var input_locked: bool = false

func player():
	pass

func _ready():
	NavigationManager.on_trigger_player_spawn.connect(_on_spawn)
	_move_to_side_spawn.call_deferred()


## Which side of the world this player belongs to: the host (peer 1) is side 0
## (Side A), everyone else is side 1 (Side B). Every machine works this out the
## same way from the node's name, so nothing has to be sent over the network.
func get_side() -> int:
	return 0 if name.to_int() == 1 else 1


## In the two-sided world each side has a Marker2D in the group "side_spawn_0"
## or "side_spawn_1". Scenes without those markers (the old single room) are
## left alone.
func _move_to_side_spawn() -> void:
	var marker := get_tree().get_first_node_in_group("side_spawn_%d" % get_side()) as Node2D
	if marker != null:
		global_position = marker.global_position


func _on_spawn(position:Vector2, direction: String):
	global_position=position

func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())

func _physics_process(_delta: float) -> void:
	if !is_multiplayer_authority(): return
	
	var direction := Vector2.ZERO
	if not input_locked:
		direction = Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction:
		velocity = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.y = move_toward(velocity.y, 0, SPEED)

	var isColliding = move_and_slide()
	_push_balls()
	
	if isColliding and direction:
		if interaction_timer.is_stopped():
			interaction_timer.start()
		currentCollider = get_last_slide_collision().get_collider()
	else:
		interaction_timer.stop()

	_set_animation(direction)

	if direction:
		lastDirection = direction

## A CharacterBody2D does not move physics bodies by itself, so shove any ball
## we ran into away from us.
func _push_balls() -> void:
	for i in get_slide_collision_count():
		var hit := get_slide_collision(i)
		var ball := hit.get_collider() as RigidBody2D
		if ball != null:
			ball.apply_central_impulse(-hit.get_normal() * PUSH_IMPULSE)


func _set_animation(direction):
	if velocity.length() > 0:
		velocity = velocity.normalized() * SPEED
		$AnimatedSprite2D.play()
	else:
		$AnimatedSprite2D.stop()

	if direction.x > 0:
		animated_sprite_2d.flip_h = false
	elif direction.x < 0:
		animated_sprite_2d.flip_h = true


	if direction:
		if direction.y > 0:
			animated_sprite_2d.play("foreward walk")
		elif direction.y < 0:
			animated_sprite_2d.play("up walk")
		elif direction.x != 0:
			animated_sprite_2d.play("left walk")
	


func _on_interaction_timer_timeout() -> void:
	if currentCollider is Block:
		currentCollider.push_block(lastDirection)
		
		
		
