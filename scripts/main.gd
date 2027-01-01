extends Node

const Flight = preload("res://scripts/sim/flight.gd")
const Profile = preload("res://scripts/sim/profile.gd")
const Catalog = preload("res://stones/catalog.gd")
const World = preload("res://environments/world.gd")
const Rig = preload("res://scripts/rig.gd")
const HUD = preload("res://ui/hud.gd")
const Gesture = preload("res://scripts/gesture.gd")
const Haptics = preload("res://scripts/haptics.gd")
const Mixer = preload("res://audio/mixer.gd")
const Commerce = preload("res://scripts/commerce.gd")
const Lake = preload("res://environments/abandoned.gd")
const Replay = preload("res://scripts/replay.gd")
const LEVELS := [30,60,120]
const SLIDERS := ["ambient","sfx","haptic","music","surf_haptic"]
const MOUSE := -1

var replay := Replay.new()
var prop := {}
var weather := -1
var age := 0.0
var after_tour := "play"
var pitch := 0.0
var magnify := 1.0
var fingers := {}
var order := 0
var index: Array[int] = []
var pin := -1
var launch_transform: Transform3D
var reveal_light := DirectionalLight3D.new()
var screen := "splash"
var profile := Profile.new()
var sim := Flight.new()
var world := World.new()
var camera := Rig.new()
var hud := HUD.new()
var gesture := Gesture.new()
var haptics := Haptics.new()
var mix := Mixer.new()
var shop := Commerce.new()
var stone: MeshInstance3D
var stone_id := -1
var preview_place := 0
var preview_stone := 0
var current_place := -1
var quality := -1
var mode := 0
var gain := {}
var drag := 0.0
var drag_start := Vector2.ZERO
var last_point := Vector2.ZERO
var save_path := "user://skip.json"
var suspended := false
var playing_time := 0.0
var time := 0.0
var streak := 0
var booted := false
var test_mode := false

func _ready() -> void:
	test_mode = "--verify" in OS.get_cmdline_user_args()
	if test_mode: save_path = "user://verification-%d.json"%Time.get_ticks_usec()
	profile.load_data(save_path)
	preview_place = profile.location
	preview_stone = profile.stone
	add_child(world)
	add_child(camera)
	reveal_light.light_cull_mask = 2
	reveal_light.shadow_enabled = false
	reveal_light.rotation_degrees = Vector3(-38,32,-4)
	reveal_light.light_color = Color("fff3dc")
	reveal_light.light_energy = 1.38
	camera.add_child(reveal_light)
	add_child(mix)
	add_child(haptics)
	add_child(shop)
	add_child(hud)
	hud.setup(self)
	hud.layout()
	sim.bounced.connect(_bounce)
	sim.surf_started.connect(_ride)
	sim.surf_released.connect(_lift)
	sim.sunk.connect(_sink)
	sim.finished.connect(_finish)
	_apply_options()
	_switch("splash")
	booted = true
	if test_mode:
		var verifier := preload("res://scripts/verify.gd").new()
		add_child(verifier)
		verifier.run(self)

func effective_quality() -> int:
	if profile.settings.quality>=0: return profile.settings.quality
	var memory := int(OS.get_memory_info().get("physical",0))
	if memory>0 and memory<3500000000: return 0
	return 1 if OS.has_feature("mobile") and memory<6300000000 else 2

func _apply_options() -> void:
	var q := effective_quality()
	var opts := profile.settings
	haptics.configure(opts.haptic>0.0,opts.haptic,opts.surf_haptic)
	get_viewport().scaling_3d_scale = [0.65,0.82,0.93,1.0][q]
	var location := preview_place if screen in ["locations","tour"] else profile.location
	if q!=quality or location!=current_place or (location==5 and weather!=opts.weather):
		weather = opts.weather
		quality = q
		current_place = location
		world.configure(location,quality,weather if location==5 else 2)
	mix.configure(opts,location)
	_frame_rate()

func _frame_rate() -> void:
	var fps:int = profile.settings.fps
	Engine.max_fps = 10 if suspended else (fps if screen in ["play","replay","tour"] else mini(60,fps))

func _model(id:int) -> void:
	if stone_id==id and stone: return
	if stone: stone.queue_free()
	stone_id = id
	prop = Catalog.stone(id)
	stone = Catalog.model(id)
	stone.layers = 2
	add_child(stone)

func _switch(next: String) -> void:
	var before := screen
	if before=="play" and next!="play":
		haptics.surf_stop()
		mix.stop_motion()
	if before=="replay":
		world.time_scale = 1.0
		mix.stop_motion()
	if before=="replay" and next=="result" and replay.cursor+1<replay.frames.size():
		world.reset_effects()
		camera.start()
	if before=="unlock": stone.set_instance_shader_parameter("reveal",-1.0)
	age = 0
	fingers.clear()
	screen = next
	gesture.tracking = false
	if next=="pause": sim.release()
	if next=="locations" and before!="tour": preview_place = profile.location
	if next=="collection" and before not in ["index","unlock"]:
		preview_stone = profile.stone
		order = 0
		pin = -1
		_sort()
		_reset_view()
	if before=="locations" or next=="locations": _apply_options()
	_model(preview_stone if next in ["index","unlock","collection"] else profile.stone)
	world.set_frozen(suspended or next=="pause")
	shop.in_throw = sim.active
	hud.show_screen(next)
	_frame_rate()
	if next in ["menu","locations"] or (next=="play" and before=="tour"):
		camera.shore()
	if next=="menu":
		sim.reset()
		world.reset_effects()
		shop.in_throw = false

func _start() -> void:
	camera.shore()
	replay.clear()
	sim.reset()
	streak = 0
	playing_time = 0
	world.reset_effects()
	if profile.location==5 and not profile.intro_seen: _tour("play")
	else: _switch("play")

func _tour(destination:String) -> void:
	after_tour = destination
	_switch("tour")
	camera.start()

func _end_tour() -> void:
	if after_tour!="locations":
		profile.intro_seen = true
		profile.save_data()
	camera.start()
	_switch(after_tour)

func _reset_view() -> void:
	drag = 0
	pitch = 0
	magnify = 1

func _sort() -> void:
	index.clear()
	for i in Catalog.TABLE.size(): index.append(i)
	if order>0:
		var attr: String = ["","rarity","bounce","speed","control","glide","favorites"][order]
		index.sort_custom(func(a:int,b:int)->bool:
			var x := float(a in profile.favorites) if order==6 else float(Catalog.stone(a)[attr])
			var y := float(b in profile.favorites) if order==6 else float(Catalog.stone(b)[attr])
			return x>y if x!=y else a<b)
		if order==6 and profile.favorites.size()==0: hud.notify(hud.t("empty_favorites"))

func _view(id:int) -> void:
	preview_stone = id
	_reset_view()
	_model(id)

func _show_flight(track,dt:float) -> void:
	camera.follow(track,dt)
	var k := smoothstep(0.0,0.24,track.elapsed)
	stone.position = track.position
	stone.rotation = track.rotation
	stone.scale = Vector3.ONE*clampf(0.165+prop.size*0.007,0.19,0.245)
	if k<1.0:
		var relative := camera.global_transform * launch_transform
		stone.global_transform = relative.interpolate_with(stone.global_transform,k)
	if not track.sinking: world.trail(track.position,track.velocity,track.surfing)
	mix.motion(track.speed,track.surfing,track.sinking,dt)
	if track==sim and sim.surfing: haptics.surf_update(sim.surf_intensity,sim.surf_wave)

func _replay_effect(item:Array) -> void:
	world.splash(item[1],item[2],item[3],item[4],prop.mass,prop.flatness,item[5])
	mix.play("sink" if item[5] else "splash2",0.57,0.83)

func _effect(pos:Vector3,strength:float,perfect:bool,sink:=false) -> void:
	replay.mark(sim,pos,strength,perfect,sink)
	world.splash(pos,strength,perfect,sim.velocity,prop.mass,prop.flatness,sink)

func _ride(pos:Vector3) -> void:
	_effect(pos,0.64,false)
	mix.play("splash3",0.5,1.12)
	haptics.surf_update(0.0,0.0)
	profile.tutorial_done = true

func _lift(pos:Vector3) -> void:
	haptics.surf_stop()
	_effect(pos,1.24,false)
	if screen=="play":
		mix.play("splash2",0.86,1.16)
		mix.play("throw",0.44,1.22)
		haptics.play(&"lift")

func _process(dt:float) -> void:
	if suspended or not booted: return
	time += dt
	if screen=="splash" and time>1: _switch("menu")
	if screen=="pause": return
	hud.layout()
	age += dt
	stone.visible = screen in ["collection","splash","menu","play","replay","unlock"]
	reveal_light.visible = stone.visible
	if screen=="tour":
		camera.transform = Lake.tour(clampf(age/5.3,0.0,1.0))
		if age>=5.3: _end_tour()
	elif screen=="play" and sim.active:
		playing_time += dt
		_show_flight(sim,dt)
	elif screen=="replay":
		if replay.advance(dt,_replay_effect):
			world.time_scale = replay.rate
			_show_flight(replay,dt*replay.rate)
		else: _switch("result")
	elif screen!="result":
		camera.settle(dt)
		if stone.visible:
			var activity := gesture.power() if gesture.tracking else 0.0
			if screen=="unlock":
				activity = smoothstep(0.0,0.5,age)+0.085*sin(age*7.6)*exp(-age*1.6)
				stone.set_instance_shader_parameter("reveal",lerpf(-1,1,smoothstep(0.36,1.68,age)))
			camera.showcase(stone,hud,screen,time,drag if screen=="collection" else activity,pitch,magnify)

func _physics_process(dt:float) -> void:
	if not suspended and screen=="play" and sim.active:
		sim.step(dt)
		if sim.active: replay.sample(sim)

func _bounce(pos:Vector3, perfect:bool, assisted:bool) -> void:
	streak = streak+1 if perfect else 0
	var strength := clampf(sim.velocity.length()/27,0.38,1.25)
	_effect(pos,strength,perfect)
	var key: String = ["splash","splash2","splash3"][sim.skips%3]
	mix.play(key,0.56+0.38*strength,randf_range(0.98,1.05)*clampf(sqrt(100.0/prop.mass),0.78,1.23))
	if profile.settings.shake: camera.shake = 0.006*strength
	if perfect: haptics.play(&"streak" if streak>=3 else &"perfect")
	elif sim.skips==1: haptics.play(&"first")
	elif assisted: haptics.play(&"combo" if sim.combo>1 else &"bounce")
	else: haptics.play(&"collision",0.57)
	if assisted:
		profile.tutorial_done = true
		if perfect:
			mix.play("perfect",0.68,minf(1.34,1+streak*0.03))
			hud.pulse = 0.48
			hud.feedback = hud.t("nice")

func _sink(pos:Vector3) -> void:
	haptics.surf_stop()
	_effect(pos,0.74,false,true)
	mix.play("sink",0.84,clampf(sqrt(100.0/prop.mass),0.78,1.23))
	haptics.play(&"sink")

func _finish() -> void:
	replay.sample(sim,true)
	gain = profile.finish_throw(sim.result())
	shop.in_throw = false
	if gain.record:
		mix.play("record")
		haptics.play(&"record")
	elif not gain.unlocked.is_empty():
		mix.play("reward")
		haptics.play(&"reward")
	if mode==2:
		mix.stop_motion()
		_start()
	else: _switch("result")

func _notification(what:int) -> void:
	if not booted: return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if screen=="play": _switch("pause")
		cancel_input()
		suspended = true
		world.set_frozen(true)
		gesture.tracking = false
		hud.press_id = -100
		hud.pressed = ""
		mix.suspend(true)
		profile.save_data()
		_frame_rate()
	elif what in [NOTIFICATION_APPLICATION_RESUMED,NOTIFICATION_APPLICATION_FOCUS_IN]:
		suspended = false
		world.set_frozen(screen=="pause")
		mix.suspend(false)
		_frame_rate()
	elif what==NOTIFICATION_WM_GO_BACK_REQUEST:
		back()

func back() -> void:
	match screen:
		"play": _switch("pause")
		"pause": _switch("play")
		"goal": _switch("mode")
		"index","unlock": _switch("collection")
		"tour": _end_tour()
		"replay": _switch("result")
		"menu": return
		_: _switch("menu")

func _input(event:InputEvent) -> void:
	if not booted or suspended: return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
		back()
	elif event is InputEventScreenTouch:
		if event.canceled: cancel_input()
		else: pointer(event.index,event.position,event.pressed)
	elif event is InputEventScreenDrag: motion(event.index,event.position)
	elif event is InputEventMouseButton and screen=="collection" and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		action("zoom_in" if event.button_index==MOUSE_BUTTON_WHEEL_UP else "zoom_out")
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		pointer(MOUSE,event.position,event.pressed)
	elif event is InputEventMouseMotion: motion(MOUSE,event.position)

func cancel_input() -> void:
	fingers.clear()
	if sim.active: sim.release()
	haptics.surf_stop()
	hud.press_id = -100
	hud.pressed = ""
	gesture.tracking = false
	hud.queue_redraw()

func pointer(id:int,position:Vector2,down:bool) -> void:
	var pos := hud.point(position)
	var key := hud.hit(pos)
	if screen=="collection":
		if down and key=="": fingers[id] = pos
		elif not down: fingers.erase(id)
		if fingers.size()>1: return
	if screen=="splash" and down:
		_switch("menu")
		return
	if down:
		if hud.press_id!=-100:
			if key=="pause" and screen=="play": _switch("pause")
			return
		hud.press_id = id
		hud.pressed = key
		drag_start = pos
		last_point = pos
		hud.queue_redraw()
		if key in SLIDERS: _slider(key,pos.x)
		elif key=="" and screen=="play":
			if sim.active:
				if not sim.sinking:
					mix.play("tap",0.32)
					sim.press()
			else:
				gesture.begin(pos)
				haptics.play(&"touch")
	elif hud.press_id==id:
		var pressed := hud.pressed
		hud.press_id = -100
		hud.pressed = ""
		hud.queue_redraw()
		if pressed in SLIDERS:
			_slider(pressed,pos.x)
			profile.save_data()
			haptics.play(&"select")
			mix.play("button",0.6)
		elif pressed!="" and pressed==key:
			action(key)
		elif screen=="play" and sim.active:
			sim.release()
		elif screen=="play" and gesture.tracking:
			var shot := gesture.release(pos)
			if not shot.is_empty():
				launch_transform = camera.global_transform.affine_inverse() * stone.global_transform
				if not stone.visible: launch_transform = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.13),Vector3(0,-0.13,-0.54))
				camera.start()
				sim.water_clock = world.elapsed
				sim.launch(profile.stone,profile.location,mode,shot.power,shot.direction,shot.angle,shot.spin)
				replay.sample(sim,true)
				playing_time = 0
				haptics.play(&"release")
				mix.play("throw",0.85,0.84+shot.power*0.25)
				shop.in_throw = true
		elif screen=="locations" and pressed=="" and absf(pos.x-drag_start.x)>68:
			action("right" if pos.x<drag_start.x else "left")

func motion(id:int,position:Vector2) -> void:
	var pos := hud.point(position)
	if screen=="collection" and fingers.has(id):
		var old:Vector2 = fingers[id]
		fingers[id] = pos
		if fingers.size()>=2:
			var other: Vector2 = fingers.values()[int(fingers.keys()[0]==id)]
			magnify = clampf(magnify*maxf(8,pos.distance_to(other))/maxf(8,old.distance_to(other)),0.62,1.68)
			if id==hud.press_id: last_point = pos
			return
	if hud.press_id!=id: return
	if hud.pressed in SLIDERS: _slider(hud.pressed,pos.x)
	elif screen=="play" and gesture.tracking:
		if gesture.update(pos): haptics.play(&"tension",0.45+gesture.power()*0.55)
	elif screen=="collection" and hud.pressed=="":
		drag += (pos.x-last_point.x)*0.018
		pitch = clampf(pitch+(pos.y-last_point.y)*0.012,-2.14,1.02)
	last_point = pos

func _slider(key:String,x:float) -> void:
	profile.settings[key] = clampf((x-220)/154.0,0,1)
	_apply_options()
	hud.queue_redraw()

func action(key:String) -> void:
	if key not in ["left","right","choose"]:
		mix.play("button",0.50)
		haptics.play(&"button")
	if key in ["mode","collection","locations","records","achievements","settings","pause","menu","index"]:
		_switch(key)
	elif key.begins_with("mode"):
		mode = int(key.right(1))
		profile.begin_session()
		if mode in [3,4]: _switch("goal")
		else: _start()
	elif key=="back" or key=="skip": back()
	elif key=="replay" and replay.frames.size()>1:
		world.reset_effects()
		world.seek_clock(sim.water_clock)
		camera.start()
		replay.rewind()
		_switch("replay")
	elif key=="tour": _tour("locations")
	elif key=="weather":
		profile.settings.weather = (int(profile.settings.weather)+1)%5
		_apply_options()
		profile.save_data()
	elif key=="sort":
		order = (order+1)%7
		_sort()
		hud.page = 0
	elif key=="compare": pin = preview_stone if pin<0 else -1
	elif key=="favorite":
		if not profile.toggle_favorite(preview_stone): hud.notify(hud.t("save_failed"))
		if order==6: _sort()
	elif key in ["zoom_in","zoom_out"]:
		magnify = clampf(magnify+(0.22 if key=="zoom_in" else -0.22),0.62,1.68)
	elif key.begins_with("pick"):
		_view(key.trim_prefix("pick").to_int())
		_switch("collection")
	elif key=="equip": _switch("menu")
	elif key=="continue": _switch("play")
	elif key in ["again","start"]: _start()
	elif key in ["left","right"] or key.begins_with("loc"):
		var delta := 1 if key=="right" else -1
		mix.play("tap",0.8)
		haptics.play(&"browse")
		match screen:
			"locations":
				preview_place = int(key.right(1)) if key.begins_with("loc") else posmod(preview_place+delta,6)
				_apply_options()
			"collection":
				_view(index[posmod(index.find(preview_stone)+delta,index.size())])
			"index": hud.page = posmod(hud.page+delta,ceili(index.size()/12.0))
			_: hud.page = posmod(hud.page+delta,ceili(hud.goals.size()/5.0))
	elif key=="choose":
		var loc := screen=="locations"
		var cost := profile.location_price(preview_place) if loc else int(Catalog.stone(preview_stone).price)
		var owned := preview_place in profile.owned_locations if loc else preview_stone in profile.owned_stones
		var success := profile.select_location(preview_place) if loc else profile.select_stone(preview_stone)
		if success:
			mix.play("reward",0.55)
			haptics.play(&"select" if owned or loc else &"unlock")
			if not loc and not owned: _switch("unlock")
			elif loc and preview_place==5 and not profile.intro_seen: _tour("menu")
			else: _switch("menu")
		elif not owned and cost>profile.coins: hud.notify(hud.t("insufficient")%(cost-profile.coins))
		else: hud.notify(hud.t("save_failed"))
	elif key in ["stats","history","surf_stats"]:
		hud.stats_tab = key=="history"
		hud.surf_tab = key=="surf_stats"
	elif key=="tutorial":
		profile.tutorial_done = false
		mode = 0
		profile.begin_session()
		_start()
	elif key in ["shake","quality","fps","language","strength"]:
		var o := profile.settings
		match key:
			"shake": o.shake = not o.shake
			"quality": o.quality = (int(o.quality)+2)%5-1
			"strength": o.haptic = [0.0,0.35,0.7,1.0][(roundi(o.haptic*3)+1)%4]
			"fps": o.fps = LEVELS[(LEVELS.find(o.fps)+1)%3]
			"language": o.language = "en" if o.language=="ru" else "ru"
		_apply_options()
		profile.save_data()
	hud.queue_redraw()
