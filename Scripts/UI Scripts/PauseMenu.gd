extends Control

var paused = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		toggle_pause_menu()

func toggle_pause_menu():
	if paused:
		hide()
		var tutorial_manager := get_tree().get_first_node_in_group("tutorial_manager")
		var tutorial_paused: bool = tutorial_manager != null and tutorial_manager.has_method("is_pausing_game") and bool(tutorial_manager.is_pausing_game())
		if not tutorial_paused:
			get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		show()
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	paused = !paused


func _on_resume_pressed() -> void:
	toggle_pause_menu()


func _on_options_pressed() -> void:
	pass # Replace with function body.


func _on_quit_pressed() -> void:
	get_tree().quit()
