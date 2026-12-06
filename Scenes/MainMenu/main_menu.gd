extends Node3D
@onready var start_game: Button = $MenuUI/VBoxContainer/StartGame
@onready var quit: Button = $MenuUI/VBoxContainer/Quit

@onready var main_buttons: VBoxContainer = $MenuUI/VBoxContainer
@onready var difficulty_menu: VBoxContainer = $MenuUI/DifficultyMenu


func _ready() -> void:
	start_game.pressed.connect(_on_play)
	quit.pressed.connect(_on_quit)

	$MenuUI/DifficultyMenu/Easy.pressed.connect(start.bind("easy", 1))
	$MenuUI/DifficultyMenu/Normal.pressed.connect(start.bind("normal", 2))
	$MenuUI/DifficultyMenu/Hard.pressed.connect(start.bind("hard", 3))
	$MenuUI/DifficultyMenu/Back.pressed.connect(_on_back)


# Start Game: swap the main buttons for the difficulty buttons
func _on_play() -> void:
	main_buttons.visible = false
	difficulty_menu.visible = true


func _on_back() -> void:
	difficulty_menu.visible = false
	main_buttons.visible = true


# remember the difficulty, then load the world (it reads GameSettings when it starts)
func start(difficulty: String, path_count: int) -> void:
	GameSettings.difficulty = difficulty
	GameSettings.path_count = path_count
	get_tree().change_scene_to_file("res://Assets/Terrain Generation/terrain_generation.tscn")


func _on_quit() -> void:
	get_tree().quit()
