extends SceneTree

var failed := 0
var checks := 0
var game
const Main = preload("res://scenes/main.tscn")
const Profile = preload("res://scripts/sim/profile.gd")

func _init() -> void:
	call_deferred("_test")

func check(ok:bool, tag:String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("Smoke: "+tag)

func _event(pos:Vector2,down:bool,touch:bool) -> void:
	if touch:
		var e := InputEventScreenTouch.new()
		e.index = 4
		e.position = pos
		e.pressed = down
		root.push_input(e,true)
	else:
		var m := InputEventMouseButton.new()
		m.button_index = MOUSE_BUTTON_LEFT
		m.position = pos
		m.pressed = down
		root.push_input(m,true)

func _test() -> void:
	game = Main.instantiate()
	var path := "user://automation_%d.json"%Time.get_ticks_usec()
	game.save_path = path
	root.add_child(game)
	await process_frame
	await process_frame
	check(game.screen=="splash" or game.screen=="menu","startup")
	game._switch("menu")
	game.hud.layout()
	check(game.hud.h>=849,"layout")
	check(game.mix.bank.size()==10,"foley")
	check(game.mix.music.stream!=null and game.mix.nature.stream!=null,"soundscape")
	for screen in ["records","achievements","settings","collection","locations","mode"]:
		game.action(screen)
		check(game.screen==screen,"screen "+screen)
		await process_frame
		if screen=="collection":
			for i in 63:
				check(game.stone.mesh!=null and game.stone_id==i,"model "+str(i))
				game.action("right")
			game.action("favorite")
			check(0 in game.profile.favorites,"favorite")
			game.action("compare")
			game.action("right")
			check(game.pin==0 and game.preview_stone==1,"pin and compare")
			game.action("zoom_in")
			check(game.magnify>1.0,"enlarge")
			game.action("zoom_out")
			for sort in 7:
				game.action("sort")
				check(game.index.size()==63,"sorted index")
			game.action("index")
			game.action("pick54")
			check(game.stone_id==54 and game.screen=="collection","grid pick")
			var a := Vector2(game.hud.size)*0.45
			var b := Vector2(game.hud.size)*0.55
			game.pointer(2,a,true)
			game.pointer(3,b,true)
			game.motion(3,b+Vector2(45,50))
			game.pointer(3,b,false)
			game.motion(2,a+Vector2(51,22))
			game.pointer(2,a,false)
			check(game.magnify>1.02 and game.drag>0.1 and game.pitch>0.1,"pinch, pan and rotate")
		elif screen=="settings":
			var lang:String = game.profile.settings.language
			game.action("language")
			game.hud.layout()
			check(game.profile.settings.language!=lang and game.hud.t("play")!=("Play" if lang=="en" else "Играть"),"language")
			game.action("shake")
			game.action("fps")
			game._slider("haptic",200)
			check(game.profile.settings.haptic==0,"mute haptics")
			game._slider("haptic",330)
			game._slider("music",280)
			game._slider("surf_haptic",330)
			game.action("strength")
			for i in 5:
				game.action("quality")
				check(game.quality>=0 and game.quality<=3,"quality range")
			game._slider("sfx",240)
			game._slider("ambient",350)
		elif screen=="records":
			game.action("history")
			check(game.hud.stats_tab,"history")
			game.action("surf_stats")
			check(game.hud.surf_tab,"surf stats")
		game.action("back")
		check(game.screen=="menu","back "+screen)
	game.profile.coins = 5000
	game.action("collection")
	game.action("right")
	game.action("choose")
	check(game.profile.stone==1 and game.screen=="unlock","buy stone")
	game.action("equip")
	# Both mouse and touch travel through the viewport's normal _input dispatch.
	var sz:Vector2 = game.hud.size
	for i in 6:
		game.action("locations")
		game.action("loc%d"%i)
		if i==5:
			game.action("tour")
			check(game.current_place==5 and game.screen=="tour","preview shows abandoned lake")
			game.action("skip")
			check(game.preview_place==5 and game.screen=="locations" and not game.profile.intro_seen,"return to preview")
			for j in 5:
				game.action("weather")
				check(game.weather==game.profile.settings.weather,"atmosphere")
		game.action("choose")
		if i==5:
			check(game.screen=="tour","first flyover")
			game.action("skip")
			check(game.screen=="menu" and game.profile.intro_seen,"skip flyover")
		check(game.current_place==i and game.profile.location==i and game.mix.current==i,"select biome")
		game.action("mode")
		game.action("mode%d"%i)
		if i in [3,4]:
			check(game.screen=="goal" and game.hud.goals.size()>0,"goals")
			game.action("start")
		check(game.mode==i and game.screen=="play","play")
		var touch := i%2==1
		_event(sz*Vector2(0.5,0.82),true,touch)
		_event(sz*Vector2(0.51,0.81),false,touch)
		check(not game.sim.active,"short swipe ignored")
		_event(sz*Vector2(0.5,0.86),true,touch)
		_event(sz*Vector2(0.42,0.48),false,touch)
		check(game.sim.active and game.sim.velocity.x<0,"launch direction")
		game._physics_process(1.0/60)
		var dist:float = game.sim.distance
		game.action("pause")
		game._physics_process(0.12)
		check(is_equal_approx(game.sim.distance,dist),"pause")
		game.action("continue")
		var jumps := 0
		var prev := 0.0
		var held := false
		var lifted := false
		for j in 8000:
			if not game.sim.active: break
			if i==5 and not lifted and not held and game.sim.time_to_contact<0.095:
				_event(sz*0.5,true,touch)
				held = true
			elif held and game.sim.surf_duration>0.85:
				game._process(0.016)
				check(game.sim.surfing and game.sim.surf_count==1 and game.sim.surf_distance>0,"ride")
				_event(sz*0.5,false,touch)
				check(not game.sim.surfing,"release")
				lifted = true
				held = false
			elif not held and game.sim.time_to_contact<0.015 and game.sim.skips<6:
				_event(sz*0.5,true,touch)
				_event(sz*0.5,false,touch)
			game._physics_process(1.0/120.0)
			if game.sim.active:
				check(game.sim.position.is_finite() and game.sim.distance>=prev,"valid position")
				prev = game.sim.distance
				jumps = maxi(jumps,game.sim.skips)
		check(jumps>2 and not game.sim.active,"bounces and sink")
		check(game.profile.throws==i+1,"throw saved")
		if i==2:
			check(game.screen=="play","relax replay")
		else:
			check(game.screen=="result" and game.sim.perfects>0 and game.sim.best_combo>1,"result")
			if i==5: check(lifted and game.profile.surf_stats.throws==1,"surf saved")
			var coins: int = game.profile.coins
			game.action("replay")
			check(game.screen=="replay","replay started")
			for frame in 5200:
				if game.screen!="replay": break
				game._process(1.0/60)
				check(game.camera.position.is_finite() and game.camera.position.y>0.0,"camera above water")
			check(game.screen=="result" and game.profile.coins==coins and game.profile.throws==i+1,"no duplicate rewards")
			game.action("again")
			check(not game.sim.active and game.sim.skips==0,"repeat")
		game.action("pause")
		game.action("menu")
		await process_frame
	var copy := Profile.new()
	check(copy.load_data(path),"load")
	check(copy.stone==1 and copy.location==5 and copy.throws==6 and copy.intro_seen and copy.surf_stats.surf_count==1 and 0 in copy.favorites and copy.history.size()==4 and copy.tutorial_done,"restored progression")
	check(is_equal_approx(float(copy.settings.sfx),float(game.profile.settings.sfx)),"saved settings")
	check(not game.shop.can_reward(),"offline provider")
	_surf_lifecycle(sz)
	game.queue_free()
	# AudioServer mixes and retires playback on a separate thread.
	await create_timer(0.55).timeout
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("SMOKE checks=%d failed=%d" % [checks, failed])
	quit(1 if failed>0 else 0)


# Exercise the real viewport, controller, audio and haptic adapter together.
# The same recorder as the bridge contract test stands in for iPhone hardware.
func _surf_lifecycle(sz: Vector2) -> void:
	var recorder := preload("res://tests/haptics_test.gd").Recorder.new()
	game.haptics._bridge = recorder
	game.haptics.configure(true,0.7,0.8)
	for interrupt in ["pause", "focus", "cancel"]:
		game.action("mode5")
		_event(sz*Vector2(0.5,0.87),true,true)
		_event(sz*Vector2(0.5,0.39),false,true)
		var stage := 0
		var reached := false
		for i in 3000:
			if not game.sim.active: break
			if stage==0 and game.sim.skips>=2 and game.sim.time_to_contact<0.08:
				_event(sz*0.5,true,true)
				stage = 1
			elif stage==1 and game.sim.surf_duration>0.67:
				check(recorder.live and game.sim.skips==2,"first surf after two skips")
				_event(sz*0.5,false,true)
				check(not recorder.live and not game.sim.surfing,"release stops feedback")
				stage = 2
			elif stage==2 and game.sim.skips>=4 and game.sim.time_to_contact<0.08:
				_event(sz*0.5,true,true)
				stage = 3
			elif stage==3 and game.sim.surf_duration>1.10:
				game._process(0.02)
				reached = true
				check(recorder.live and game.sim.surf_count==2 and game.sim.skips==4,"second surf")
				match interrupt:
					"pause":
						var pt: Vector2 = game.hud.zones.get("pause",Rect2(23,28,54,54)).get_center()
						if not game.hud.zones.has("pause"): game.hud.zones["pause"] = Rect2(23,28,54,54)
						game.pointer(7,Vector2((sz.x-480*game.hud.zoom)*0.5,game.hud.margin)+pt*game.hud.zoom,true)
						check(game.screen=="pause" and not game.mix.wake.playing,"second finger pause")
						game.action("continue")
					"focus":
						game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
						check(game.suspended and game.screen=="pause","background")
						game._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
						game.action("continue")
					"cancel":
						game.cancel_input()
				check(not recorder.live and not game.sim.surfing and game.hud.press_id==-100,"cancel "+interrupt)
				break
			elif stage in [0,2] and game.sim.time_to_contact<0.02:
				_event(sz*0.5,true,true)
				_event(sz*0.5,false,true)
			game._physics_process(1.0/120)
		check(reached,"multiple activations "+interrupt)
		game.action("menu")
		check(not game.sim.active and not recorder.live,"exit clean")
	check(recorder.starts==6 and recorder.stops==6,"one continuous event per hold")
	game.haptics._bridge = null
	recorder.free()
