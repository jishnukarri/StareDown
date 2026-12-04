class_name AtmosphereSettings
extends Resource

@export_group("Ambient light")
@export var ambient_color := Color(0.06, 0.09, 0.08)  # near black, cool green for damp stone
@export_range(0.0, 2.0, 0.01) var ambient_energy := 0.25

@export_group("Fog")
@export var fog_color := Color(0.09, 0.12, 0.11)      # Low/Medium: dark greenish grey, also hides the camera far plane
@export_range(0.0, 0.2, 0.001) var depth_fog_density := 0.05    # Low/Medium: fades distance to black
@export var high_fog_color := Color(0.30, 0.36, 0.33)  # High: the original thin greenish-grey fog
@export_range(0.0, 0.2, 0.001) var high_depth_fog_density := 0.035
@export var use_volumetric_fog := true                 # High on Forward+ only: ignored by Compatibility (web)
@export_range(0.0, 0.5, 0.001) var volumetric_density := 0.03   # makes the torch beam visible
@export var volumetric_length := 40.0

@export_group("Look")
@export_range(0.1, 2.0, 0.01) var exposure := 0.8
@export_range(0.0, 2.0, 0.01) var glow_intensity := 0.5
@export_range(0.0, 1.0, 0.01) var glow_bloom := 0.05
@export_range(0.5, 3.0, 0.05) var glow_hdr_threshold := 1.0
