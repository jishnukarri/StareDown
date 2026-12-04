extends CanvasLayer
## Death sequence: freeze, turn to the angel, shake, torch dies, flash, fade to black,
## lines that explain what happened, then wait for the player before restarting.
## The lines live in data/death_lines.tres (a DiaryEntries resource: just an ordered list of text).

@export var lines: DiaryEntries
@export var fade_in := 0.7
@export var hold := 2.2
@export var fade_out := 0.5
@export var black_fade := 1.6
@export var skip_after := 6.0   # seconds into the lines before they can be skipped

@onready var flash: ColorRect = %Flash
@onready var black: ColorRect = %Black
@onready var line_label: Label = %LineLabel
@onready var prompt_label: Label = %PromptLabel

var _running := false
var _skippable := false
var _can_continue := false
var _lines_tween: Tween


func _ready() -> void:
	add_to_group("death_screen")
	hide()
	flash.modulate.a = 0.0
	black.modulate.a = 0.0
	line_label.modulate.a = 0.0
	prompt_label.modulate.a = 0.0


func play(angel: Node3D) -> void:
	if _running:
		return
	_running = true
	Globals.dying = true
	show()
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	if player:
		_freeze(player)
		await _jumpscare(player, angel)
	var t := create_tween()
	t.tween_property(black, "modulate:a", 1.0, black_fade)
	await t.finished
	_start_lines()


func _freeze(player: CharacterBody3D) -> void:
	for f in ["set_physics_process", "set_process", "set_process_input", "set_process_unhandled_input"]:
		player.call(f, false)
	player.velocity = Vector3.ZERO


## Snap toward the angel's face, shake, flash red, torch sputters out.
func _jumpscare(player: CharacterBody3D, angel: Node3D) -> void:
	var cam: Camera3D = player.camera
	var d := (angel.global_position + Vector3(0, 2.4, 0)) - cam.global_position
	var start_yaw := player.rotation.y
	var yaw := atan2(-d.x, -d.z)
	var pitch := clampf(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-80.0), deg_to_rad(80.0))
	var snap := create_tween().set_parallel(true)
	snap.tween_method(func(w: float) -> void: player.rotation.y = lerp_angle(start_yaw, yaw, w), 0.0, 1.0, 0.3)
	snap.tween_property(cam, "rotation:x", pitch, 0.3)
	snap.tween_property(cam, "fov", 55.0, 0.3)

	if player.torch_flicker:
		player.torch_flicker.stress = 1.0
		player.torch_flicker.sputter = true
	Audio.play_at("torch_sputter", cam.global_position, 4.0)

	var shake := create_tween()
	shake.tween_method(func(a: float) -> void:
		cam.h_offset = randf_range(-1.0, 1.0) * 0.08 * a
		cam.v_offset = randf_range(-1.0, 1.0) * 0.08 * a, 1.0, 0.0, 1.1)
	flash.modulate.a = 0.9
	var f := create_tween()
	f.tween_property(flash, "modulate:a", 0.0, 0.25)
	f.tween_property(flash, "modulate:a", 0.6, 0.05)
	f.tween_property(flash, "modulate:a", 0.0, 0.4)

	await get_tree().create_timer(0.9).timeout
	player.flashlight_on = false  # statues can move; the light is gone
	if player.spotlight:
		player.spotlight.visible = false
	await get_tree().create_timer(0.5).timeout


func _start_lines() -> void:
	var all: Array[String] = []
	if lines:
		all.assign(lines.entries)
	all.append("Pages found: %d/%d" % [Globals.pages_found, Globals.PAGES_TOTAL])
	_lines_tween = create_tween()
	for text in all:
		_lines_tween.tween_callback(line_label.set_text.bind(text))
		_lines_tween.tween_property(line_label, "modulate:a", 1.0, fade_in)
		_lines_tween.tween_interval(hold)
		_lines_tween.tween_property(line_label, "modulate:a", 0.0, fade_out)
	_lines_tween.finished.connect(_show_prompt)
	get_tree().create_timer(skip_after).timeout.connect(func() -> void: _skippable = true)


func _show_prompt() -> void:
	_skippable = false
	var key := InputPrompts.joy_label(&"interact") if Globals.using_controller else InputPrompts.key_label(&"interact")
	prompt_label.text = "Press %s to wake up" % (key if key != "" else "interact")
	create_tween().tween_property(prompt_label, "modulate:a", 1.0, 1.0)
	_can_continue = true


func _input(event: InputEvent) -> void:
	if not (_skippable or _can_continue):
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if _can_continue:
			_finish()
		else:
			_lines_tween.kill()
			line_label.modulate.a = 0.0
			_show_prompt()


func _finish() -> void:
	_can_continue = false
	Globals.dying = false
	get_tree().reload_current_scene()
