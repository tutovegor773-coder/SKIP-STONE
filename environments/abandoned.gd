extends Node3D
## Abandoned Lake. Static geometry is baked by tests/lake_bake.gd. Each district
## has separate visibility bounds, shared lighting and one reflective layer.

const SHORE := 1 << 8
const BASE := "res://assets/abandoned/"
const ASSETS := [
	"concrete.png", "g472.png", "branches.png", "mill.res", "wharf.res", "east.res",
	"west.res", "silos.res", "orchard.res", "canopy.res",
]
const MURAL_LEFT := Vector3(-5.09, 3.04, -16.0)
const MURAL_RIGHT := Vector3(-0.43, 5.37, -16.0)

# Camera keys at equal intervals. Pitch, yaw, bank are stored in radians.
# The path looks down at the water, rises past the water tower, then pulls back
# to frame the mural and returns to the shore without a cut.
const EYES := [
	Vector3(1.8, 0.63, -32.4),
	Vector3(2.2, 1.15, -29.8),
	Vector3(2.45, 2.45, -25.1),
	Vector3(2.15, 3.65, -18.8),
	Vector3(1.54, 4.12, -12.4),
	Vector3(0.82, 3.79, -7.3),
	Vector3(0.17, 2.9, -2.3),
	Vector3(0, 1.91, 1.24),
	Vector3(0, 1.58, 2.4),
]
const LOOK := [
	Vector3(-0.39, -0.08, 0.0),
	Vector3(-0.16, -0.23, -0.018),
	Vector3(0.167, -0.35, -0.022),
	Vector3(0.137, -0.19, 0.005),
	Vector3(0.032, 0.1, 0.028),
	Vector3(0.042, 0.37, 0.014),
	Vector3(0.032, 0.206, -0.012),
	Vector3(-0.067, 0.047, -0.004),
	Vector3(-0.108, 0.0, 0.0),
]

var _material: ShaderMaterial
var _canopy: ShaderMaterial

static func _curve(keys: Array, t: float) -> Vector3:
	var x := clampf(t, 0.0, 1.0) * (keys.size() - 1)
	var i := mini(floori(x), keys.size() - 2)
	var a: Vector3 = keys[i]
	var b: Vector3 = keys[i + 1]
	# Mirrored tangents ease to a full stop at the endpoints.
	var prev: Vector3 = b if i == 0 else keys[i - 1]
	var next: Vector3 = a if i + 2 == keys.size() else keys[i + 2]
	return a.cubic_interpolate(b, prev, next, x - i)

static func tour(t: float) -> Transform3D:
	return Transform3D(Basis.from_euler(_curve(LOOK,t)), _curve(EYES,t))

func set_wind(elapsed: float) -> void:
	if _material:
		_material.set_shader_parameter("elapsed", elapsed)
	if _canopy:
		_canopy.set_shader_parameter("elapsed", elapsed)

func update_light(design: Dictionary) -> void:
	for mat in [_material, _canopy]:
		if mat:
			mat.set_shader_parameter("mist", float(design.get("mist", 0.0022)))
			mat.set_shader_parameter("tint", Color(design.get("sun_color", "ffd29c")))
			mat.set_shader_parameter("horizon", Color(design.get("horizon", "ffc691")))
			mat.set_shader_parameter("sunlight", float(design.get("beam", 1.)))

func configure(quality: int, design: Dictionary = {}) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_material = ShaderMaterial.new()
	_material.shader = load("res://shaders/abandoned.gdshader")
	_material.set_shader_parameter("mural", load(BASE + "g472.png"))
	_material.set_shader_parameter("wear", load(BASE + "concrete.png"))
	_material.set_shader_parameter("detail", load("res://assets/world/detail.png"))
	_canopy = ShaderMaterial.new()
	_canopy.shader = load("res://shaders/abandoned_foliage.gdshader")
	_canopy.set_shader_parameter("branches", load(BASE + "branches.png"))
	update_light(design)
	var lod := clampi(quality, 0, 3)
	for file: String in ASSETS:
		if not file.ends_with(".res"):
			continue
		var district := file.get_basename()
		var chunk := MeshInstance3D.new()
		chunk.name = district
		chunk.layers = SHORE
		chunk.mesh = load(BASE + district + ".res")
		chunk.material_override = _canopy if district == "canopy" else _material
		chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod > 0 and district in ["mill","wharf"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if district in ["mill","wharf","orchard","canopy"]:
			chunk.visibility_range_end = 100.0 + lod * 20.0
		add_child(chunk)
