extends CharacterBody2D

class_name Player
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var interaction_timer: Timer = $interactionTimer

const SPEED = 400.0

var lastDirection: Vector2
var currentCollider: Node2D

func player():
	pass

func _ready():
	NavigationManager.on_trigger_player_spawn.connect(_on_spawn)

	
func _on_spawn(position:Vector2, direction: String):
	global_position=position

func _enter_tree() -> void:
	set_multiplayer_authority(name.to_int())

func _physics_process(_delta: float) -> void:
	if !is_multiplayer_authority(): return
	
	var direction := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if direction:
		velocity = direction * SPEED
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		velocity.y = move_toward(velocity.y, 0, SPEED)

	var isColliding = move_and_slide()
	
	if isColliding and direction:
		if interaction_timer.is_stopped():
			interaction_timer.start()
		currentCollider = get_last_slide_collision().get_collider()
	else:
		interaction_timer.stop()

	_set_animation(direction)

	if direction:
		lastDirection = direction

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
		
		
		
