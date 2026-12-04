extends Label

func _ready() -> void:
	Globals.pages_changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	text = "Pages %d/%d" % [Globals.pages_found, Globals.PAGES_TOTAL]
