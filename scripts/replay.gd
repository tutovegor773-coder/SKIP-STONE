extends RefCounted
## A visual track, separate from the simulation and profile. Contacts get an
## exact keyframe even when they fall between the regular 30 Hz samples.
const LIMIT := 3600
var frames: Array = []
var events: Array = []
var cursor := 0
var next_event := 0
var elapsed := 0.0
var position := Vector3.ZERO
var rotation := Vector3.ZERO
var velocity := Vector3.ZERO
var surfing := false
var sinking := false
var speed := 0.0
var distance := 0.0
var rate := 1.0

func clear() -> void:
	frames.clear()
	events.clear()

func sample(sim, force:=false) -> void:
	if frames.size()>=LIMIT: return
	if not frames.is_empty():
		var delta: float = sim.elapsed-frames.back()[0]
		if delta<0.00001: frames.pop_back()
		elif not force and delta<0.03332: return
	frames.append([sim.elapsed,sim.position,sim.rotation,sim.velocity,sim.surfing,sim.sinking,sim.distance])

func mark(sim,pos:Vector3,strength:float,perfect:bool,sink:bool) -> void:
	sample(sim,true)
	events.append([sim.elapsed,pos,strength,perfect,sim.velocity,sink])

func rewind() -> void:
	cursor = 0
	next_event = 0
	elapsed = 0.0
	rate = 1.0

func advance(dt:float,effect:Callable) -> bool:
	var gap := INF
	if next_event<events.size(): gap = events[next_event][0]-elapsed
	if next_event>0: gap = minf(gap,elapsed-events[next_event-1][0])
	rate = lerpf(0.33,1.0,smoothstep(0.045,0.17,gap))
	elapsed += dt*rate
	while next_event<events.size() and events[next_event][0]<=elapsed:
		effect.call(events[next_event])
		next_event += 1
	while cursor+1<frames.size() and frames[cursor+1][0]<=elapsed: cursor += 1
	if cursor+1>=frames.size(): return false
	var a: Array = frames[cursor]
	var b: Array = frames[cursor+1]
	var t := inverse_lerp(a[0],b[0],elapsed)
	position = a[1].lerp(b[1],t)
	rotation = a[2].lerp(b[2],t)
	rotation.y = lerp_angle(a[2].y,b[2].y,t)
	velocity = a[3].lerp(b[3],t)
	surfing = a[4]
	sinking = a[5]
	distance = lerpf(a[6],b[6],t)
	speed = velocity.length()
	return true
