extends CharacterBody2D

var current_state=IDLE

var is_idle=true
var is_chatting=false

var player
var player_in_chat_zone=false

enum{
	IDLE,
}

func _process(delta):

	if Input.is_action_just_pressed("chat"):
		print("chatting with npc")
		$dialouge.start()
		is_idle=false
		is_chatting=true
		$AnimatedSprite2D.play("talk")
		
		
		
	



func _on_chat_detection_area_body_entered(body: Node2D) -> void:
	if body.has_method("player"):
		player=body
		player_in_chat_zone=true


func _on_chat_detection_area_body_exited(body: Node2D) -> void:
	if body.has_method("player"):
		player_in_chat_zone=false
		
		

func _on_dialouge_dialouge_finish() -> void:
	is_chatting=false
	is_idle=true
	$AnimatedSprite2D.play("idle")
	
