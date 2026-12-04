class_name PerfUtil
extends RefCounted
## Small helpers that make a scene cheaper to render.


## Turns off shadow casting (the torch is the only shadow light, and small props never need to cast)
## and (if `ranged`) hides geometry beyond the current quality's prop range; Quality updates it on change.
static func optimize(root: Node, ranged := false, cast_shadows := false) -> void:
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if ranged:
			gi.add_to_group(&"ranged_geometry")
			gi.visibility_range_end = Quality.preset().prop_range
