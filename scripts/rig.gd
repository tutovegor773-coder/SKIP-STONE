extends Camera3D
## Low trailing camera, with framing independent of physical stone velocity.
const SHORE := Vector3(0,1.58,2.4)
const SHORE_PITCH := -0.108
var elapsed := 0.0
var shake := 0.0
var flight_age := 0.0
var returning := 0.0
var return_from: Transform3D
var return_fov := 64.0

func _ready() -> void:
	near = 0.025
	far = 4000
	current = true
	position = SHORE
	rotation.x = SHORE_PITCH
	fov = 64.0

func shore() -> void:
	if position.distance_to(SHORE)>12.0:
		start()
	elif position.distance_to(SHORE)>0.2:
		returning = 0.48
		return_from = transform
		return_fov = fov
	shake = 0
	flight_age = 0

func settle(dt:float) -> void:
	elapsed += dt
	var idle := Transform3D(Basis.from_euler(Vector3(SHORE_PITCH+0.0018*sin(0.57*elapsed),0.008*sin(0.19*elapsed),0)),SHORE)
	returning = maxf(0,returning-dt)
	var blend := smoothstep(0,0.48,returning)
	transform = idle.interpolate_with(return_from,blend) if returning>0 else idle
	fov = lerpf(64,return_fov,blend)

var ride := 0.0
var ending := 0.0
var impact := Vector3.ZERO

func start() -> void:
	returning = 0
	ride = 0
	ending = 0
	flight_age = 0
	shake = 0
	transform = Transform3D(Basis(Vector3.RIGHT,SHORE_PITCH),SHORE)
	fov = 64.0

func follow(sim,dt:float) -> void:
	elapsed += dt
	flight_age += dt
	returning = 0
	var stone:Vector3 = sim.position
	var speed:float = sim.speed
	var k := 1.0-exp(-dt*12.0)
	var a := smoothstep(0,0.35,flight_age)
	ride = lerpf(ride,1 if sim.surfing else 0,1.0-exp(-dt*6.8))
	var side := sin(flight_age*0.93)*0.22
	var dir := Vector3(sim.velocity.x,0,sim.velocity.z).normalized()
	var goal := stone - dir * lerpf(2.46+0.009*speed,1.52,ride)
	goal.x += side*(1.0-0.64*ride)
	goal.y = lerpf(maxf(0.91,1.05+stone.y*0.5),0.45,ride)
	if sim.sinking:
		if ending==0: impact = Vector3(stone.x,0,stone.z)
		ending += dt
		var arc := smoothstep(0,0.65,ending)
		stone = impact
		goal = impact + Vector3(0.28+arc*0.42,1.05+arc*0.24,2.38)
		goal.z = lerpf(position.z,goal.z,k)
	var track := Vector3(lerpf(position.x,goal.x,k),lerpf(position.y,goal.y,k*0.59),goal.z)
	position = Vector3(stone.x*0.7,1.58,stone.z+2.4).lerp(track,a)
	var aim := stone-position
	var target := Vector3(atan2(aim.y,Vector2(aim.x,aim.z).length())+0.118,atan2(-aim.x,-aim.z),0)
	target.x = clampf(target.x,-0.46,0.19)
	target.x += sin(elapsed*86)*shake
	shake = maxf(0,shake-0.085*dt)
	rotation = rotation.lerp(target,k*0.85)
	var rush := minf(1.0, speed/38.0)
	fov = lerpf(fov,lerpf(60.0-4.0*rush*(1.0-a),68.0+3.0*rush,ride),k*0.44)

func showcase(model: Node3D,hud,screen: String,activity:float,drag:float,pitch:=0.0,magnify:=1.0) -> void:
	var pixel := Vector2(hud.size.x/2,hud.margin+hud.h*hud.zoom*0.326)
	var width := 214.0*magnify
	var angles := Vector3(0.56+pitch+sin(activity*0.7)*0.045,activity*0.27+drag,-0.11)
	match screen:
		"unlock":
			pixel.y = hud.margin+hud.h*hud.zoom*0.405
			width = 269*clampf(drag,0.01,1.07)
			angles = Vector3(0.66,activity*1.1 + (1.0-drag)*1.8,-0.16)
		"menu","splash":
			pixel += Vector2(114,-36)*hud.zoom
			pixel.y = hud.margin+(hud.h*(0.126 if screen=="menu" else 0.43)+35)*hud.zoom
			width = 86.0
			angles = Vector3(0.36,0.14*sin(activity),-0.27)
		"play","pause":
			var q:float = drag
			pixel += Vector2(-30,0)*hud.zoom
			pixel.y = hud.margin+hud.h*hud.zoom*(0.757-q*0.09)
			width = 170.0-q*35
			angles = Vector3(0.36+q*0.36,0.3+0.12*sin(activity*1.15),-0.19+q*0.22)
	var depth := 0.54
	var units: float = 2*tan(deg_to_rad(fov*0.5))*depth/hud.size.y
	model.position = project_position(pixel,depth)
	model.basis = basis * Basis.from_euler(angles) * Basis.from_scale(Vector3.ONE*units*width*hud.zoom)