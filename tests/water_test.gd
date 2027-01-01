# godot --headless --path . --script res://tests/water_test.gd
# This test deliberately drives the local simulation clock. It verifies state,
# resource integrity and bounded allocation. Run again with Vulkan to draw.
extends SceneTree

const World := preload("res://environments/world.gd")
const Balance := preload("res://resources/balance.tres")
var world := World.new()
var checks := 0
var failures := 0

func _init() -> void:
	run.call_deferred()

func check(ok:bool, message:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func contact_case() -> void:
	var start := Vector3(3.,.03,-56.)
	var velocity := Vector3(2.,-1.6,-21.)
	var count := world.get_child_count()
	world.splash(start,.85,false,velocity,60.,.69)
	var light := world._marks[0].w
	world.splash(start,.85,true,velocity,185.,.69)
	check(world._marks[1].w>light,"Mass must affect impact energy")
	world.splash(start,.85,false,velocity,185.,.88,true)
	check(world._pool[2].get_node("Bubbles").visible,"Immersion bubbles")
	for i in 12:
		world.splash(start+velocity*i*.025,.5,false,velocity)
		world._process(.025)
	check(world.get_child_count()==count and world._pool.size()==4,"Fixed impact pool")
	check(not world._pool[2].get_node("Bubbles").visible,"Reused slot removed bubbles")
	world.reset_effects()
	world.trail(start,velocity,true)
	world._process(.062)
	world.trail(start+velocity*.062,velocity,true)
	world._process(.01)
	var direction := Vector2(velocity.x,velocity.z).normalized()
	check(Vector2(world._keel.x,world._keel.y).is_equal_approx(direction),"Directional wake")
	check(world._jets.visible and world._keel.w>1.,"Active water jets")
	var weak := world._wake.w
	world.trail(start,velocity*2.,true)
	check(world._wake.w>weak,"Wake intensifies with speed")
	var last := world._wake
	world.trail(start+Vector3.UP*.5,velocity,false)
	world._process(.04)
	check(world._wake==last and not world._surfing,"Release foam is anchored to the last contact")
	world._process(1.95)
	check(not world._jets.visible and world._wake.w==0.,"Spray and foam expire")
	world.set_frozen(true)
	var now := world.elapsed
	world._process(.8)
	check(world.elapsed==now,"Freeze clock")
	world.set_frozen(false)
	world.time_scale = .25
	world.seek_clock(8.)
	world._process(.5)
	check(is_equal_approx(world.elapsed,8.125),"Seek and slow replay")
	world.time_scale = 1.
	world.reset_effects()

func run() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.,1.58,2.4)
	cam.fov = 64.
	cam.rotation.x = -.108
	cam.far = 4000.
	root.add_child(cam)
	cam.current = true
	root.add_child(world)
	world.set_process(false)
	check(World.WAVE_MAP.get_width()==512 and World.MINERAL_MAP.get_height()==512,"Packed material maps")
	for key in 6:
		for quality in 4:
			world.configure(key,quality)
			check(world._level==quality and world._key==key,"Location and quality")
			check(is_equal_approx(world._design.wave,Balance.wave_height[key]),"Water height must match simulation")
			check(world._surface.layers & World.SHORE == 0,"No recursive reflection")
			check(world._reflection.cull_mask==World.SHORE,"Only shore objects in reflection")
			check(world._mirror.size.y<=World.MIRROR_HEIGHT[quality],"Bounded reflection resolution")
			check(world._reflection.transform.is_finite(),"Finite reflection camera")
			check((world._village!=null)==(key==5),"The industrial landscape only belongs to the sixth world")
			contact_case()
			await process_frame
	var surface := world._surface
	for weather in [0,1,2,3,4,0,2]:
		world.configure(5,3,weather)
		world._process(.2)
		check(world._blend>0. and world._blend<1.,"Intermediate weather")
		world._process(.5)
		var target := World.Palettes.for_scene(5,weather)
		check(world._design.horizon==target.horizon and world._design.sky==target.sky,"Atmosphere palette")
		check(world._surface==surface and world._sun.is_normalized(),"Weather preserves geometry")
		await process_frame
	check(world._mesh_cache.size()<=10+World.Village.ASSETS.size(),"Bounded resource cache")
	print("Water / environment checks ",checks,", failures ",failures)
	world.queue_free()
	cam.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures>0 else 0)
