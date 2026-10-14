extends CharacterBody2D

class_name Player
const SPEED = 400.0
const JUMP_VELOCITY = -400.0

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D

func _generate_random_hsv_color()->Color:
	return Color.from_hsv(
		randf(),
		randf(),
		randf(),
	)

func player():
	pass
	
func _ready():
	NavigationManager.on_trigger_player_spawn.connect(_on_spawn)
	
func _on_spawn(position:Vector2, direction: String):
	global_position=position

func _process(delta):
	var velocity = Vector2.ZERO # The player's movement vector.
	if Input.is_action_pressed("move_right"):
		velocity.x += 1
	if Input.is_action_pressed("move_left"):
		velocity.x -= 1
	if Input.is_action_pressed("move_down"):
		velocity.y += 1
	if Input.is_action_pressed("move_up"):
		velocity.y -= 1

	if velocity.length() > 0:
		velocity = velocity.normalized() * SPEED
		$AnimatedSprite2D.play()
	else:
		$AnimatedSprite2D.stop()
	
	if velocity.x != 0:
		if velocity.x < 0:
			$AnimatedSprite2D.animation = "side walk"
		elif velocity.x>0:
			$AnimatedSprite2D.animation = "left walk"
	elif velocity.y != 0:
		if velocity.y < 0:
			$AnimatedSprite2D.animation = "up walk"
		elif velocity.y>0:
			$AnimatedSprite2D.animation = "foreward walk"
			
	position += velocity * delta
			
	

	move_and_slide()
