extends Node3D
## Portrait waterfront. Wind, solar lighting and every pooled impact follow
## the same pausable clock as the stone. Only layer 9 enters the reflection.

const Forms := preload("res://environments/landforms.gd")
const Palettes := preload("res://materials/palettes.gd")
const Village := preload("res://environments/abandoned.gd")
const HORIZON := preload("res://shaders/horizon.gdshader")
const LANDSCAPE := preload("res://shaders/landscape.gdshader")
const NEEDLES := preload("res://shaders/needles.gdshader")
const LAKE := preload("res://shaders/lake.gdshader")
const SPRAY := preload("res://shaders/spray.gdshader")
const DRIFT := preload("res://shaders/drift.gdshader")
const GULLS := preload("res://shaders/gulls.gdshader")
const DETAIL := preload("res://assets/world/detail.png")
const TREE := preload("res://assets/world/spruce.png")
const WAVE_MAP := preload("res://assets/world/capillary.res")
const MINERAL_MAP := preload("res://assets/world/mineral_surface.res")
const SHORE := 1 << 8
const RINGS := 4
const ASSETS := "res://assets/world/"
const MIRROR_HEIGHT := [320,528,768,1024]
const MIRROR_PERIOD := [.06,.033,.016,.0]
const DETAIL_LEVEL := [.54,1.,1.42,1.86]
const AA := [Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_2X,Viewport.MSAA_4X]

var elapsed := 0.
var time_scale := 1.
var _level := -1
var _key := -1
var _sky_id := -1
var _frozen := false
var _design:Dictionary
var _sun:Vector3
var _light_source:DirectionalLight3D
var _ambient:Environment
var _shaded:Array[ShaderMaterial] = []
var _from:Dictionary
var _to:Dictionary
var _blend := 1.
var _sample := 1.
var _forms:Forms
var _village:Village
var _surface:MeshInstance3D
var _lake:ShaderMaterial
var _wind:Array[ShaderMaterial] = []
var _weather:ShaderMaterial
var _clouds:ShaderMaterial
var _birds:MultiMeshInstance3D
var _mirror:SubViewport
var _reflection:Camera3D
var _last_frame := -1.
var _sky_update := -1.
var _pool: Array[Node3D] = []
var _marks := PackedVector4Array()
var _directions := PackedVector4Array()
var _next := 0
var _last_hit := -100.
var _wake := Vector4.ZERO
var _keel := Vector4.ZERO
var _contact := Vector4.ZERO
var _jets:MultiMeshInstance3D
var _jet_time := 0.
var _surfing := false
var _mesh_cache := {}
var _waiting: Array[String] = []
var _loading := ""

func configure(index:int,quality:int,weather:=2) -> void:
	index = clampi(index,0,5)
	quality = clampi(quality,0,3)
	weather = clampi(weather,0,4)
	if index==_key and quality==_level:
		reset_effects()
		if weather!=_sky_id:
			_sky_id = weather
			_from = _design.duplicate()
			_to = Palettes.for_scene(index,weather)
			_blend = 0.
			_sample = 0.
		return
	_blend = 1.
	_shaded.clear()
	for node in get_children():
		remove_child(node)
		node.queue_free()
	_pool.clear()
	_wind.clear()
	_village = null
	_birds = null
	_key = index
	_level = quality
	_sky_id = weather
	_design = Palettes.for_scene(index,weather)
	_sun = _design.sun.normalized()
	_forms = Forms.new(0 if index==5 else index,quality)
	_light()
	_ground()
	_water()
	_particles()
	reset_effects()
	_last_frame = -1.
	_sky_update = -1.
	_sync_view()
	# One background request at a time. Hold each biome mesh and the village
	# textures in a bounded cache instead of re-reading them on every change.
	if _waiting.is_empty() and _loading.is_empty():
		for asset:String in Village.ASSETS:
			var village_path := Village.BASE+asset
			if not _mesh_cache.has(village_path) and ResourceLoader.exists(village_path):
				_waiting.append(village_path)
		for i in 5:
			for tag in ["coast","ridge"]:
				var path := ASSETS+"%s%d.res"%[tag,i]
				if not _mesh_cache.has(path): _waiting.append(path)

func _terrain(name_id:String) -> Mesh:
	var path := ASSETS+name_id+".res"
	if not _mesh_cache.has(path):
		if path==_loading:
			_mesh_cache[path] = ResourceLoader.load_threaded_get(path)
			_loading = ""
		else:
			_waiting.erase(path)
			_mesh_cache[path] = load(path)
	return _mesh_cache[path]

func _stream_next() -> void:
	if not _loading.is_empty():
		var status := ResourceLoader.load_threaded_get_status(_loading)
		if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS: return
		if status==ResourceLoader.THREAD_LOAD_LOADED:
			_mesh_cache[_loading] = ResourceLoader.load_threaded_get(_loading)
		_loading = ""
	if not _waiting.is_empty():
		_loading = _waiting.pop_front()
		if ResourceLoader.load_threaded_request(_loading)!=OK:
			_loading = ""

func _exit_tree() -> void:
	if not _loading.is_empty():
		_mesh_cache[_loading] = ResourceLoader.load_threaded_get(_loading)
		_loading = ""

# Change the atmosphere in place without rebuilding the shoreline or the
# reflection viewport. Repeated taps start from the current blended colours.
func _blend_weather(dt:float) -> void:
	_blend = minf(1.,_blend+dt/.61)
	if _blend<1. and _blend-_sample<.045: return
	_sample = _blend
	var t := smoothstep(.0,1.,_blend)
	for key:String in ["sun_color","sky","horizon","ambient","deep","shoal"]:
		_design[key] = Color(_from[key]).lerp(Color(_to[key]),t).to_html(false)
	for key:String in ["beam","humidity","mist","wind","power","fill"]:
		_design[key] = lerpf(_from[key],_to[key],t)
	_design.sun = Vector3(_from.sun).lerp(_to.sun,t)
	_sun = _design.sun.normalized()
	_light_source.light_color = Color(_design.sun_color)
	_light_source.light_energy = _design.power
	_light_source.look_at(-(_sun+Vector3.UP*.21),Vector3.UP)
	_ambient.ambient_light_color = Color(_design.ambient)
	_ambient.ambient_light_energy = _design.fill
	for mat in _shaded:
		_apply_light(mat)
	_clouds.set_shader_parameter("high_sky",Color(_design.sky))
	_clouds.set_shader_parameter("humidity",_design.humidity)
	_clouds.set_shader_parameter("dusk",_sky_id==4)
	_lake.set_shader_parameter("deep",Color(_design.deep))
	_lake.set_shader_parameter("shoal",Color(_design.shoal))
	if _key not in [3,4]: _weather.set_shader_parameter("tint",Color(_design.sun_color))
	if _village: _village.update_light(_design)
	_last_frame = -1.

func set_frozen(value:bool) -> void:
	_frozen = value

func seek_clock(seconds:float) -> void:
	elapsed = maxf(0.,seconds)
	_last_frame = -1.
	_sky_update = -1.
	reset_effects()

func reset_effects() -> void:
	_wake = Vector4.ZERO
	_keel = Vector4.ZERO
	_contact = Vector4.ZERO
	_marks.resize(RINGS)
	_directions.resize(RINGS)
	_marks.fill(Vector4(0.,0.,-100.,0.))
	_directions.fill(Vector4.ZERO)
	for piece in _pool:
		piece.hide()
	_next = 0
	_last_hit = -100.
	_surfing = false
	_jet_time = 0.
	if _jets: _jets.hide()
	if _lake != null:
		_lake.set_shader_parameter("impact",_marks)
		_lake.set_shader_parameter("impact_dir",_directions)
		_lake.set_shader_parameter("rings_active",false)
		_lake.set_shader_parameter("wake",_wake)
		_lake.set_shader_parameter("stone",_contact)

func splash(pos:Vector3,strength:float,perfect:bool,velocity:=Vector3.ZERO,mass:=100.,flatness:=.7,sink:=false) -> void:
	if _pool.is_empty():
		return
	var plane := Vector2(velocity.x,velocity.z)
	var speed := plane.length()
	var bow := plane.normalized() if speed>.001 else Vector2(0.,-1.)
	var angle := atan2(absf(velocity.y),maxf(.001,speed))
	var glide := smoothstep(2.,22.,speed)*(1.-smoothstep(.07,.82,angle))
	var weight := clampf(sqrt(maxf(1.,mass)*.01),.68,1.56)
	var shape := clampf(flatness,.0,1.)
	var energy := .41+.39*strength+.14*smoothstep(3.,39.,speed)+.19*angle
	energy = clampf(energy*lerpf(1.,weight,.57)+(.22 if sink else 0.),.39,1.48)
	var slot := _pool[_next]
	slot.position = pos
	slot.rotation.y = atan2(-bow.x,-bow.y)
	slot.show()
	for child in slot.get_children():
		var mat:ShaderMaterial = child.material_override
		mat.set_shader_parameter("age",0.)
		mat.set_shader_parameter("force",energy*(1.13-.23*shape))
		mat.set_shader_parameter("glance",glide*(.54+.46*shape))
		mat.set_shader_parameter("sink",sink)
		mat.set_shader_parameter("highlight",Color("bdeaff") if perfect else Color("deeff9"))
		if child.name=="Bubbles": child.visible = sink
	_marks[_next] = Vector4(pos.x,pos.z,elapsed,energy*(.84+.24*shape))
	_directions[_next] = Vector4(bow.x,bow.y,glide*(.61+.39*shape),1. if sink else 0.)
	_last_hit = elapsed
	_next = (_next+1)%RINGS
	_lake.set_shader_parameter("impact",_marks)
	_lake.set_shader_parameter("impact_dir",_directions)
	_lake.set_shader_parameter("rings_active",true)
	if sink:
		_surfing = false

func trail(pos:Vector3,velocity:=Vector3.ZERO,surfing:=false) -> void:
	var plane := Vector2(velocity.x,velocity.z)
	var speed := plane.length()
	var bow := plane.normalized() if speed>.001 else Vector2(0.,-1.)
	var touch := clampf(1.-pos.y*1.6,0.,1.)
	_contact = Vector4(pos.x,pos.z,touch,.016+maxf(.0,pos.y)*.035)
	# Keep the release foam anchored at its last water position as the stone
	# travels into the air. Let the jets follow their ballistic paths to rest.
	if surfing:
		var strength := smoothstep(4.,47.,speed)
		if not _surfing: _jet_time = elapsed
		_wake = Vector4(pos.x,pos.z,elapsed,.72+.47*strength)
		_keel = Vector4(bow.x,bow.y,speed,minf(11.,.23+(elapsed-_jet_time)*speed))
		_jets.position = pos
		_jets.rotation.y = atan2(-bow.x,-bow.y)
		_jets.material_override.set_shader_parameter("speed",speed)
		_jets.show()
	elif not _surfing and (elapsed-_wake.z>.58 or _keel.w<=1.06) and touch>.05:
		_wake = Vector4(pos.x,pos.z,elapsed,touch*.29)
		_keel = Vector4(bow.x,bow.y,speed,1.06)
	_surfing = surfing

func _process(delta:float) -> void:
	if _lake==null: return
	_stream_next()
	if _frozen: return
	var step := delta*time_scale
	elapsed += step
	if _blend<1.: _blend_weather(step)
	_sync_view()
	for material in _wind:
		material.set_shader_parameter("wind",elapsed)
	if _village: _village.set_wind(elapsed)
	_weather.set_shader_parameter("elapsed",elapsed)
	_lake.set_shader_parameter("elapsed",elapsed)
	if elapsed-_sky_update>.115:
		_sky_update = elapsed
		_clouds.set_shader_parameter("elapsed",elapsed)
		_light_source.light_energy = _design.power*(.97+.026*sin(elapsed*.28)+.014*sin(elapsed*.73))
	if _birds:
		var cam := get_viewport().get_camera_3d()
		if cam:
			var moment := fposmod(elapsed+(_key*4)+.43,36.)
			_birds.visible = moment<13.
			if _birds.visible:
				_birds.position = Vector3(cam.position.x-66.+moment*10.4,19.+2.4*sin(moment*.55),cam.position.z-86.-moment*1.5)
				_birds.material_override.set_shader_parameter("elapsed",elapsed)
	var wake_age := elapsed-_wake.z
	if _surfing and wake_age>maxf(.056,step*1.24): _surfing = false
	if _jets.visible:
		if wake_age>.28:
			_jets.hide()
		else:
			_jets.material_override.set_shader_parameter("age",_wake.z-_jet_time)
			_jets.material_override.set_shader_parameter("release_time",wake_age)
	if wake_age>.91: _wake.w = 0.
	_lake.set_shader_parameter("wake",_wake)
	_lake.set_shader_parameter("keel",_keel)
	_lake.set_shader_parameter("stone",_contact)
	_contact.z = move_toward(_contact.z,0.,step*4.)
	_lake.set_shader_parameter("rings_active",elapsed-_last_hit<1.86)
	for i in _pool.size():
		var slot := _pool[i]
		if slot.visible:
			var age := elapsed-_marks[i].z
			if age>1.36:
				slot.hide()
			else:
				for child in slot.get_children():
					if child.visible: child.material_override.set_shader_parameter("age",age)

func _sync_view() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam == _reflection: return
	var loc := cam.global_position
	_surface.global_position = Vector3(loc.x,0.,loc.z)
	var bounds := get_viewport().get_visible_rect().size
	var h := mini(int(bounds.y),MIRROR_HEIGHT[_level])
	var size := Vector2i(maxi(64,roundi(h*bounds.x/maxf(1.,bounds.y))),maxi(h,64))
	var mirror := Basis.FLIP_Y
	var reflected := Transform3D(mirror*cam.global_basis*mirror,mirror*loc)
	var moved := _reflection.global_position.distance_squared_to(reflected.origin)>.002 \
		or _reflection.global_basis.z.distance_squared_to(reflected.basis.z)>.000007 \
		or absf(_reflection.fov-cam.fov)>.07
	if _last_frame>=0. and _mirror.size==size:
		if elapsed-_last_frame<.21 and not moved: return
		if elapsed-_last_frame<MIRROR_PERIOD[_level]*minf(1.,time_scale): return
	_mirror.size = size
	_reflection.fov = cam.fov
	_reflection.near = cam.near
	_reflection.far = maxf(cam.far,3200.)
	_reflection.global_transform = reflected
	_mirror.render_target_update_mode = SubViewport.UPDATE_ONCE
	_lake.set_shader_parameter("reflection_vp",_reflection.get_camera_projection()*Projection(reflected.affine_inverse()))
	_last_frame = elapsed

func _material(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("detail",DETAIL)
	_shaded.append(mat)
	_apply_light(mat)
	mat.set_shader_parameter("rock",Color(_design.rock))
	mat.set_shader_parameter("plants",Color(_design.plants))
	mat.set_shader_parameter("snow_line",_design.snow)
	mat.set_shader_parameter("height_scale",.001)
	if shader==LANDSCAPE: mat.set_shader_parameter("mineral",MINERAL_MAP)
	return mat

func _apply_light(mat:ShaderMaterial) -> void:
	mat.set_shader_parameter("sun_dir",_sun)
	mat.set_shader_parameter("sun_color",Color(_design.sun_color))
	mat.set_shader_parameter("horizon",Color(_design.horizon))
	mat.set_shader_parameter("mist",_design.mist)
	mat.set_shader_parameter("beam",_design.beam)
	mat.set_shader_parameter("wind_speed",_design.wind)

func _light() -> void:
	get_viewport().msaa_3d = AA[_level]
	_clouds = _material(HORIZON)
	_clouds.set_shader_parameter("high_sky",Color(_design.sky))
	_clouds.set_shader_parameter("humidity",_design.humidity)
	_clouds.set_shader_parameter("dusk",_sky_id==4)
	var sky := Sky.new()
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.sky_material = _clouds
	var env := Environment.new()
	_ambient = env
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(_design.ambient)
	env.ambient_light_energy = _design.fill
	env.glow_enabled = _level>=2
	env.glow_intensity = .43
	env.glow_strength = .74
	env.glow_hdr_threshold = 1.07
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(_design.sun_color)
	sun.light_energy = _design.power
	sun.shadow_enabled = _level>0
	sun.directional_shadow_max_distance = 31. if _key==5 else 20.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_angular_distance = 1.8
	sun.shadow_blur = 1.38
	sun.shadow_normal_bias = 1.1
	add_child(sun)
	sun.look_at(-(_sun+Vector3.UP*.21),Vector3.UP)
	_light_source = sun

func _mesh(geometry:Mesh, mat:ShaderMaterial, land:=true) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = geometry
	mesh.material_override = mat
	mesh.layers = SHORE if land else 1
	mesh.lod_bias = DETAIL_LEVEL[_level]
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func _instances(geometry:Mesh, transforms:Array[Transform3D], mat:ShaderMaterial, visible_to:float) -> MultiMeshInstance3D:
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
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mat.shader!=LANDSCAPE else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(node)
	return node

func _ground() -> void:
	var terrain := _material(LANDSCAPE)
	_mesh(_terrain("ridge%d"%_forms.key),terrain)
	var bank := _material(LANDSCAPE)
	bank.set_shader_parameter("kind",4 if _key==2 else 0)
	_mesh(_terrain("coast%d"%_forms.key),bank)
	var stone := _material(LANDSCAPE)
	stone.set_shader_parameter("kind",2 if _key==4 else 1)
	for i in 3:
		var props := _forms.rocks(i)
		var rock := _forms.boulder(_key==4,i*36.)
		var foreground: Array[Transform3D] = []
		var shore: Array[Transform3D] = []
		var fringe: Array[Transform3D] = []
		# Spend the most polygons on the silhouette inside the launch
		# frustum. The peripheral shingle is smaller than the shadow texel.
		for xform in props:
			var p := xform.origin
			if p.z<=-2.:
				shore.append(xform)
			elif absf(p.x)>.48*(2.4-p.z)+xform.basis.x.length()+.07 or xform.basis.x.length()<.09:
				fringe.append(xform)
			else:
				foreground.append(xform)
		_instances(rock,foreground,stone,25.)
		var small := _forms.boulder(_key==4,i*36.,true)
		_instances(small,fringe,stone,21.).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_instances(small,shore,stone,680.)
	if _key in [0,1,3,5]:
		var leaves := _material(NEEDLES)
		leaves.set_shader_parameter("tree",TREE)
		leaves.set_shader_parameter("snowy",.71 if _key==3 else 0.)
		_instances(_forms.tree_mesh(),_forms.forest(),leaves,794.)
		_wind.append(leaves)
	if _key<3 or _key==5:
		var meadow := _material(LANDSCAPE)
		meadow.set_shader_parameter("kind",3)
		var tuft := _mesh(load(ASSETS+"grass.res"),meadow)
		tuft.position.z = -.34
		tuft.scale.x = .79
		tuft.visibility_range_end = 17.
		_wind.append(meadow)
		if _key==2:
			_mesh(load(ASSETS+"palms.res"),meadow).visibility_range_end = 461.
	if _key==5:
		_village = Village.new()
		add_child(_village)
		_village.configure(_level,_design)
	# Fully submerged objects are only visible in the transmission pass.
	var floor_mat := _material(LANDSCAPE)
	floor_mat.set_shader_parameter("kind",5)
	_mesh(_forms.lakebed(),floor_mat,false).visibility_range_end = 24.
	_wind.append(floor_mat)
	var gravel := _instances(_forms.boulder(false,57.,true,true),_forms.shingle(),stone,22.)
	gravel.layers = 1
	gravel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _key!=4:
		var weed := _material(LANDSCAPE)
		weed.set_shader_parameter("kind",6)
		_mesh(_forms.waterweed(),weed,false).visibility_range_end = 16.
		_wind.append(weed)
	if _key!=4:
		_birds = _instances(_forms.gull(),_forms.flock(),_material(GULLS),240.)
		_birds.hide()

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
	_lake.render_priority = -100
	_lake.set_shader_parameter("deep",Color(_design.deep))
	_lake.set_shader_parameter("shoal",Color(_design.shoal))
	_lake.set_shader_parameter("height",_design.wave)
	_lake.set_shader_parameter("rough_water",_design.rough)
	_lake.set_shader_parameter("river_speed",-.67 if _key==1 else 0.)
	_lake.set_shader_parameter("reflection",_mirror.get_texture())
	_lake.set_shader_parameter("waves",WAVE_MAP)
	_lake.set_shader_parameter("quality",_level)
	_surface = _mesh(load(ASSETS+"water.res"),_lake,false)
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
			data = Color(cos(angle)*speed,vy,sin(angle)*speed,rng.randf_range(.005,.027))
		else:
			data = Color(rng.randf()*19.,rng.randf()*7.,rng.randf()*15.,rng.randf_range(.012,.058 if snow else .032))
		mesh.set_instance_transform(j, Transform3D.IDENTITY)
		mesh.set_instance_custom_data(j,data)
	return mesh

func _spray_batch(parent:Node3D, batch:MultiMesh, kind:int) -> MultiMeshInstance3D:
	var group := MultiMeshInstance3D.new()
	group.multimesh = batch
	group.material_override = _material(SPRAY)
	group.material_override.set_shader_parameter("kind",kind)
	group.material_override.set_shader_parameter("highlight",Color("d8f1ff"))
	group.custom_aabb = AABB(Vector3(-4.,-1.,-4.),Vector3(8.,5.,14.))
	group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(group)
	return group

func _particles() -> void:
	var snow := _key in [3,4]
	_weather = _material(DRIFT)
	_weather.set_shader_parameter("snow",1. if snow else 0.)
	_weather.set_shader_parameter("tint",Color.WHITE if snow else Color(_design.sun_color))
	var drift := MultiMeshInstance3D.new()
	drift.multimesh = _batch((180 if snow else 38)*(_level+1),snow,false)
	drift.material_override = _weather
	drift.custom_aabb = AABB(Vector3(-300.,-40.,-1910.),Vector3(600.,120.,2010.))
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drift)
	var spray := _batch([53,86,138,178][_level],false,true)
	var crown := _forms.crown()
	var bubbles := _batch([14,24,32,46][_level],false,true)
	for j in RINGS:
		var slot := Node3D.new()
		add_child(slot)
		_spray_batch(slot,spray,0)
		_spray_batch(slot,bubbles,2).name = "Bubbles"
		var lip := MeshInstance3D.new()
		lip.mesh = crown
		lip.material_override = _material(SPRAY)
		lip.material_override.set_shader_parameter("kind",1)
		lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		slot.add_child(lip)
		_pool.append(slot)
	_jets = _spray_batch(self,_batch([74,136,224,312][_level],false,true),3)
