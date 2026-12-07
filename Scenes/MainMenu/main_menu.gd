extends Node3D
@onready var start_game: Button = $MenuUI/VBoxContainer/StartGame
@onready var quit: Button = $MenuUI/VBoxContainer/Quit


func _ready() -> void:
	start_game.pressed.connect(_on_play)
	quit.pressed.connect(_on_quit)

	
	
	
func _on_play() -> void:
	get_tree().change_scene_to_file("res://Assets/Terrain Generation/terrain_generation.tscn")
	
func _on_quit() -> void:
	get_tree().quit()
