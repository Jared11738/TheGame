extends CharacterBody2D

@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D

var speed= 75
var player_chase = false
var player= null


func _physics_process(delta):
	if player_chase:
		position += (player.position - position)/speed
		
		if (player.position.x - position.x)<0:
				if((player.position.y - position.y) >( player.position.x - position.x)) :
					$AnimatedSprite2D.play("walk left")
				
				else:
					$AnimatedSprite2D.play("walk up")
					
		else:
			if((player.position.y - position.y) >( player.position.x - position.x)) :
				$AnimatedSprite2D.play("walk down")
				
			else:
				$AnimatedSprite2D.play("walk right")
				

func _on_detection_area_body_entered(body: Node2D) -> void:
	player = body
	player_chase=true

func _on_detection_area_body_exited(body: Node2D) -> void:
	player=null
	player_chase=false
