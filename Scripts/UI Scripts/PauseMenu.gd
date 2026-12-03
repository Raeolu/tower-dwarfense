extends Control

var paused = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		var lose_screen: Node = get_tree().get_first_node_in_group("lose_screen")
		var lose_showing: bool = lose_screen != null and lose_screen.has_method("is_showing") and bool(lose_screen.call("is_showing"))
		var win_screen: Node = get_tree().get_first_node_in_group("win_screen")
		var win_showing: bool = win_screen != null and win_screen.has_method("is_showing") and bool(win_screen.call("is_showing"))
		if lose_showing or win_showing:
			return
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
