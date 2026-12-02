extends Node3D

## Cobweb GLB has a faint emissive factor. We keep it but dim it, using one shared material copy.
## Lower EMISSION_SCALE for less glow (0 = no glow).
const EMISSION_SCALE := 0.25

static var _fixed: Dictionary = {}  # original Material -> fixed copy

func _ready() -> void:
	for mi in find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		if mesh == null:
			continue
		for s in mesh.get_surface_count():
			var m := mesh.surface_get_material(s)
			if m is StandardMaterial3D:
				if not _fixed.has(m):
					var c: StandardMaterial3D = m.duplicate()
					c.emission_energy_multiplier = m.emission_energy_multiplier * EMISSION_SCALE
					_fixed[m] = c
				(mi as MeshInstance3D).set_surface_override_material(s, _fixed[m])
