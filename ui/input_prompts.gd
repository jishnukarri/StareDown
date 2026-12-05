class_name InputPrompts
extends RefCounted

const XBOX := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "Back", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
	JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-Pad Up", JOY_BUTTON_DPAD_DOWN: "D-Pad Down",
	JOY_BUTTON_DPAD_LEFT: "D-Pad Left", JOY_BUTTON_DPAD_RIGHT: "D-Pad Right",
}
const PLAYSTATION := {
	JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
	JOY_BUTTON_BACK: "Share", JOY_BUTTON_GUIDE: "PS", JOY_BUTTON_START: "Options",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_DPAD_UP: "D-Pad Up", JOY_BUTTON_DPAD_DOWN: "D-Pad Down",
	JOY_BUTTON_DPAD_LEFT: "D-Pad Left", JOY_BUTTON_DPAD_RIGHT: "D-Pad Right",
}


static func is_playstation(device: int) -> bool:
	var n := Input.get_joy_name(device).to_lower()
	for key in ["ps3", "ps4", "ps5", "dualshock", "dualsense", "sony", "playstation"]:
		if n.contains(key):
			return true
	return false


## Label of the first controller button bound to `action`, e.g. "A". Empty if there is none.
static func joy_label(action: StringName, device: int = 0) -> String:
	var names := PLAYSTATION if is_playstation(device) else XBOX
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			return names.get(e.button_index, "Button %d" % e.button_index)
	return ""


static func key_label(action: StringName) -> String:
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			var code: int = e.physical_keycode
			if code != 0:
				if DisplayServer.get_name() != "headless" and not OS.has_feature("web"):
					code = DisplayServer.keyboard_get_keycode_from_physical(code)
			else:
				code = e.keycode
			return OS.get_keycode_string(code)
	return ""


static func current_label(action: StringName, device: int = 0) -> String:
	return joy_label(action, device) if Globals.using_controller else key_label(action)
