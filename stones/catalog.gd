extends RefCounted

const TUNING = preload("res://resources/balance.tres")
const MINERAL = preload("res://shaders/stone.gdshader")

const GEM = preload("res://shaders/gem.gdshader")
const CUTS := ["prism","brilliant","rose","step","oval","trillion","pyrite","raw"]
# Stable v1 IDs at 0–24. This separate index defines the five mineral sets.
const MINERALS := [25, 26, 0, 4, 27, 2, 3, 8, 28, 9, 13, 29, 30, 31, 32, 18, 12, 11, 33, 34, 17, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 10, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62]
# RU/EN, grams, launch, lift, control, depth, thickness, roughness, palette,
# bands, density (g/cm³), cut, short descriptions.
const TABLE := [
	["Гранит","Granite",97,0.66,0.69,0.78,0.735,0.304,0.52,"4c4a4b","b6a79b","efdbbc",1,2.72,"round","Светлая слюда в плотном граните","Pale mica in compact granite"],
	["Графит","Graphite",82,0.83,0.6,0.64,0.811,0.247,0.32,"181c24","596273","b3bec9",8,2.24,"strata","Тонкие чешуйки с металлическим блеском.","Layers with a metallic sheen."],
	["Песчаник","Sandstone",113,0.6,0.64,0.87,0.697,0.353,0.7,"744429","d7a773","ffe3b0",5.1,2.33,"strata","Тёплые песчаные пласты","Warm bands of compressed sand"],
	["Сланец","Slate",74,0.7,0.88,0.55,0.874,0.195,0.57,"2b3841","899591","bdccc6",12,2.71,"flat","Плоский скол хорошо держит воду","A flat split that skims easily"],
	["Базальт","Basalt",141,0.52,0.67,0.94,0.74,0.412,0.63,"1c1c23","53515a","777c88",0.8,3.02,"rough","Тяжёлый камень с устойчивым полётом","A steady, weighty volcanic stone"],
	["Молочный кварц","Milky quartz",89,0.75,0.78,0.71,0.756,0.271,0.23,"968a84","f9eee2","fffaf4",2.4,2.65,"round","Белые облака микровключений.","Clouds of tiny inclusions."],
	["Серпентин","Serpentine",107,0.68,0.75,0.85,0.644,0.318,0.45,"283730","89a75a","d2cc8c",2.3,2.58,"agate","Узоры напоминают змеиную кожу.","Patterns like snakeskin."],
	["Красная яшма","Red jasper",128,0.74,0.64,0.91,0.834,0.368,0.33,"511c17","c15233","ffc889",3.8,2.63,"rough","Цвет обожжённой земли.","The colour of fired earth."],
	["Кремень","Flint",72,0.91,0.69,0.63,0.637,0.198,0.26,"292335","827487","f1d9bf",1.5,2.61,"rough","Тёмное ядро с меловой коркой","A dark core with a chalky rind"],
	["Мрамор","Marble",101,0.82,0.81,0.62,0.793,0.267,0.31,"776d7a","eee0d5","736170",2.4,2.7,"round","Тонкие дымчатые прожилки","Fine smoky veins"],
	["Жадеит","Jadeite",129,0.71,0.86,0.87,0.819,0.288,0.21,"0b5247","67cc9b","c5f8bf",1.7,3.34,"round","Зелёный окатыш с восковым блеском","A waxy jade pebble"],
	["Тигровый глаз","Tiger's eye",104,0.87,0.8,0.78,0.689,0.321,0.25,"432015","d58836","f5ca71",10.1,2.67,"strata","Скользящий медовый блик","A sliding honey highlight"],
	["Лазурит","Lapis lazuli",88,0.79,0.94,0.69,0.864,0.236,0.29,"142d6a","306cb8","ffd173",1.7,2.74,"rough","Золотые искры в синей породе","Gold flecks in deep blue rock"],
	["Обсидиан","Obsidian",67,0.99,0.79,0.56,0.62,0.188,0.13,"090a12","303044","828aab",4,2.42,"flat","Вулканическое стекло с острым краем","Sharp-edged volcanic glass"],
	["Родонит","Rhodonite",117,0.83,0.75,0.92,0.827,0.33,0.35,"692b41","e6959c","463246",2.7,3.5,"strata","Чёрная сеть на розовом фоне.","Black lace on a pink ground."],
	["Северный лёд","Polar ice",68,0.97,0.96,0.67,0.762,0.181,0.17,"19668d","80d6fc","c1fdff",3,0.91,"opal","Осколок льда с полярной отмели.","A sliver of polar ice."],
	["Солнечный камень","Sunstone",114,0.86,0.87,0.91,0.779,0.332,0.23,"943b0d","ffaa4a","fff496",3.5,2.65,"round","Медные искры в тёплом камне.","Copper flecks in a warm stone."],
	["Аметист","Amethyst",96,0.9,0.95,0.8,0.858,0.258,0.22,"3e1751","ab75da","edb1ff",4.1,2.65,"brilliant","Глубокий фиолетовый павильон","A violet pavilion"],
	["Малахит","Malachite",140,0.72,0.92,0.99,0.804,0.334,0.32,"082f24","27ae70","78ffb7",9.3,3.9,"agate","Кольца тёмной и светлой зелени","Rings of forest and mint green"],
	["Звёздная пыль","Stardust",84,0.96,0.82,0.9,0.641,0.241,0.17,"110d21","373765","d6d3ff",1.6,3.16,"rough","Россыпь звёзд на тёмной корке.","A starry crust."],
	["Сердце волны","Wave heart",86,0.99,0.95,0.84,0.789,0.244,0.16,"062987","2187e2","82f8ff",4.4,2.99,"agate","Память о морских течениях.","A memory of ocean currents."],
	["Жар вулкана","Volcanic fire",132,0.96,0.86,0.95,0.695,0.375,0.28,"140e11","5a2825","ff8027",2.8,3.12,"rough","Базальт с огненными прожилками.","Basalt with fiery veins."],
	["Полярная ночь","Polar night",94,0.9,0.99,0.93,0.882,0.182,0.17,"132048","535cac","6dffd7",5.9,2.9,"opal","Ленты северного сияния.","Ribbons of northern lights."],
	["Золотая жила","Mother lode",126,0.9,0.94,1,0.76,0.318,0.25,"211518","7a4e39","ffce56",2.9,4.21,"strata","Золото в тёмной породе.","A golden seam in dark rock."],
	["Лунная капля","Moondrop",79,1,1,0.81,0.703,0.208,0.12,"485996","ceadff","fff9ec",3.2,2.42,"opal","Холодный жемчужный отлив.","A cold, pearly sheen."],
	["Речная галька","River pebble",76,0.83,0.98,0.76,0.83,0.18,0.51,"434d4d","9fa38c","e2d9be",3,2.62,"round","Сглажена течением, легко подхватывает волну","River worn and quick off a wave"],
	["Плоская морская галька","Flat beach pebble",59,0.89,1,0.74,0.79,0.14,0.37,"364456","808d9b","efe4da",1,2.61,"flat","Тонкий край для длинной серии","A fine edge for long skip chains"],
	["Известняк","Limestone",84,0.75,0.66,0.82,0.86,0.31,0.78,"978f70","e6ddb7","f4f2da",2,2.43,"rough","Матовый скол и светлые поры","Soft pale pores on a matte edge"],
	["Кварцит","Quartzite",111,0.7,0.8,0.73,0.69,0.28,0.38,"6f6366","ead8ce","fff9ec",5,2.65,"rough","Искристый зернистый срез","A sparkling granular fracture"],
	["Горный хрусталь","Rock crystal",70,0.81,0.64,0.72,0.64,0.55,0.12,"577299","e0f9ff","f4ffff",3,2.65,"prism","Прозрачная шестигранная призма","A clear six-sided prism"],
	["Розовый кварц","Rose quartz",83,0.82,0.82,0.8,0.85,0.28,0.16,"8e4f68","ffc0d0","ffe0e4",2,2.65,"round","Молочный розовый кабошон","A milky rose cabochon"],
	["Агат","Agate",92,0.76,0.87,0.89,0.83,0.25,0.15,"523029","f0884c","f8ebd3",13,2.6,"agate","Концентрические полосы халцедона","Nested chalcedony bands"],
	["Яшма","Jasper",114,0.67,0.71,0.94,0.77,0.35,0.52,"481e13","bc6241","eeb987",4,2.64,"rough","Охристый камень с мелкими пятнами","Spotted ochre stone"],
	["Нефрит","Nephrite",120,0.69,0.83,0.96,0.83,0.32,0.28,"123125","6eb780","ccf5b0",2,3.02,"round","Лесной оттенок и восковой блеск","Forest green with a waxy sheen"],
	["Сердолик","Carnelian",88,0.9,0.8,0.65,0.71,0.24,0.21,"822b0f","f67d32","ffde93",4,2.61,"agate","Огненные полупрозрачные слои","Layers of translucent ember"],
	["Бирюза","Turquoise",68,0.93,0.88,0.59,0.82,0.26,0.26,"056067","4ce1df","5f4528",5,2.73,"round","Медовая сетка на бирюзовой корке","Honey matrix over turquoise"],
	["Лунный камень","Moonstone",87,0.79,0.91,0.7,0.74,0.23,0.13,"8c93aa","e9e9ff","94e6ff",3,2.57,"opal","Голубая дымка под белой поверхностью","Blue haze below a pale surface"],
	["Лабрадорит","Labradorite",126,0.74,0.8,0.9,0.81,0.32,0.24,"142337","285f79","65e6ca",4,2.69,"opal","Вспышки северного сияния","Flashes of aurora"],
	["Гранат","Garnet",142,0.62,0.57,0.95,0.92,0.54,0.14,"270716","d42c42","ff8767",2,3.84,"rose","Густой винный цвет на гранях","Wine red rose facets"],
	["Топаз","Topaz",87,0.91,0.69,0.77,0.68,0.45,0.09,"82521a","ffd377","fff1be",2,3.53,"step","Ступенчатая огранка цвета солнца","Sunlit step cut"],
	["Аквамарин","Aquamarine",72,0.97,0.72,0.62,0.67,0.48,0.07,"125d86","72e9fa","e4ffff",3,2.71,"step","Лёд и море в одной капле","Glacial sea blue"],
	["Цитрин","Citrine",79,0.89,0.75,0.73,0.83,0.38,0.09,"b1430b","ffb420","fff193",2,2.65,"oval","Солнечный камень с медовым ядром","Honey at the heart of a golden oval"],
	["Турмалин","Tourmaline",81,0.8,0.62,0.87,0.61,0.49,0.1,"132f37","28cf86","ff6ba1",4,3.11,"prism","Призма с розово-зелёной осью","Pink and green prism"],
	["Опал","Opal",64,0.84,0.88,0.66,0.86,0.28,0.13,"6e99ae","ecfffa","f8b05f",1,2.12,"opal","Точки огня в молочной глубине","Fire pinpoints in milky depths"],
	["Изумруд","Emerald",98,0.86,0.72,0.85,0.72,0.49,0.09,"023523","00cb79","bbffcf",4,2.76,"step","Восьмиугольная зелёная ступень","An octagonal green step"],
	["Рубин","Ruby",112,0.83,0.66,0.91,0.86,0.51,0.08,"4e0016","ff1544","ffbdce",3,4.02,"oval","Малиновый овал с яркой кромкой","A sharp rim around a crimson oval"],
	["Сапфир","Sapphire",134,0.78,0.67,0.92,0.94,0.53,0.07,"040f6c","226afa","88d2ff",2,3.99,"brilliant","Звёздный блеск синего купола","A star of sapphire blue"],
	["Александрит","Alexandrite",91,0.9,0.74,0.7,0.71,0.4,0.08,"153e53","57df9d","fc439b",5,3.71,"rose","Меняет оттенок при повороте","Shifts colour as it turns"],
	["Танзанит","Tanzanite",85,0.92,0.68,0.77,0.82,0.52,0.11,"2d0b72","7951fe","64acfb",2,3.35,"trillion","Лиловый треугольник","A lilac trillion cut"],
	["Чёрный опал","Black opal",77,0.92,0.83,0.74,0.66,0.28,0.08,"060b25","152e4e","2af9c1",2,2.14,"opal","Яркие вспышки в тёмной породе","Bright sparks against midnight"],
	["Шпинель","Spinel",83,0.85,0.65,0.8,0.91,0.45,0.12,"520b3a","fc4282","ffa396",1,3.6,"rose","Розовая розетка из мелких граней","A pink rosette of fine facets"],
	["Пирит","Pyrite",142,0.61,0.53,0.99,0.84,0.62,0.24,"51432b","dabc61","fff1a7",6,5.01,"pyrite","Латунные ступени и плоскости","Brassy steps and plateaus"],
	["Метеорит","Meteorite",168,0.59,0.51,0.99,0.74,0.48,0.66,"101218","716d69","ccaf95",1,4.32,"rough","Корка плавления с лунками","A pitted fusion crust"],
	["Необработанный алмаз","Rough diamond",74,0.78,0.58,0.81,0.89,0.69,0.2,"65869b","c3efff","fafcff",2,3.52,"raw","Природный восьмигранник","An unpolished octahedron"],
	["Огранённый бриллиант","Brilliant diamond",93,0.9,0.69,0.86,0.98,0.58,0.04,"597eb5","f5fcff","fbfeff",1,3.52,"brilliant","Корона из сверкающих граней","A bright crown of facets"],
	["Чёрный алмаз","Black diamond",115,0.79,0.66,0.9,0.94,0.51,0.09,"000209","283043","99b6d2",1,3.51,"rose","Серебристые кромки на чёрном","Silver edges over carbon black"],
	["Голубой алмаз","Blue diamond",79,0.97,0.7,0.69,0.86,0.54,0.05,"072a98","22b9ff","e0ffff",1,3.52,"brilliant","Холодные вспышки внутри камня","Cold flashes within the crown"],
	["Розовый алмаз","Pink diamond",67,0.94,0.68,0.76,0.71,0.46,0.05,"a03769","ff82cb","fff1f6",2,3.52,"oval","Розовые грани в форме овала","Blush facets on an oval cut"],
	["Красный алмаз","Red diamond",91,0.88,0.72,0.82,0.81,0.47,0.04,"66050f","ef1022","ffb48c",2,3.52,"trillion","Редкая красная огранка","A cherry red trillion cut"],
	["Жёлтый алмаз","Yellow diamond",99,0.89,0.66,0.85,0.87,0.56,0.07,"855607","ffe23e","fffbd2",3,3.52,"step","Канареечный свет ступеней","Canary fire in stepped facets"],
	["Золотой самородок","Gold nugget",176,0.57,0.48,0.96,0.72,0.45,0.33,"80500d","ffd34e","fff394",4,19.3,"nugget","Мягкие вмятины чистого металла","Dented, sunlit metal"],
	["Платиновый самородок","Platinum nugget",188,0.55,0.46,0.99,0.78,0.48,0.29,"4f5560","d1cacc","f5fcff",3,21.4,"nugget","Тяжёлый окатыш с серебряной коркой","Heavy metal with a silvery crust"],
	["Космический кристалл","Cosmic crystal",86,0.96,0.81,0.63,0.65,0.55,0.05,"1b105b","993cea","2afff3",5,3.21,"prism","Звёздные включения в сиреневом ядре","Starlight in a violet core"],
]

static var _noise_map: ImageTexture
static var _mesh_cache := {}

static func is_mineral(id: int) -> bool:
	return id in MINERALS

static func stone(id: int) -> Dictionary:
	id = clampi(id, 0, TABLE.size() - 1)
	var row: Array = TABLE[id]
	var slot := MINERALS.find(id)
	var tier := floori(id / 5.0) if slot < 0 else floori(slot / 10.0)
	var flat := clampf(1.0 - float(row[7]) / sqrt(float(row[6])), 0.1, 0.96)
	var drag := clampf(0.5 * float(row[8]) + 0.45 * (1.0 - flat) + 0.05, 0.05, 1.0)
	var glide := clampf(0.54 * flat + 0.31 * (1.0 - drag) + 0.15 * float(row[5]), 0.0, 1.0)
	var size := pow(6.0 * float(row[2]) / (PI * float(row[6]) * float(row[7]) * float(row[13])), 1.0 / 3.0)
	return {
		"id": id, "name": row[0], "en": row[1], "mass": float(row[2]), "speed": float(row[3]),
		"bounce": float(row[4]), "control": float(row[5]), "rarity": tier,
		"price": 0 if id == 0 else TUNING.stone_prices[tier],
		"color": Color.from_string(row[10], Color.WHITE),
		"density": float(row[13]), "flatness": flat, "size": size,
		"water_drag": drag, "glide": glide, "diamond": slot >= 40 and slot < 47,
		"description": row[15], "description_en": row[16]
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
		var form: String = row[14]
		var faceted := form in CUTS
		material.shader = GEM if faceted else MINERAL
		material.set_shader_parameter("metal", form in ["nugget","pyrite"])
		if not faceted:
			material.set_shader_parameter("agate", form == "agate")
			material.set_shader_parameter("iridescent", form == "opal")
		material.set_shader_parameter("lattice", _lattice())
		material.set_shader_parameter("ground_color", Color.from_string(row[9], Color.BLACK))
		material.set_shader_parameter("grain_color", Color.from_string(row[10], Color.GRAY))
		material.set_shader_parameter("vein_color", Color.from_string(row[11], Color.WHITE))
		material.set_shader_parameter("bands", float(row[12]))
		material.set_shader_parameter("rough", float(row[8]))
		material.set_shader_parameter("phase", id * 1.237)
		material.set_shader_parameter("glow", maxf(0.0, floorf(id / 5.0) - 2.0) * 0.48 if id < 25 else (0.65 if id == 62 else 0.0))
		var shape := _cut(row, id) if faceted else _make_pebble(id)
		shape.surface_set_material(0, material)
		# Browsing the collection doesn't need to pin all meshes.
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
	var relief := 1.0
	if row[14] == "rough":
		relief = 2.1
	elif row[14] == "nugget":
		relief = 2.45
	erosion.frequency = 2.2 + relief * 0.55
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
			var wear := erosion.get_noise_3d(x, y, z) * ring * relief
			x *= 1.0 + wear * 0.036 + seed_phase * 0.0004 * v
			y += 0.083 * thickness * wear
			z *= 1.0 + (sin(seed_phase) * 0.21 - 0.085) * x + 0.041 * wear
			points.append(Vector3(x, y, z) * (1.0 + wear * (0.18 if row[14]=="nugget" else 0.098)))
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


# Each closed ring is specified as (radius, elevation). Duplicating the
# corners preserves discontinuous normals across the crown and pavilion.
static func _cut(row: Array, id: int) -> ArrayMesh:
	var kind: String = row[14]
	var sections := [Vector2(0.27,-0.79),Vector2(0.58,-0.46),Vector2(0.96,-0.08),Vector2(1.0,0.04),Vector2(0.98,0.16),Vector2(0.79,0.56),Vector2(0.56,0.89)]
	var edges := 8 + id % 3
	var sides := edges * 2
	var exponent := 1.0
	var twist := 0.39
	var top := 0.89
	match kind:
		"step","pyrite":
			exponent = 0.46 if kind == "step" else 0.26
			sides = 16
			twist = 0.0
			sections = [Vector2(0.32,-0.94),Vector2(0.68,-0.6),Vector2(0.9,-0.28),Vector2(1,0),Vector2(0.99,0.24),Vector2(0.89,0.49),Vector2(0.75,0.67),Vector2(0.59,0.85)]
			top = 0.85
		"rose","raw":
			top = 1.0
			sections = [Vector2(0.35,-0.92),Vector2(0.76,-0.73),Vector2(0.97,-0.38),Vector2(1,-0.12),Vector2(0.89,0.28),Vector2(0.68,0.6),Vector2(0.4,0.85)]
		"trillion":
			sides = 18
			edges = 3
		"prism":
			sides = 12
			twist = 0.1
			sections = [Vector2(0.5,-0.88),Vector2(0.81,-0.76),Vector2(0.95,-0.48),Vector2(1,-0.12),Vector2(1,0.26),Vector2(0.97,0.53),Vector2(0.73,0.79),Vector2(0.42,0.9)]
			top = 1
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var prev := PackedVector3Array([Vector3.DOWN * float(row[7]) * 0.5])
	for j in sections.size()+1:
		var cur := PackedVector3Array()
		if j == sections.size():
			cur.append(Vector3.UP * top * float(row[7]) * 0.5)
		else:
			var section: Vector2 = sections[j]
			for i in sides:
				var a := (i + (j % 2)*twist)*TAU/sides
				var x := cos(a)
				var z := sin(a)
				var r := section.x
				if kind == "trillion" or kind == "prism":
					var period := TAU/(3 if kind == "trillion" else 6)
					r *= pow(cos(period/2)/cos(fposmod(a,period)-period/2),0.72)
				if kind == "raw" or kind == "prism":
					r *= 1.0 + 0.13*sin(3*a+id*0.4) + 0.05*cos(5*a+j*0.5)
				cur.append(Vector3(signf(x)*pow(absf(x),exponent)*r,section.y*float(row[7]),signf(z)*pow(absf(z),exponent)*float(row[6])*r)*0.5)
		for i in sides:
			var a := prev[i % prev.size()]
			var b := prev[(i+1) % prev.size()]
			var c := cur[i % cur.size()]
			var d := cur[(i+1) % cur.size()]
			if prev.size()>1: _facet(a,b,c,vertices,normals,indices)
			if cur.size()>1: _facet(b,d,c,vertices,normals,indices)
		prev = cur
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func _facet(a:Vector3,b:Vector3,c:Vector3,vertices:PackedVector3Array,normals:PackedVector3Array,indices:PackedInt32Array) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.dot(a+b+c)<0:
		var swap := b
		b = c
		c = swap
		n = -n
	for p in [a,b,c]:
		indices.append(vertices.size())
		vertices.append(p)
		normals.append(n)
