class_name TutorialEnemy
extends Enemy


func _init() -> void:
	speed = 0.0


func _ready() -> void:
	super._ready()
	if anim_player != null and anim_player.has_animation("IDLE"):
		anim_player.play("IDLE")
