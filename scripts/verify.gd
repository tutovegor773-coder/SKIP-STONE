extends Node
## Opt-in black-box run for both editor and exported desktop executable.
## Stores screenshots next to the executable only when given -- --verify.
var game
var out := ""
var failed := false

func check(ok:bool, label:String) -> void:
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failed = true
		push_error(label)

func wait_frames(count:int) -> void:
	for i in count:
		await get_tree().process_frame

func snap(label:String) -> void:
	await wait_frames(4)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check(img!=null and img.save_png(out.path_join(label+".png"))==OK,label+" capture")

func tap(p:Vector2,down:bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = down
	event.position = p
	get_viewport().push_input(event,true)

func go(key:String) -> void:
	await wait_frames(3)
	check(game.hud.zones.has(key),"UI button "+key)
	if not game.hud.zones.has(key): return
	var target:Vector2 = game.hud.zones[key].get_center()
	target = Vector2((game.hud.size.x-480*game.hud.zoom)*0.5,game.hud.margin)+game.hud.zoom*target
	tap(target,true)
	await wait_frames(1)
	tap(target,false)
	await wait_frames(4)

func run(controller) -> void:
	game = controller
	out = OS.get_executable_path().get_base_dir().path_join("captures")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="): out = arg.trim_prefix("--capture-dir=")
	DirAccess.make_dir_recursive_absolute(out)
	game.profile.settings.language = "ru"
	game.profile.coins = 4000
	game.profile.settings.weather = 2
	game.profile.intro_seen = false
	game.profile.location = 0
	game.profile.stone = 0
	game._apply_options()
	await get_tree().create_timer(1.7).timeout
	if game.screen=="splash": game._switch("menu")
	await snap("01-menu")
	await go("collection")
	await go("right")
	await get_tree().create_timer(0.35).timeout
	await snap("02-collection")
	await go("favorite")
	await go("compare")
	await go("index")
	for i in 4: await go("right")
	await snap("02-library")
	await go("pick54")
	await get_tree().create_timer(0.35).timeout
	await snap("02-diamond")
	await go("right")
	await go("right")
	await go("zoom_in")
	await snap("02-blue")
	await go("choose")
	check(game.screen=="unlock","first mineral reward")
	await get_tree().create_timer(0.88).timeout
	await snap("02-unlock")
	await go("equip")
	await go("mode")
	await get_tree().create_timer(0.3).timeout
	await snap("03-modes")
	await go("mode0")
	await get_tree().create_timer(0.3).timeout
	await snap("04-shore")
	var view:Vector2 = game.hud.size
	tap(view*Vector2(0.5,0.82),true)
	await wait_frames(2)
	tap(view*Vector2(0.49,0.46),false)
	await wait_frames(3)
	check(game.sim.active,"touch throw")
	var saved := false
	var paused := false
	var stop := Time.get_ticks_msec()+20000
	while game.sim.active and Time.get_ticks_msec()<stop:
		if game.sim.skips==1 and not paused:
			await go("pause")
			check(game.screen=="pause","pause flight")
			await go("continue")
			paused = true
		if game.sim.skips>=2 and not saved:
			await snap("05-flight")
			saved = true
		if game.sim.skips<4 and absf(game.sim.time_to_contact)<0.04:
			tap(view*0.5,true)
			tap(view*0.5,false)
		await wait_frames(1)
	check(saved and game.screen=="result","skips and results")
	await get_tree().create_timer(0.4).timeout
	await snap("06-result")
	await go("replay")
	await get_tree().create_timer(0.72).timeout
	await snap("06-replay")
	await go("skip")
	await go("again")
	check(game.screen=="play" and not game.sim.active,"instant retry")
	await go("pause")
	await go("menu")
	await go("locations")
	for i in 6:
		await go("loc%d"%i)
		await get_tree().create_timer(0.3).timeout
		await snap("07-place%d"%i)
	for sky in [3,4,0,1,2]:
		await go("weather")
		await get_tree().create_timer(0.72).timeout
		await snap("weather-%d"%sky)
	await go("choose")
	check(game.screen=="tour","first visit")
	await get_tree().create_timer(3.1).timeout
	await snap("10-facade")
	if game.screen=="tour": await go("skip")
	await get_tree().create_timer(0.5).timeout
	await snap("11-lake-menu")
	await go("mode5")
	await get_tree().create_timer(0.55).timeout
	await snap("12-G472")
	check(game.screen=="play" and game.mode==5,"surf ready")
	tap(view*Vector2(0.5,0.82),true)
	await wait_frames(2)
	tap(view*Vector2(0.51,0.46),false)
	var riding := false
	var did_lift := false
	stop = Time.get_ticks_msec()+25000
	while game.sim.active and Time.get_ticks_msec()<stop:
		if game.sim.skips<2 and game.sim.time_to_contact<0.06 and not riding:
			tap(view*0.5,true)
			tap(view*0.5,false)
		elif not riding and not did_lift and game.sim.time_to_contact<0.107:
			tap(view*0.5,true)
			riding = true
		if riding and game.sim.surf_duration>1.17:
			await snap("13-surf")
			tap(view*0.5,false)
			riding = false
			did_lift = true
			await snap("14-liftoff")
		await wait_frames(1)
	check(did_lift and game.profile.surf_stats.surf_count>0,"continuous surf and release")
	await get_tree().create_timer(0.35).timeout
	await snap("15-surf-summary")
	await go("menu")
	await go("records")
	await go("surf_stats")
	await get_tree().create_timer(0.28).timeout
	await snap("16-surf-stats")
	await go("back")
	await go("settings")
	await go("language")
	await get_tree().create_timer(0.3).timeout
	await snap("08-settings-en")
	await go("back")
	await go("achievements")
	await get_tree().create_timer(0.3).timeout
	await snap("09-goals-en")
	print("VERIFY_FINISHED: ",not failed)
	get_tree().quit(1 if failed else 0)
