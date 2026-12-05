extends CanvasLayer

const MAIN_MENU_SCENE := "res://ui/main_menu.tscn"

@onready var closing_label: Label = %ClosingLabel
@onready var loops_label: Label = %LoopsLabel
@onready var time_label: Label = %TimeLabel
@onready var bonus_label: Label = %BonusLabel
@onready var main_menu_button: Button = %MainMenuButton
@onready var quit_button: Button = %QuitButton
@onready var controller_hint: Node = %ControllerHint


func _ready() -> void:
	add_to_group("win_screen")
	hide()
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(get_tree().quit)
	Globals.input_device_changed.connect(_update_hint)


func show_win() -> void:
	if Globals.won:
		return
	Globals.won = true
	Globals.playing = false
	closing_label.text = "You got out. This time." if Globals.loop <= 1 else "You got out. How many times have you said that?"
	loops_label.text = "Loops taken: %d" % Globals.loop
	var total := int(Globals.time_played)
	time_label.text = "Time played: %d:%02d" % [total / 60, total % 60]
	bonus_label.text = "Bonus page found: " + ("Yes" if Globals.bonus_page_found else "No")
	_update_hint()
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main_menu_button.grab_focus()


func _on_main_menu_pressed() -> void:
	Globals.won = false
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _update_hint() -> void:
	var label := InputPrompts.current_label(&"ui_accept")
	if label != "":
		controller_hint.show_prompt(label, "select")
	else:
		controller_hint.hide_prompt()
