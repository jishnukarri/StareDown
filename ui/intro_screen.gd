extends CanvasLayer

const OBJECTIVE := "Find the 5 pages. Find the gate. Keep the light on them."

@export var lore: DiaryEntries

@onready var lore_label: Label = %LoreLabel
@onready var begin_button: Button = %BeginButton
@onready var controller_hint: Node = %ControllerHint

var _rows := {}


func _ready() -> void:
	hide()
	for id in ["move", "look", "sprint", "jump", "flashlight", "interact", "map", "pause"]:
		_rows[id] = get_node("%Key_" + id)
	begin_button.pressed.connect(_close)
	Globals.input_device_changed.connect(_refresh)
	if Globals.show_intro:
		Globals.show_intro = false
		_open()


func _open() -> void:
	Globals.intro_open = true
	if lore:
		lore_label.text = "\n\n".join(lore.entries)
	_refresh()
	show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	begin_button.grab_focus()


func _close() -> void:
	Globals.intro_open = false
	hide()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Messages.show_message(OBJECTIVE, 5.0)


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_close()



func _refresh() -> void:
	var pad := Globals.using_controller
	_set_row("move", "Left stick" if pad else _keys(["move_forward", "move_left", "move_back", "move_right"]))
	_set_row("look", "Right stick" if pad else "Mouse")
	for id in ["sprint", "jump", "flashlight", "interact", "map", "pause"]:
		_set_row(id, InputPrompts.current_label(id))
	var accept := InputPrompts.current_label(&"ui_accept")
	if accept != "":
		controller_hint.show_prompt(accept, "begin")
	else:
		controller_hint.hide_prompt()


func _keys(actions: Array) -> String:
	var parts: PackedStringArray = []
	for a in actions:
		parts.append(InputPrompts.key_label(a))
	return " ".join(parts)


func _set_row(id: String, text: String) -> void:
	_rows[id].text = text if text != "" else "-"
