extends HBoxContainer

@onready var glyph_label: Label = %GlyphLabel
@onready var action_label: Label = %ActionLabel


func _ready() -> void:
	hide()


func show_prompt(button_text: String, action_text: String) -> void:
	glyph_label.text = button_text
	action_label.text = "to " + action_text
	show()


func hide_prompt() -> void:
	hide()
