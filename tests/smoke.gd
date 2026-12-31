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
			for i in 25:
				check(game.stone.mesh!=null and game.stone_id==i,"model "+str(i))
				game.action("right")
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
			game._slider("sfx",240)
			game._slider("ambient",350)
		elif screen=="records":
			game.action("history")
			check(game.hud.stats_tab,"history")
		game.action("back")
		check(game.screen=="menu","back "+screen)
	game.profile.coins = 5000
	game.action("collection")
	game.action("right")
	game.action("choose")
	check(game.profile.stone==1,"buy stone")
	# Both mouse and touch travel through the viewport's normal _input dispatch.
	var sz:Vector2 = game.hud.size
	for i in 5:
		game.action("locations")
		game.action("loc%d"%i)
		game.action("choose")
		check(game.current_place==i and game.profile.location==i and game.mix.current==i,"select biome")
		game.action("mode")
		game.action("mode%d"%i)
		if i>=3:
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
		for j in 8000:
			if not game.sim.active: break
			if game.sim.time_to_contact<0.015 and game.sim.skips<6:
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
			game.action("again")
			check(not game.sim.active and game.sim.skips==0,"repeat")
		game.action("pause")
		game.action("menu")
		await process_frame
	var copy := Profile.new()
	check(copy.load_data(path),"load")
	check(copy.stone==1 and copy.location==4 and copy.throws==5 and copy.history.size()==4 and copy.tutorial_done,"restored progression")
	check(is_equal_approx(float(copy.settings.sfx),float(game.profile.settings.sfx)),"saved settings")
	check(not game.shop.can_reward(),"offline provider")
	game.queue_free()
	# AudioServer mixes and retires playback on a separate thread.
	await create_timer(0.55).timeout
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("SMOKE checks=%d failed=%d" % [checks, failed])
	quit(1 if failed>0 else 0)
