extends CanvasLayer
## Pause menu. process_mode is Always (set in the scene) so it keeps working while the tree is paused.

const MAIN_MENU_SCENE := "res://ui/main_menu.tscn"

@onready var resume_button: Button = %ResumeButton
@onready var quality_button: Button = %QualityButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var quit_button: Button = %QuitButton
@onready var controller_hint: Node = %ControllerHint


func _ready() -> void:
	hide()
	resume_button.pressed.connect(close)
	quality_button.pressed.connect(Quality.cycle)
	Quality.changed.connect(_refresh_quality_text)
	_refresh_quality_text()
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(get_tree().quit)
	Globals.input_device_changed.connect(_update_hint)


func _unhandled_input(event: InputEvent) -> void:
	if Globals.dying or Globals.won or Globals.intro_open:
		return
	if event.is_action_pressed("pause"):  # Esc or controller Start
		toggle()
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):  # controller B also closes it
		close()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	_update_hint()
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	resume_button.grab_focus()


func close() -> void:
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _update_hint() -> void:
	var label := InputPrompts.current_label(&"ui_accept")
	if label != "":
		controller_hint.show_prompt(label, "select")
	else:
		controller_hint.hide_prompt()


func _refresh_quality_text() -> void:
	quality_button.text = "Quality: " + Quality.level_name()
