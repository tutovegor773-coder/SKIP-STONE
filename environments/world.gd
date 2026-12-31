extends Node3D
## A self-contained, portrait-friendly shoreline, reflected by a clipped layer mask.
## All moving materials use one local clock so that pause freezes waves and effects.

const Forms := preload("res://environments/landforms.gd")
const Palettes := preload("res://materials/palettes.gd")
const HORIZON := preload("res://shaders/horizon.gdshader")
const LANDSCAPE := preload("res://shaders/landscape.gdshader")
const NEEDLES := preload("res://shaders/needles.gdshader")
const LAKE := preload("res://shaders/lake.gdshader")
const SPRAY := preload("res://shaders/spray.gdshader")
const DRIFT := preload("res://shaders/drift.gdshader")
const DETAIL := preload("res://assets/world/detail.png")
const TREE := preload("res://assets/world/spruce.png")
const SHORE := 1 << 8
const RINGS := 4

var elapsed := 0.
var _level := -1
var _key := -1
var _frozen := false
var _design:Dictionary
var _sun:Vector3
var _forms:Forms
var _surface:MeshInstance3D
var _lake:ShaderMaterial
var _leaves:ShaderMaterial
var _meadow:ShaderMaterial
var _weather:ShaderMaterial
var _mirror:SubViewport
var _reflection:Camera3D
var _last_frame := -1.
var _pool: Array[Node3D] = []
var _marks := PackedVector4Array()
var _next := 0
var _wake := Vector4.ZERO

func configure(index:int,quality:int) -> void:
	index = clampi(index,0,4)
	quality = clampi(quality,0,2)
	if index==_key and quality==_level:
		reset_effects()
		return
	for node in get_children():
		remove_child(node)
		node.queue_free()
	_pool.clear()
	_meadow = null
	_leaves = null
	_key = index
	_level = quality
	_design = Palettes.PRESETS[index]
	_sun = _design.sun.normalized()
	_forms = Forms.new(index,quality)
	_light()
	_ground()
	_water()
	_particles()
	reset_effects()
	_last_frame = -1.
	_sync_view()

func set_frozen(value:bool) -> void:
	_frozen = value

func reset_effects() -> void:
	_wake = Vector4.ZERO
	_marks.resize(RINGS)
	_marks.fill(Vector4(0.,0.,-100.,0.))
	for piece in _pool:
		piece.hide()
	_next = 0
	if _lake != null:
		_lake.set_shader_parameter("impact",_marks)
		_lake.set_shader_parameter("wake",_wake)

func splash(pos:Vector3,strength:float,perfect:bool) -> void:
	if _pool.is_empty():
		return
	var energy := clampf(.49+strength*.58,.44,1.3)
	var slot := _pool[_next]
	slot.position = pos
	slot.show()
	for child in slot.get_children():
		var mat:ShaderMaterial = child.material_override
		mat.set_shader_parameter("age",0.)
		mat.set_shader_parameter("force",energy)
		mat.set_shader_parameter("highlight",Color("b1e6ff") if perfect else Color("e4f2ff"))
	_marks[_next] = Vector4(pos.x,pos.z,elapsed,energy)
	_next = (_next+1)%RINGS
	_lake.set_shader_parameter("impact",_marks)

func trail(pos:Vector3) -> void:
	_wake = Vector4(pos.x,pos.z,elapsed,clampf(1.-pos.y*1.6,0.,1.))

func _process(delta:float) -> void:
	if _lake == null or _frozen:
		return
	elapsed += delta
	_sync_view()
	if _leaves: _leaves.set_shader_parameter("wind",elapsed)
	if _meadow: _meadow.set_shader_parameter("wind",elapsed)
	_weather.set_shader_parameter("elapsed",elapsed)
	_lake.set_shader_parameter("elapsed",elapsed)
	if _wake.w>0.:
		_wake.w = move_toward(_wake.w,0.,delta*3.1)
	_lake.set_shader_parameter("wake",_wake)
	for i in _pool.size():
		var slot := _pool[i]
		if slot.visible:
			var age := elapsed-_marks[i].z
			if age>.95:
				slot.hide()
			else:
				for child in slot.get_children():
					child.material_override.set_shader_parameter("age",age)

func _sync_view() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam == _reflection:
		return
	var loc := cam.global_position
	_surface.global_position = Vector3(loc.x,0.,loc.z)
	var bounds := get_viewport().get_visible_rect().size
	var h := mini(int(bounds.y),[320,528,768][_level])
	var size := Vector2i(maxi(64,roundi(h*bounds.x/maxf(1.,bounds.y))),maxi(h,64))
	var mirror := Basis.FLIP_Y
	var reflected := Transform3D(mirror*cam.global_basis*mirror,mirror*loc)
	var moved := not _reflection.global_transform.is_equal_approx(reflected) or _reflection.fov!=cam.fov
	if _last_frame>0. and _mirror.size==size:
		if elapsed-_last_frame<.26 and not moved: return
		if elapsed-_last_frame<[.055,.031,.015][_level]: return
	_mirror.size = size
	_reflection.fov = cam.fov
	_reflection.near = cam.near
	_reflection.far = maxf(cam.far,3200.)
	_reflection.global_transform = reflected
	_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE
	_last_frame = elapsed

func _material(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("detail",DETAIL)
	mat.set_shader_parameter("sun_dir",_sun)
	mat.set_shader_parameter("sun_color",Color(_design.sun_color))
	mat.set_shader_parameter("horizon",Color(_design.horizon))
	mat.set_shader_parameter("rock",Color(_design.rock))
	mat.set_shader_parameter("plants",Color(_design.plants))
	mat.set_shader_parameter("mist",_design.mist)
	mat.set_shader_parameter("snow_line",_design.snow)
	mat.set_shader_parameter("height_scale",.001)
	return mat

func _light() -> void:
	var backdrop := _material(HORIZON)
	backdrop.set_shader_parameter("high_sky",Color(_design.sky))
	backdrop.set_shader_parameter("humidity",_design.humidity)
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = backdrop
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(_design.ambient)
	env.ambient_light_energy = .66
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(_design.sun_color)
	sun.light_energy = 1.69
	sun.shadow_enabled = _level>0
	sun.directional_shadow_max_distance = 23.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_angular_distance = 1.8
	add_child(sun)
	sun.look_at(-(_sun+Vector3.UP*.26),Vector3.UP)

func _mesh(geometry:Mesh, mat:ShaderMaterial, land:=true) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = mat
	mesh.layers = SHORE if land else 1
	mesh.lod_bias = [.54,1.,1.42][_level]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func _instances(geometry:Mesh, transforms:Array[Transform3D], mat:ShaderMaterial, visible_to:float) -> void:
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.use_colors = true
	group.mesh = geometry
	group.instance_count = transforms.size()
	for i in transforms.size():
		group.set_instance_transform(i,transforms[i])
		var value := _forms.rng.randf_range(.53,1.16)
		group.set_instance_color(i,Color(value*.96,value,value*.98))
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	node.layers = SHORE
	node.material_override = mat
	node.visibility_range_end = visible_to
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat.shader==NEEDLES else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)

func _ground() -> void:
	var terrain := _material(LANDSCAPE)
	_mesh(load("res://assets/world/ridge%d.res"%_key),terrain)
	var bank := _material(LANDSCAPE)
	bank.set_shader_parameter("kind",4 if _key==2 else 0)
	_mesh(load("res://assets/world/coast%d.res"%_key),bank)
	var stone := _material(LANDSCAPE)
	stone.set_shader_parameter("kind",2 if _key==4 else 1)
	for i in 3:
		var props := _forms.rocks(i)
		var rock := _forms.boulder(_key==4,i*36.)
		# Split close and distant stones, so the launch beach can be culled after release.
		var foreground: Array[Transform3D] = []
		var shore: Array[Transform3D] = []
		for xform in props:
			if xform.origin.z>-2.: foreground.append(xform)
			else: shore.append(xform)
		_instances(rock,foreground,stone,34.)
		_instances(_forms.boulder(_key==4,i*36.,true),shore,stone,680.)
	if _key in [0,1,3]:
		_leaves = _material(NEEDLES)
		_leaves.set_shader_parameter("tree",TREE)
		_leaves.set_shader_parameter("snowy",.71 if _key==3 else 0.)
		_instances(_forms.tree_mesh(),_forms.forest(),_leaves,794.)
	if _key<3:
		_meadow = _material(LANDSCAPE)
		_meadow.set_shader_parameter("kind",3)
		_mesh(load("res://assets/world/grass.res"),_meadow).visibility_range_end = 17.
		if _key==2:
			_mesh(load("res://assets/world/palms.res"),_meadow).visibility_range_end = 461.

func _water() -> void:
	_mirror = SubViewport.new()
	_mirror.name = "ShoreReflection"
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mirror.positional_shadow_atlas_size = 0
	_mirror.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	add_child(_mirror)
	_reflection = Camera3D.new()
	_reflection.cull_mask = SHORE
	_mirror.add_child(_reflection)
	_reflection.current = true
	_lake = _material(LAKE)
	_lake.set_shader_parameter("deep",Color(_design.deep))
	_lake.set_shader_parameter("shoal",Color(_design.shoal))
	_lake.set_shader_parameter("height",_design.wave)
	_lake.set_shader_parameter("rough_water",_design.rough)
	_lake.set_shader_parameter("river_speed",-.67 if _key==1 else 0.)
	_lake.set_shader_parameter("reflection",_mirror.get_texture())
	_surface = _mesh(load("res://assets/world/water.res"),_lake,false)
	_surface.custom_aabb = AABB(Vector3(-2000,-1,-2000),Vector3(4000,2,2005))

func _batch(count:int, snow:bool, drops:bool) -> MultiMesh:
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.use_custom_data = true
	mesh.mesh = QuadMesh.new()
	mesh.instance_count = count
	var rng := _forms.rng
	for j in count:
		var data:Color
		if drops:
			var angle := rng.randf()*TAU
			var speed := rng.randf_range(.48,2.77)
			var vy := rng.randf_range(1.34,4.87)
			data = Color(cos(angle)*speed,vy,sin(angle)*speed,rng.randf_range(.005,.028))
		else:
			data = Color(rng.randf()*19.,rng.randf()*7.,rng.randf()*15.,rng.randf_range(.012,.058 if snow else .032))
		mesh.set_instance_transform(j, Transform3D.IDENTITY)
		mesh.set_instance_custom_data(j,data)
	return mesh

func _particles() -> void:
	var snow := _key>=3
	_weather = _material(DRIFT)
	_weather.set_shader_parameter("snow",1. if snow else 0.)
	_weather.set_shader_parameter("tint",Color.WHITE if snow else Color(_design.sun_color))
	var drift := MultiMeshInstance3D.new()
	drift.multimesh = _batch((180 if snow else 38)*(_level+1),snow,false)
	drift.material_override = _weather
	drift.custom_aabb = AABB(Vector3(-300.,-40.,-1910.),Vector3(600.,120.,2010.))
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drift)
	var spray := _batch([53,86,138][_level],false,true)
	var crown := _forms.crown()
	for j in RINGS:
		var slot := Node3D.new()
		add_child(slot)
		var drops := MultiMeshInstance3D.new()
		drops.multimesh = spray
		drops.material_override = _material(SPRAY)
		drops.custom_aabb = AABB(Vector3(-3.,-1.,-3.),Vector3(6.,4.,6.))
		drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(drops)
		var lip := MeshInstance3D.new()
		lip.mesh = crown
		lip.material_override = _material(SPRAY)
		lip.material_override.set_shader_parameter("crown",true)
		lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(lip)
		_pool.append(slot)
