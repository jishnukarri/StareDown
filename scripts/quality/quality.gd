extends Node
## Autoload "Quality": Low / Medium / High presets for weak machines (especially web without a GPU).
## Anything that depends on quality listens to `changed` and reads the current preset via `preset()`.

signal changed

enum Level { LOW, MEDIUM, HIGH }
const NAMES := ["Low", "Medium", "High"]
const SAVE_PATH := "user://settings.cfg"

## render_scale: 3D resolution (UI stays sharp). torch_shadows: shadow-casting torch. shadow_atlas: shadow texture size.
## glow: bloom. pickup_lights: how many nearest pickups get a real light. camera_far: draw distance (m).
## prop_range: props/pickups are hidden beyond this (m). volumetric: the full-quality look (thin light fog;
## the volumetric part only exists on Forward+, so web/Compatibility just gets the lighter depth fog).
const PRESETS := [
	{"render_scale": 0.6, "torch_shadows": false, "shadow_atlas": 512, "glow": false, "pickup_lights": 0, "camera_far": 40.0, "prop_range": 32.0, "volumetric": false},
	{"render_scale": 0.75, "torch_shadows": true, "shadow_atlas": 1024, "glow": true, "pickup_lights": 2, "camera_far": 60.0, "prop_range": 48.0, "volumetric": false},
	{"render_scale": 1.0, "torch_shadows": true, "shadow_atlas": 2048, "glow": true, "pickup_lights": 8, "camera_far": 150.0, "prop_range": 90.0, "volumetric": true},
]

var level: int = Level.MEDIUM


func _ready() -> void:
	level = Level.LOW if OS.has_feature("web") else Level.HIGH  # web defaults to Low, desktop/offline to High
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		level = clampi(int(cfg.get_value("graphics", "quality", level)), 0, 2)
	apply()


func preset() -> Dictionary:
	return PRESETS[level]


func level_name() -> String:
	return NAMES[level]


func set_level(new_level: int) -> void:
	level = clampi(new_level, 0, 2)
	apply()
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality", level)
	cfg.save(SAVE_PATH)  # best effort; on web this lives in browser storage


func cycle() -> void:
	set_level((level + 1) % NAMES.size())


func apply() -> void:
	var p := preset()
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR  # the only mode every renderer supports
	vp.scaling_3d_scale = p.render_scale
	vp.positional_shadow_atlas_size = p.shadow_atlas
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false
	for n in get_tree().get_nodes_in_group(&"ranged_geometry"):  # props / pickups follow the draw distance
		(n as GeometryInstance3D).visibility_range_end = p.prop_range
	changed.emit()
