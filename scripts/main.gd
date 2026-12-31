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
const LEVELS := [30,60,120]
const SLIDERS := ["ambient","sfx","haptic","music"]
const MOUSE := -1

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
	if test_mode: save_path = "user://verification.json"
	profile.load_data(save_path)
	preview_place = profile.location
	preview_stone = profile.stone
	add_child(world)
	add_child(camera)
	add_child(mix)
	add_child(haptics)
	add_child(shop)
	add_child(hud)
	hud.setup(self)
	hud.layout()
	sim.bounced.connect(_bounce)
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
	return 1 if OS.has_feature("mobile") else 2

func _apply_options() -> void:
	var q := effective_quality()
	var opts := profile.settings
	haptics.configure(opts.haptic>0.0,opts.haptic)
	get_viewport().scaling_3d_scale = [0.65,0.84,1.0][q]
	var location := preview_place if screen=="locations" else profile.location
	if q!=quality or location!=current_place:
		quality = q
		current_place = location
		world.configure(location,quality)
	mix.configure(opts,location)
	_frame_rate()

func _frame_rate() -> void:
	var fps:int = profile.settings.fps
	Engine.max_fps = 10 if suspended else (fps if screen=="play" else mini(60,fps))

func _model(id:int) -> void:
	if stone_id==id and stone: return
	if stone: stone.queue_free()
	stone_id = id
	stone = Catalog.model(id)
	add_child(stone)

func _switch(next: String) -> void:
	var before := screen
	screen = next
	gesture.tracking = false
	if next=="locations": preview_place = profile.location
	if next=="collection":
		preview_stone = profile.stone
		drag = 0
	if before=="locations" or next=="locations": _apply_options()
	_model(preview_stone if next=="collection" else profile.stone)
	world.set_frozen(suspended or next=="pause")
	shop.in_throw = sim.active
	hud.show_screen(next)
	_frame_rate()
	if next=="menu" or next=="result":
		camera.shore()
	if next=="menu":
		sim.reset()
		world.reset_effects()
		shop.in_throw = false

func _start() -> void:
	camera.shore()
	sim.reset()
	streak = 0
	playing_time = 0
	world.reset_effects()
	_switch("play")

func _process(dt:float) -> void:
	if suspended or not booted: return
	time += dt
	if screen=="splash" and time>1: _switch("menu")
	if screen=="pause": return
	hud.layout()
	stone.visible = screen in ["collection","splash","menu","play"]
	if screen=="play" and sim.active:
		playing_time += dt
		camera.follow(sim,dt)
		var k := smoothstep(0.0,0.22,playing_time)
		stone.position = sim.position
		stone.rotation = sim.rotation
		stone.scale = Vector3.ONE*lerpf(0.35,0.205,k)
		if not sim.sinking: world.trail(sim.position)
	else:
		camera.settle(dt)
		if stone.visible:
			var activity := gesture.power() if gesture.tracking else 0.0
			camera.showcase(stone,hud,screen,time,drag if screen=="collection" else activity)

func _physics_process(dt:float) -> void:
	if not suspended and screen=="play" and sim.active: sim.step(dt)

func _bounce(pos:Vector3, perfect:bool, assisted:bool) -> void:
	streak = streak+1 if perfect else 0
	var strength := clampf(sim.velocity.length()/27,0.38,1.25)
	world.splash(pos,strength,perfect)
	var key: String = ["splash","splash2","splash3"][sim.skips%3]
	mix.play(key,0.56+0.38*strength,randf_range(0.95,1.09))
	if profile.settings.shake: camera.shake = 0.006*strength
	if sim.skips==1: haptics.play(&"first")
	elif perfect: haptics.play(&"streak" if streak>=3 else &"perfect")
	elif assisted: haptics.play(&"combo" if sim.combo>1 else &"bounce")
	else: haptics.play(&"collision",0.57)
	if assisted:
		profile.tutorial_done = true
		if perfect:
			mix.play("perfect",0.68,minf(1.34,1+streak*0.03))
			hud.pulse = 0.48
			hud.feedback = hud.t("nice")

func _sink(pos:Vector3) -> void:
	world.splash(pos,0.55,false)
	mix.play("sink")
	haptics.play(&"sink")

func _finish() -> void:
	gain = profile.finish_throw(sim.result())
	shop.in_throw = false
	if gain.record:
		mix.play("record")
		haptics.play(&"record")
	elif not gain.unlocked.is_empty():
		mix.play("reward")
		haptics.play(&"reward")
	if mode==2: _start()
	else: _switch("result")

func _notification(what:int) -> void:
	if not booted: return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT]:
		if screen=="play": _switch("pause")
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
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		pointer(MOUSE,event.position,event.pressed)
	elif event is InputEventMouseMotion: motion(MOUSE,event.position)

func cancel_input() -> void:
	hud.press_id = -100
	hud.pressed = ""
	gesture.tracking = false
	hud.queue_redraw()

func pointer(id:int,position:Vector2,down:bool) -> void:
	var pos := hud.point(position)
	var key := hud.hit(pos)
	if screen=="splash" and down:
		_switch("menu")
		return
	if down:
		if hud.press_id!=-100: return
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
					sim.tap()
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
		elif screen=="play" and gesture.tracking:
			var shot := gesture.release(pos)
			if not shot.is_empty():
				sim.water_clock = world.elapsed
				sim.launch(profile.stone,profile.location,mode,shot.power,shot.direction,shot.angle,shot.spin)
				playing_time = 0
				haptics.play(&"release")
				mix.play("throw",0.85,0.84+shot.power*0.25)
				shop.in_throw = true
		elif screen=="locations" and pressed=="" and absf(pos.x-drag_start.x)>68:
			action("right" if pos.x<drag_start.x else "left")

func motion(id:int,position:Vector2) -> void:
	if hud.press_id!=id: return
	var pos := hud.point(position)
	if hud.pressed in SLIDERS: _slider(hud.pressed,pos.x)
	elif screen=="play" and gesture.tracking:
		if gesture.update(pos): haptics.play(&"tension",0.45+gesture.power()*0.55)
	elif screen=="collection" and hud.pressed=="":
		drag += (pos.x-last_point.x)*0.018
	last_point = pos

func _slider(key:String,x:float) -> void:
	profile.settings[key] = clampf((x-220)/154.0,0,1)
	_apply_options()
	hud.queue_redraw()

func action(key:String) -> void:
	if key not in ["left","right","choose"]:
		mix.play("button",0.50)
		haptics.play(&"button")
	if key in ["mode","collection","locations","records","achievements","settings","pause","menu"]:
		_switch(key)
	elif key.begins_with("mode"):
		mode = int(key.right(1))
		profile.begin_session()
		if mode>=3: _switch("goal")
		else: _start()
	elif key=="back": back()
	elif key=="continue": _switch("play")
	elif key in ["again","start"]: _start()
	elif key in ["left","right"] or key.begins_with("loc"):
		var delta := 1 if key=="right" else -1
		mix.play("tap",0.8)
		haptics.play(&"browse")
		match screen:
			"locations":
				preview_place = int(key.right(1)) if key.begins_with("loc") else posmod(preview_place+delta,5)
				_apply_options()
			"collection":
				preview_stone = posmod(preview_stone+delta,Catalog.TABLE.size())
				_model(preview_stone)
			_: hud.page = posmod(hud.page+delta,ceili(hud.goals.size()/5.0))
	elif key=="choose":
		var loc := screen=="locations"
		var cost := profile.location_price(preview_place) if loc else int(Catalog.stone(preview_stone).price)
		var success := profile.select_location(preview_place) if loc else profile.select_stone(preview_stone)
		if success:
			mix.play("reward",0.55)
			haptics.play(&"select")
			_switch("menu")
		else: hud.notify(hud.t("insufficient")%maxi(0,cost-profile.coins))
	elif key in ["stats","history"]: hud.stats_tab = key=="history"
	elif key=="tutorial":
		profile.tutorial_done = false
		mode = 0
		profile.begin_session()
		_start()
	elif key in ["shake","quality","fps","language"]:
		var o := profile.settings
		match key:
			"shake": o.shake = not o.shake
			"quality": o.quality = (int(o.quality)+2)%4-1
			"fps": o.fps = LEVELS[(LEVELS.find(o.fps)+1)%3]
			"language": o.language = "en" if o.language=="ru" else "ru"
		_apply_options()
		profile.save_data()
	hud.queue_redraw()
