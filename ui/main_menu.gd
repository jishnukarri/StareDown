extends Control

const GAME_SCENE := "res://scenes/main.tscn"

@onready var play_button: Button = %PlayButton
@onready var quit_button: Button = %QuitButton
@onready var controller_hint: Node = %ControllerHint


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	play_button.pressed.connect(_on_play_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	Globals.input_device_changed.connect(_update_hint)
	_update_hint()
	play_button.grab_focus()  # keyboard / controller can navigate immediately


func _on_play_pressed() -> void:
	Globals.reset_progress()
	get_tree().change_scene_to_file(GAME_SCENE)


func _on_quit_pressed() -> void:
	get_tree().quit()


func _update_hint() -> void:
	var label := InputPrompts.joy_label(&"ui_accept")
	if Globals.using_controller and label != "":
		controller_hint.show_prompt(label, "select")
	else:
		controller_hint.hide_prompt()
