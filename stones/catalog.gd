extends RefCounted

const TUNING = preload("res://resources/balance.tres")
const MINERAL = preload("res://shaders/stone.gdshader")

# Name, mass in grams, glide, lift, stability, depth, thickness, roughness,
# base, matrix, inclusion and band count. Every group of five is one tier.
const TABLE := [
	["Гранит", "Granite", 97, 0.66, 0.69, 0.78, 0.735, 0.304, 0.52, "4c4a4b", "b6a79b", "efdbbc", 1.0],
	["Графит", "Graphite", 82, 0.83, 0.60, 0.64, 0.811, 0.247, 0.32, "181c24", "596273", "b3bec9", 8.0],
	["Песчаник", "Sandstone", 113, 0.60, 0.64, 0.87, 0.697, 0.353, 0.70, "744429", "d7a773", "ffe3b0", 5.1],
	["Сланец", "Slate", 74, 0.70, 0.88, 0.55, 0.874, 0.195, 0.57, "2b3841", "899591", "bdccc6", 12.0],
	["Базальт", "Basalt", 141, 0.52, 0.67, 0.94, 0.740, 0.412, 0.63, "1c1c23", "53515a", "777c88", 0.8],

	["Молочный кварц", "Milky quartz", 89, 0.75, 0.78, 0.71, 0.756, 0.271, 0.23, "968a84", "f9eee2", "fffaf4", 2.4],
	["Серпентин", "Serpentine", 107, 0.68, 0.75, 0.85, 0.644, 0.318, 0.45, "283730", "89a75a", "d2cc8c", 2.3],
	["Красная яшма", "Red jasper", 128, 0.74, 0.64, 0.91, 0.834, 0.368, 0.33, "511c17", "c15233", "ffc889", 3.8],
	["Кремень", "Flint", 72, 0.91, 0.69, 0.63, 0.637, 0.198, 0.26, "292335", "827487", "f1d9bf", 1.5],
	["Мрамор", "Marble", 101, 0.82, 0.81, 0.62, 0.793, 0.267, 0.31, "776d7a", "eee0d5", "736170", 2.4],

	["Жадеит", "Jadeite", 129, 0.71, 0.86, 0.87, 0.819, 0.288, 0.21, "0b5247", "67cc9b", "c5f8bf", 1.7],
	["Тигровый глаз", "Tiger's eye", 104, 0.87, 0.80, 0.78, 0.689, 0.321, 0.25, "432015", "d58836", "f5ca71", 10.1],
	["Лазурит", "Lapis lazuli", 88, 0.79, 0.94, 0.69, 0.864, 0.236, 0.29, "142d6a", "306cb8", "ffd173", 1.7],
	["Обсидиан", "Obsidian", 67, 0.99, 0.79, 0.56, 0.620, 0.188, 0.13, "090a12", "303044", "828aab", 4.0],
	["Родонит", "Rhodonite", 117, 0.83, 0.75, 0.92, 0.827, 0.330, 0.35, "692b41", "e6959c", "463246", 2.7],

	["Северный лёд", "Polar ice", 68, 0.97, 0.96, 0.67, 0.762, 0.181, 0.17, "19668d", "80d6fc", "c1fdff", 3.0],
	["Солнечный камень", "Sunstone", 114, 0.86, 0.87, 0.91, 0.779, 0.332, 0.23, "943b0d", "ffaa4a", "fff496", 3.5],
	["Аметист", "Amethyst", 96, 0.90, 0.95, 0.80, 0.858, 0.258, 0.22, "3e1751", "ab75da", "edb1ff", 4.1],
	["Малахит", "Malachite", 140, 0.72, 0.92, 0.99, 0.804, 0.334, 0.32, "082f24", "27ae70", "78ffb7", 9.3],
	["Звёздная пыль", "Stardust", 84, 0.96, 0.82, 0.90, 0.641, 0.241, 0.17, "110d21", "373765", "d6d3ff", 1.6],

	["Сердце волны", "Wave heart", 86, 0.99, 0.95, 0.84, 0.789, 0.244, 0.16, "062987", "2187e2", "82f8ff", 4.4],
	["Жар вулкана", "Volcanic fire", 132, 0.96, 0.86, 0.95, 0.695, 0.375, 0.28, "140e11", "5a2825", "ff8027", 2.8],
	["Полярная ночь", "Polar night", 94, 0.90, 0.99, 0.93, 0.882, 0.182, 0.17, "132048", "535cac", "6dffd7", 5.9],
	["Золотая жила", "Mother lode", 126, 0.90, 0.94, 1.0, 0.760, 0.318, 0.25, "211518", "7a4e39", "ffce56", 2.9],
	["Лунная капля", "Moondrop", 79, 1.0, 1.0, 0.81, 0.703, 0.208, 0.12, "485996", "ceadff", "fff9ec", 3.2],
]

static var _noise_map: ImageTexture
static var _mesh_cache := {}

static func stone(id: int) -> Dictionary:
	id = clampi(id, 0, TABLE.size() - 1)
	var row: Array = TABLE[id]
	var tier := floori(id / 5.0)
	return {
		"name": row[0], "en": row[1], "mass": float(row[2]), "speed": row[3],
		"bounce": row[4], "control": row[5], "rarity": tier,
		"price": 0 if id == 0 else TUNING.stone_prices[tier],
		"color": Color.from_string(row[10], Color.WHITE)
	}

# The offset pair in RG packs adjacent Z planes into a single filtered sample.
static func _lattice() -> ImageTexture:
	if _noise_map != null:
		return _noise_map
	var rng := RandomNumberGenerator.new()
	rng.seed = 193513
	var pixels := PackedByteArray()
	pixels.resize(256 * 256 * 2)
	for i in 65536:
		var col := i & 255
		var pair := (((i >> 8) - 17) & 255) * 256 + ((col - 37) & 255)
		var b := rng.randi() & 255
		pixels[2 * i] = b
		pixels[2 * pair + 1] = b
	var img := Image.create_from_data(256, 256, false, Image.FORMAT_RG8, pixels)
	_noise_map = ImageTexture.create_from_image(img)
	return _noise_map

static func model(id: int) -> MeshInstance3D:
	id = clampi(id, 0, TABLE.size() - 1)
	if not _mesh_cache.has(id):
		var row: Array = TABLE[id]
		var material := ShaderMaterial.new()
		material.shader = MINERAL
		material.set_shader_parameter("lattice", _lattice())
		material.set_shader_parameter("ground_color", Color.from_string(row[9], Color.BLACK))
		material.set_shader_parameter("grain_color", Color.from_string(row[10], Color.GRAY))
		material.set_shader_parameter("vein_color", Color.from_string(row[11], Color.WHITE))
		material.set_shader_parameter("bands", float(row[12]))
		material.set_shader_parameter("rough", float(row[8]))
		material.set_shader_parameter("phase", id * 1.237)
		material.set_shader_parameter("glow", maxf(0.0, floorf(id / 5.0) - 2.0) * 0.58)
		var shape := _make_pebble(id)
		shape.surface_set_material(0, material)
		# Browsing the collection doesn't need to pin all 25 meshes.
		if _mesh_cache.size() >= 5:
			_mesh_cache.erase(_mesh_cache.keys()[0])
		_mesh_cache[id] = shape
	var pebble := MeshInstance3D.new()
	pebble.mesh = _mesh_cache[id]
	return pebble

static func _make_pebble(id: int) -> ArrayMesh:
	# Closed, indexed lathe with two poles. Low harmonics control cross-section
	# and asymmetry, coherent wear disorders the profile without a UV seam.
	const SIDES := 64
	const RINGS := 30
	var row: Array = TABLE[id]
	var depth: float = row[6]
	var thickness: float = row[7]
	var seed_phase := float(id) * 1.731
	var erosion := FastNoiseLite.new()
	erosion.seed = 1611 + id * 92
	erosion.frequency = 2.7
	erosion.fractal_octaves = 3
	erosion.fractal_gain = 0.44
	var points := PackedVector3Array()
	var faces := PackedInt32Array()
	var normals := PackedVector3Array()
	points.append(Vector3.DOWN * thickness * 0.5)
	for j in range(1, RINGS + 1):
		var lat := PI * (j / float(RINGS + 1) - 0.5)
		var v := sin(lat)
		var ring := 0.5 * pow(cos(lat), 0.81 + sin(seed_phase) * 0.15)
		for i in SIDES:
			var a := TAU * float(i) / SIDES
			var radius := ring * (1.0 + 0.058 * sin(3.0 * a + seed_phase) + 0.028 * sin(5.0 * a - seed_phase) + 0.032 * cos(2.0 * a))
			var x := radius * cos(a)
			var z := radius * sin(a) * depth
			var y := (v * 0.5 + x * x * 0.18 + sin(seed_phase) * x * z * 0.29) * thickness
			var wear := erosion.get_noise_3d(x, y, z) * ring
			x *= 1.0 + wear * 0.036 + seed_phase * 0.0004 * v
			y += 0.083 * thickness * wear
			z *= 1.0 + (sin(seed_phase) * 0.21 - 0.085) * x + 0.041 * wear
			points.append(Vector3(x, y, z))
	points.append(Vector3.UP * thickness * 0.5)
	var top := points.size() - 1
	for i in SIDES:
		var left := i + 1
		var right := (i + 1) % SIDES + 1
		faces.append_array(PackedInt32Array([0, right, left, top, left + (RINGS - 1) * SIDES, right + (RINGS - 1) * SIDES]))
		for j in RINGS - 1:
			var a := left + j * SIDES
			var b := right + j * SIDES
			faces.append_array(PackedInt32Array([a, b, a + SIDES, b, b + SIDES, a + SIDES]))
	normals.resize(points.size())
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var n := (points[c] - points[a]).cross(points[b] - points[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
