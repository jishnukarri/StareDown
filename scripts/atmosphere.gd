extends WorldEnvironment
## Applies AtmosphereSettings to this node's Environment, and re-applies when the quality changes.

@export var settings: AtmosphereSettings


func _ready() -> void:
	if settings == null:
		settings = AtmosphereSettings.new()
	if environment == null:
		environment = Environment.new()
	var e := environment
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK

	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = settings.ambient_color
	e.ambient_light_energy = settings.ambient_energy

	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = settings.exposure

	e.glow_intensity = settings.glow_intensity
	e.glow_bloom = settings.glow_bloom
	e.glow_hdr_threshold = settings.glow_hdr_threshold

	e.fog_enabled = true
	e.fog_sky_affect = 0.0
	e.volumetric_fog_albedo = settings.high_fog_color
	e.volumetric_fog_density = settings.volumetric_density
	e.volumetric_fog_length = settings.volumetric_length
	e.volumetric_fog_emission = Color.BLACK

	Quality.changed.connect(_apply_quality)
	_apply_quality()


func _apply_quality() -> void:
	var p := Quality.preset()
	var e := environment
	e.glow_enabled = p.glow
	# Full quality keeps the original thin light fog; lower levels use darker, denser fog to hide the shorter draw distance.
	e.fog_light_color = settings.high_fog_color if p.volumetric else settings.fog_color
	e.fog_density = settings.high_depth_fog_density if p.volumetric else settings.depth_fog_density
	# Volumetric fog exists only on Forward+; Compatibility (web) ignores the flag.
	var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
	e.volumetric_fog_enabled = p.volumetric and settings.use_volumetric_fog and forward_plus
