extends CanvasLayer
## Paper-style reader for diary entries. The game keeps running while it is open.
## Closes with interact (E / controller A) or ui_cancel (Esc / controller B).
## Handled in _input so the same Esc press never reaches the pause menu.

@export var entries: DiaryEntries

@onready var title_label: Label = %TitleLabel
@onready var text_label: Label = %TextLabel
@onready var hint_label: Label = %HintLabel


func _ready() -> void:
	hide()
	Globals.page_collected.connect(_on_page_collected)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		hide()
		get_viewport().set_input_as_handled()


func _on_page_collected(number: int) -> void:
	title_label.text = "Log %d" % number
	var text := ""
	if entries and number >= 1 and number <= entries.entries.size():
		text = entries.entries[number - 1]
	else:
		push_warning("DiaryReader: no entry for page %d" % number)
	text_label.text = text
	var key := InputPrompts.joy_label(&"interact") if Globals.using_controller else InputPrompts.key_label(&"interact")
	hint_label.text = "Press %s to close" % (key if key != "" else "interact")
	show()
