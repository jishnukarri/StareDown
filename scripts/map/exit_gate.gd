extends Node3D
signal unlocked

@export var open_angle := 95.0
@export var open_time := 1.6
@export var glow_color := Color(1.0, 0.8, 0.35)
@export var glow_energy := 1.2
@export var message_cooldown := 2.5

var is_unlocked := false

var _glow_mats: Array[StandardMaterial3D] = []
var _last_message := -99.0

@onready var _blocker_shape: CollisionShape3D = $Blocker/CollisionShape3D
@onready var _trigger: Area3D = $Trigger
@onready var _opening: Node3D = get_node_or_null("Opening")


func _ready() -> void:
	add_to_group("exit_gate")
	_prepare_glow()
	_trigger.body_entered.connect(_on_body_entered)
	Globals.pages_changed.connect(_refresh)
	if Globals.pages_found >= Globals.PAGES_TOTAL:
		unlock(true)


func _refresh() -> void:
	if not is_unlocked and Globals.pages_found >= Globals.PAGES_TOTAL:
		unlock()


func unlock(instant := false) -> void:
	if is_unlocked:
		return
	is_unlocked = true
	_blocker_shape.set_deferred("disabled", true)
	if _opening:
		_opening.visible = true
	_swing(get_node_or_null("Model/LeafL"), -open_angle, instant)
	_swing(get_node_or_null("Model/LeafR"), open_angle, instant)
	_start_glow()
	unlocked.emit()


func _swing(leaf: Node3D, degrees: float, instant: bool) -> void:
	if leaf == null:
		return
	if instant:
		leaf.rotation.y = deg_to_rad(degrees)
	else:
		create_tween().tween_property(leaf, "rotation:y", deg_to_rad(degrees), open_time).set_trans(Tween.TRANS_SINE)


func _prepare_glow() -> void:
	var copies := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi == _opening:
			continue
		for s in mi.mesh.get_surface_count():
			var base := mi.get_active_material(s) as StandardMaterial3D
			if base == null:
				continue
			if not copies.has(base):
				var c: StandardMaterial3D = base.duplicate()
				copies[base] = c
				_glow_mats.append(c)
			mi.set_surface_override_material(s, copies[base])


func _start_glow() -> void:
	if _glow_mats.is_empty():
		return
	for m in _glow_mats:
		m.emission_enabled = true
		m.emission = glow_color
	var set_energy := func(v: float) -> void:
		for m in _glow_mats:
			m.emission_energy_multiplier = v
	var fade := create_tween()
	fade.tween_method(set_energy, 0.0, glow_energy, 1.2)
	fade.finished.connect(func() -> void:
		var pulse := create_tween().set_loops()
		pulse.tween_method(set_energy, glow_energy, glow_energy * 0.55, 1.4)
		pulse.tween_method(set_energy, glow_energy * 0.55, glow_energy, 1.4))


func _on_body_entered(body: Node) -> void:
	if not body.is_in_group("player") or Globals.dying or Globals.won:
		return
	if is_unlocked:
		var win := get_tree().get_first_node_in_group("win_screen")
		if win:
			win.show_win()
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_message >= message_cooldown:
		_last_message = now
		Messages.show_message("The gate won't open. Pages: %d/%d" % [Globals.pages_found, Globals.PAGES_TOTAL])
