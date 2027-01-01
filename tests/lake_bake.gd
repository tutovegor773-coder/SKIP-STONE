extends SceneTree
# Rebuild with --headless --script res://tests/lake_bake.gd -- --bake.
# All construction is offline. No CSG, mesh generation, image processing or
# per-building draw calls are needed on the phone.
const BASE := "res://assets/abandoned/"
enum { STONE, CLAY, PLASTER, STEEL, MURAL, WOOD, LEAF, GLASS, VOID, PAD }
const BRICK := Color("ae6952")
const CREAM := Color("c2b9a2")
const GUNMETAL := Color("3d4449")
const IRON := Color("744233")
const PINE := Color("79614e")
const SHADE := Color("141f26")
const GLINT := Color("5b737d")
const SAGE := Color("617548")
const MOSS := Color("424c28")
const ROCK := Color("847f71")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
var pos := PackedVector3Array()
var idx := PackedInt32Array()
var norm := PackedVector3Array()
var col := PackedColorArray()
var uv := PackedVector2Array()
var data := PackedVector2Array()
var frame := Transform3D.IDENTITY
var rng := RandomNumberGenerator.new()
var total := 0
var cutouts: Array[Array] = []

func _initialize() -> void:
	if "--bake" not in OS.get_cmdline_user_args():
		quit()
		return
	rng.seed = 472
	mill()
	save("mill")
	waterfront()
	save("wharf")
	neighborhood()
	save("west")
	factory()
	save("east")
	outskirts()
	save("silos")
	greens()
	save("orchard")
	for card in cutouts:
		face(card[0],card[1],card[2],card[3],card[4],LEAF,.068,.015)
	save("canopy")
	print("ABANDONED ",total," triangles")
	quit()

func save(zone: String) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_INDEX] = idx
	arrays[Mesh.ARRAY_NORMAL] = norm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = data
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var file := BASE + zone + ".res"
	var uid := ResourceLoader.get_resource_uid(file) if FileAccess.file_exists(file) else ResourceUID.INVALID_ID
	var err := ResourceSaver.save(mesh, file, ResourceSaver.FLAG_COMPRESS)
	if uid != ResourceUID.INVALID_ID:
		ResourceSaver.set_uid(file,uid)
	if err != OK:
		printerr("Cannot save ",file)
		quit(1)
	print(zone," ",idx.size()/3," triangles ",mesh.get_aabb())
	total += idx.size()/3
	pos.clear()
	idx.clear()
	norm.clear()
	col.clear()
	uv.clear()
	data.clear()
	frame = Transform3D.IDENTITY

func place(x: float, y: float, z: float, yaw := 0.) -> void:
	frame = Transform3D(Basis(Y, yaw), Vector3(x,y,z))

func rand(a: float,b: float) -> float:
	return rng.randf_range(a,b)

func vary(color: Color, strength := .22) -> Color:
	var value := rand(1.-strength,1.+strength)
	return Color(color.r*value,color.g*value,color.b*value)

# Corners arranged counterclockwise in object space. Godot indices are clockwise.
func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,kind:int,sway:=0.,base:=0.) -> void:
	var offset := pos.size()
	var n := (frame.basis * (b-a).cross(c-a)).normalized()
	if n.is_zero_approx():
		return
	var tri := c.is_equal_approx(d)
	pos.append(frame*a)
	pos.append(frame*b)
	pos.append(frame*c)
	uv.append(Vector2(0,1))
	uv.append(Vector2(1,1))
	uv.append(Vector2(1,0) if not tri else Vector2(.5,0))
	for k in 3 if tri else 4:
		col.append(color)
		norm.append(n)
		data.append(Vector2(kind,base if k<2 else sway))
	idx.append_array(PackedInt32Array([offset,offset+2,offset+1]))
	if not tri:
		pos.append(frame*d)
		uv.append(Vector2(0,0))
		idx.append_array(PackedInt32Array([offset,offset+3,offset+2]))

func panel(p:Vector3,w:float,h:float,color:Color,kind:int) -> void:
	var u := X*w*.5
	var v := Y*h*.5
	face(p-u-v,p+u-v,p+u+v,p-u+v,color,kind)

func box(p:Vector3,size:Vector3,color:Color,kind:=STONE,rot:=Basis.IDENTITY) -> void:
	var u := rot.x*size.x*.5
	var v := rot.y*size.y*.5
	var w := rot.z*size.z*.5
	face(p-u-v+w,p+u-v+w,p+u+v+w,p-u+v+w,color,kind)
	face(p+u-v-w,p-u-v-w,p-u+v-w,p+u+v-w,color,kind)
	face(p+u-v+w,p+u-v-w,p+u+v-w,p+u+v+w,color,kind)
	face(p-u-v-w,p-u-v+w,p-u+v+w,p-u+v-w,color,kind)
	face(p-u+v+w,p+u+v+w,p+u+v-w,p-u+v-w,color,kind)
	face(p-u-v-w,p+u-v-w,p+u-v+w,p-u-v+w,color.darkened(.28),kind)

func pipe(a:Vector3,b:Vector3,r:float,color:=IRON,kind:=STEEL,n:=6,top:=-1.,cap:=false) -> void:
	var dir := (b-a).normalized()
	var ortho := (X if absf(dir.x)<.91 else Y).cross(dir).normalized()
	if top<0.:
		top = r
	var axis := ortho
	for k in n:
		var next := ortho.rotated(dir,TAU*(k+1)/n)
		face(a+axis*r,a+next*r,b+next*top,b+axis*top,color,kind)
		if cap:
			face(b+axis*top,b+next*top,b,b,color,kind)
		axis = next

func beam(a:Vector3,b:Vector3,w:float,c:=IRON,kind:=STEEL,depth:=-1.) -> void:
	var dir := (b-a).normalized()
	var u := (Y if absf(dir.y)<.98 else X).cross(dir).normalized()
	box((a+b)*.5,Vector3(w,w if depth<0 else depth,b.distance_to(a)),c,kind,Basis(u,dir.cross(u),dir))

func ladder(p:Vector3,h:float) -> void:
	for t:float in [-.29,.29]:
		var a := p+X*t
		pipe(a,a+Y*h,.023)
		for y in range(0,int(h),2):
			pipe(a+Y*y,a+Y*y-Z*.27,.02)
	for j in int(h/.28):
		pipe(p-X*.29+Y*(.16+j*.28),p+X*.29+Y*(.16+j*.28),.018,IRON,STEEL,4)

func cable(a:Vector3,b:Vector3,sag:float,r:=.015) -> void:
	var prev := a
	for i in 12:
		var t := float(i+1)/12.
		var pt := a.lerp(b,t)-Y*(4.*sag*t*(1.-t))
		pipe(prev,pt,r,SHADE,STEEL,4)
		prev = pt

func streetlight(p:Vector3,lean:float,height:=5.) -> Vector3:
	var tip := p + Vector3(lean,height,.28)
	pipe(p,tip,.097,GUNMETAL,STEEL,8,.047)
	pipe(p,p.lerp(tip,.14),.141,IRON)
	pipe(tip,tip+Vector3(-.84,.13,.0),.043,GUNMETAL)
	box(tip-X*.89+Y*.1,Vector3(.51,.13,.22),GUNMETAL,STEEL,Basis(Z,-.2))
	box(tip-X*.89+Y*.034,Vector3(.37,.067,.19),CREAM,GLASS)
	beam(tip-Y*.42-X*.66,tip-Y*.42+X*.66,.057,IRON)
	for i:float in [-.58,.58]:
		pipe(tip-Y*.43+X*i,tip-Y*.27+X*i,.049,CREAM,STONE)
	return tip - Y*.29

func window(p:Vector3,w:float,h:float,subdiv:=2) -> void:
	panel(p,w+.14,h+.14,GUNMETAL,STEEL)
	panel(p+Z*.012,w,h,SHADE,VOID)
	for k in subdiv:
		var u := w/subdiv
		var cell := p+X*(u*(k+.5)-w*.5)+Z*.025
		if rng.randf()<.4:
			panel(cell,u-.046,h-.056,vary(GLINT,.33),GLASS)
		elif rng.randf()<.69:
			# Remains of a shattered pane on the jamb.
			var a := cell-X*(u*.47)+Y*(h*.48)
			face(a-Y*rand(.12,h*.69),a+X*rand(.06,u*.76),a,a,vary(GLINT),GLASS)
		if k>0:
			panel(cell-X*(u*.5)+Z*.01,.05,h,GUNMETAL,STEEL)
	box(p-Y*(h*.5+.061),Vector3(w+.23,.122,.31),vary(ROCK),STONE)
	panel(p+Z*.057+Y*(h*.22),w,.048,GUNMETAL,STEEL)

func ivy(p:Vector3,span:float,drop:float,count:int) -> void:
	for i in count:
		var stalk := p+X*rand(-span,span)+Z*rand(.0,.08)
		var length := drop*rand(.31,1.)
		var tone := vary(MOSS,.42)
		for j in maxi(2,int(length*10)):
			var next := stalk + Vector3(rand(-.08,.08),-.094,rand(-.014,.018))
			var width := rand(.04,.137)
			face(next-X*.014,next+X*.014,stalk+X*.018,stalk-X*.018,tone,LEAF)
			for side:float in [-1,1]:
				var end := stalk - Y*width*1.28 + X*(width*side) + Z*.041
				face(stalk-X*width*.53,stalk+X*width*.53,end,end,vary(SAGE,.5),LEAF,.013)
			stalk = next

func reeds(p:Vector3,count:int,h:float,spread:float,seedheads:=false) -> void:
	for i in count:
		var base := p + Vector3(rand(-spread,spread),0,rand(-spread,spread)*.49)
		var size := h*rand(.46,1.21)
		var stem := base+Y*size
		var tone := vary(SAGE,.44)
		if seedheads and i%6==0:
			var end := stem+Y*size*.14
			face(base-X*.007,base+X*.007,stem+X*.005,stem-X*.005,tone,LEAF,.045)
			face(stem-X*.018,stem+X*.018,end+X*.015,end-X*.015,IRON,LEAF,.045,.045)
		for k in 4:
			var side := X.rotated(Y,rand(0.,TAU))
			var drift := side*size*rand(.13,.69)
			var width := side.cross(Y)*size*rand(.012,.036)
			var mid := base + Y*size*.5 + drift*.23
			var tip := base + Y*size*rand(.58,1.12) + drift
			face(base-width,base+width,mid+width*.91,mid-width*.91,tone,LEAF,.012)
			face(mid-width*.91,mid+width*.91,tip,tip,vary(tone),LEAF,.045,.012)

func tree(p:Vector3,h:float,shrub:=false) -> void:
	var root := p+Y*h*(.16 if shrub else .37)+X*h*.063
	pipe(p,root,h*.044,PINE,WOOD,7,h*.023)
	for j in 9:
		var drift := X.rotated(Y,j*2.39)*h*rand(.094,.32)
		var end := root+drift+Y*h*rand(.09,.49)
		var elbow := root.lerp(end,.53)+drift*.36
		pipe(root,elbow,h*.016,PINE,WOOD,4,h*.009)
		pipe(elbow,end,h*.009,PINE,WOOD,4,h*.0021)
		for i in 3:
			var cluster := end+X.rotated(Y,i*2.1)*h*.093 + Y*h*rand(-.07,.07)
			var tone := vary(SAGE if i!=0 else MOSS,.41)
			for k in 4:
				var spread := X.rotated(Y,k*2.39)*rand(.02,.14)*h
				var center := cluster+spread+Y*rand(-.088,.1)*h
				var u := X.rotated(Y,rand(0.,PI))*h*rand(.13,.21)
				var v := Y.rotated(u.normalized(),rand(-1.1,1.1))*h*rand(.12,.19)
				cutouts.append([frame*(center-u-v), frame*(center+u-v),
					frame*(center+u+v), frame*(center-u+v), vary(tone)])

func mill() -> void:
	# Shore-side pump house and a suspended maintenance gallery. There are no
	# low columns in the playable channel directly underneath the overhang.
	box(Vector3(-10.2,.26,-19.4),Vector3(12.6,1.08,7.6),ROCK)
	box(Vector3(-10.71,4.14,-19.7),Vector3(10.73,6.81,6.84),BRICK,CLAY)
	for row in 2:
		for i in 4:
			window(Vector3(-6.62-i*2.39,2.24+row*3.23,-16.24),1.58,2.1,3)
	box(Vector3(-10.51,7.61,-19.7),Vector3(11.12,.24,7.14),ROCK)
	box(Vector3(-9.51,7.87,-19.7),Vector3(8.81,.33,5.24),GUNMETAL,STEEL)
	# The mural occupies the face itself, flush with the plaster. Side and
	# soffit surfaces meet its edges without decals or coplanar overlays.
	var l := Vector3(-5.09,3.04,-16.)
	var r := Vector3(-.43,5.37,-16.)
	face(l,Vector3(r.x,l.y,l.z),r,Vector3(l.x,r.y,r.z),CREAM,MURAL)
	box(Vector3(-2.76,4.205,-16.14),Vector3(4.66,2.33,.27),CREAM,PLASTER)
	for i:float in [-5.27,-.32]:
		box(Vector3(i,4.2,-16.17),Vector3(.32,2.52,.47),BRICK,CLAY)
		box(Vector3(i,4.2,-15.908),Vector3(.089,2.51,.086),IRON,STEEL)
		box(Vector3(i,3.06,-15.921),Vector3(.342,.13,.117),ROCK)
	box(Vector3(-2.91,2.94,-17.71),Vector3(5.58,.2,3.9),CREAM,STONE)
	box(Vector3(-2.91,2.79,-15.89),Vector3(5.64,.18,.18),IRON,STEEL)
	box(Vector3(-2.91,2.858,-15.82),Vector3(5.68,.06,.12),GUNMETAL,STEEL)
	box(Vector3(-2.91,5.48,-17.81),Vector3(5.69,.22,4.04),CREAM)
	box(Vector3(-2.91,5.62,-15.82),Vector3(5.77,.078,.137),IRON,STEEL)
	for j in 3:
		var z := -16.37-j*1.52
		box(Vector3(-4.3,1.26,z),Vector3(.54,3.4,.51),ROCK)
		beam(Vector3(-4.3,.51,z),Vector3(-2.92,2.82,z),.17,GUNMETAL)
		beam(Vector3(-4.,2.74,z),Vector3(-.3,2.74,z),.134,IRON)
		box(Vector3(-.32,4.19,z),Vector3(.131,2.4,.136),IRON,STEEL)
	pipe(Vector3(-3.85,.7,-16.02),Vector3(-3.85,2.82,-16.02),.135)
	# A battered downpipe and struts couple the stacked levels together.
	for x:float in [-3.21,-.57]:
		beam(Vector3(x,3.04,-16.31),Vector3(x,5.37,-16.31),.173,IRON)
	pipe(Vector3(-.14,2.77,-16.28),Vector3(-.14,5.68,-16.28),.061,GUNMETAL)
	for z:float in [-16.49,-19.04]:
		for i in 4:
			var start := Vector3(-.27-i*1.78,5.67,z)
			beam(start,start+Y*1.69,.083,GUNMETAL)
			if i==3:
				continue
			beam(start+Y*1.65,start+Y*1.65-X*1.78,.089,IRON)
			if i!=0 or z< -17.:
				window(start-X*.889+Y*.802,1.51,1.38,3)
			else:
				beam(start+Y*1.59,start-X*1.76,.051,IRON)
				cable(start+Y*1.59-X*.1,start-X*1.59+Y*1.55,1.08)
	# The missing roof section exposes bent purlins and broken rafters.
	for i in 5:
		var a := Vector3(-.33-i*1.36,7.38,-16.49)
		var b := a-1.42*Z+Y*(.64 if i>0 else .19)
		beam(a,b,.092,IRON)
		beam(b,a-2.64*Z,.092,IRON)
		if i>1:
			var length := 1.31 if i==2 else 1.49
			box((a+b)*.5+X*.68+Y*.054,Vector3(1.38,.074,length),GUNMETAL,STEEL,Basis(X,.42))
	beam(Vector3(-4.27,8.04,-17.9),Vector3(-.96,8.04,-17.9),.073,IRON)
	beam(Vector3(-1.48,7.36,-16.38),Vector3(-.23,7.13,-16.03),.088,IRON)
	ladder(Vector3(-5.74,.81,-15.72),7.42)
	# An old exhaust stack with an iron cap and retaining hoops.
	chimney(Vector3(-6.59,7.5,-19.3),7.65,.66)
	pipe(Vector3(-3.72,7.65,-17.91),Vector3(-3.54,10.43,-17.91),.046)
	for k in 4:
		beam(Vector3(-4.1,10.28-k*.13,-17.91),Vector3(-3.01,10.28-k*.13,-17.91),.023)
	cable(Vector3(-3.55,9.43,-17.91),Vector3(-13.1,7.79,-16.4),1.56)
	cable(Vector3(-.27,7.32,-16.42),Vector3(-3.55,9.43,-17.91),1.04)
	cable(Vector3(-.27,7.32,-16.42),Vector3(-.07,5.96,-16.27),.15)
	ivy(Vector3(-4.82,5.67,-15.73),.52,.79,8)
	ivy(Vector3(-.61,5.68,-15.73),.35,.49,9)
	ivy(Vector3(-3.63,7.45,-16.3),.92,1.62,14)
	ivy(Vector3(-3.93,2.96,-15.68),.94,1.42,14)
	reeds(Vector3(-1.11,5.54,-16.11),16,.53,.74)
	reeds(Vector3(-4.98,7.7,-16.83),32,.66,1.51)
	tree(Vector3(-2.5,4.83,-18.48),5.03)
	tree(Vector3(-5.33,.61,-15.57),2.25,true)
	reeds(Vector3(-4.1,.71,-15.31),31,1.28,.6)
	reeds(Vector3(-4.3,-.13,-14.53),31,1.16,.71,true)

func chimney(p:Vector3,h:float,r:float) -> void:
	var top := p+Y*h
	pipe(p,top,r,BRICK,CLAY,16,r*.66)
	for i in 6:
		var mid := p.lerp(top,(i+1)/6.)
		pipe(mid-Y*.079,mid+Y*.065,r*(1.015-.34*(i+1)/6.),GUNMETAL,STEEL,16)
	pipe(top,top+Y*.27,r*.73,ROCK,STONE,16)
	pipe(top+Y*.27,top+Y*.39,r*.76,GUNMETAL,STEEL,16)

func boat(p:Vector3,yaw:float,tilt:float,color:Color) -> void:
	var prev := frame
	frame = prev * Transform3D(Basis(Y,yaw)*Basis(Z,tilt),p)
	for i in 9:
		var z := .91-i*.236
		var w := .49*(1.-pow(float(i)/9.,2.54))
		var w2 := .49*(1.-pow(float(i+1)/9.,2.54))
		var a := Vector3(w,.21+.14*pow(float(i)/9.,3.),z)
		var b := Vector3(w2,.21+.14*pow(float(i+1)/9.,3.),z-.236)
		for s:float in [-1,1]:
			var sign_x := Vector3(s,1,1)
			var c := Vector3(w*.67,-.08,z)
			var d := Vector3(w2*.67,-.08,z-.236)
			face(c*sign_x,d*sign_x,b*sign_x,a*sign_x,color,WOOD)
			beam(a*sign_x,b*sign_x,.037,PINE,WOOD)
		if i==2 or i==6:
			box(Vector3(0,.15,z),Vector3(w*1.81,.044,.21),PINE,WOOD)
	box(Vector3(0,.08,.91),Vector3(.92,.26,.06),color,WOOD)
	beam(Vector3(-.32,.19,.81),Vector3(.39,.29,-.72),.04,PINE,WOOD)
	frame = prev

func waterfront() -> void:
	# Warped planks and broken supports jut into the left cove.
	for i in 25:
		if i in [3,9,13,14,19]: continue
		var p := Vector3(-3.71+rand(-.078,.078),.419+rand(-.024,.024),-9.83-i*.237)
		box(p,Vector3(rand(1.26,1.67),.081,.21),vary(PINE),WOOD,Basis(Z,-.052 if i!=10 else .38))
	for s:float in [-4.33,-3.15]:
		beam(Vector3(s,.308,-9.83),Vector3(s,.308,-15.56),.117,PINE,WOOD)
		for i in 4:
			var foot := Vector3(s,-.39,-9.93-i*1.74)
			var end := foot+Vector3(rand(-.12,.12),rand(1.,1.43),.06)
			pipe(foot,end,.082,PINE,WOOD,8,.068,true)
			pipe(end-Y*.125,end-Y*.082,.075,IRON)
	cable(Vector3(-3.1,.76,-13.41),Vector3(-3.07,.72,-15.13),.44)
	boat(Vector3(-2.56,.014,-12.45),.23,-.27,Color("3b7779"))
	# Road deck at the right collapsed into the lake. Broken reinforcement
	# and expansion joints are visible between the surviving piers.
	for i in 3:
		var x := 5.86+i*5.61
		var p := Vector3(x,.66,-22.)
		box(p,Vector3(.82,2.31,4.34),ROCK)
		box(p+Y*1.11,Vector3(1.42,.37,4.61),CREAM)
		if i!=2:
			box(p+Y*1.54+X*2.78,Vector3(5.56,.54,4.85),ROCK)
			box(p+Y*1.824+X*2.78,Vector3(5.56,.046,4.27),GUNMETAL)
			for j in 4:
				box(p+Y*1.852+X*(.69+j*1.4),Vector3(.84,.018,.12),CREAM)
				reeds(p+Y*1.8+X*(.68+j*1.38)+Z*1.87,8,.51,.51)
		for j in 3:
			var a := p+Z*2.38+Y*1.84+X*(j*1.87)
			beam(a,a+Y*.79,.058,IRON)
			beam(a+Y*.78,a+Y*.78+X*1.88,.046,GUNMETAL)
		if i==0:
			beam(p-X*.11+Y*1.42,p-X*1.67+Y*.51,.42,ROCK,STONE,1.32)
			for k in 11:
				var a := p-X*.53+Y*1.61+Z*rand(-2.21,2.21)
				pipe(a,a-X*rand(.43,1.57)-Y*rand(.02,.86),.021,IRON,STEEL,4)
		ivy(p+Y*1.87+Z*2.47,.84,1.11,9)
	var a := streetlight(Vector3(5.97,2.48,-20.4),-.49,4.26)
	var b := streetlight(Vector3(13.45,2.48,-20.4),.96,4.84)
	cable(a,b,1.44)
	cable(a+X*.47,a+X*.84-Y*3.76,.41)
	cable(a-X*.47,Vector3(8.47,10.64,-44.03),2.77,.021)
	boat(Vector3(4.32,.08,-17.36),1.74,.29,Color("ac6141"))
	reeds(Vector3(4.49,-.072,-18.61),51,1.35,1.08,true)
	reeds(Vector3(3.77,-.082,-15.9),23,.91,.85,true)
	car(Vector3(8.02,2.58,-21.67),1.12)
	car(Vector3(14.55,2.55,-22.72),-1.43)

func car(p:Vector3,yaw:float) -> void:
	var prev := frame
	frame = prev*Transform3D(Basis(Y,yaw)*Basis(Z,-.102),p)
	var paint := vary(Color("7f5342"))
	box(Y*.44,Vector3(1.69,.57,4.07),paint,STEEL)
	box(Y*1.37,Vector3(1.45,.089,1.84),paint,STEEL)
	for s:float in [-1.,1.]:
		for t:float in [-1.,1.]:
			beam(Vector3(.81*s,.67,1.35*t),Vector3(.69*s,1.36,.88*t),.073,paint)
			var a := Vector3(.74*s,.32,1.35*t)
			pipe(a,a+X*s*.17,.33,SHADE,VOID,12,.32,true)
			pipe(a+X*s*.16,a+X*s*.19,.19,IRON,STEEL,8,.19,true)
		box(Vector3(0,.44,2.05*s),Vector3(1.36,.21,.03),SHADE,VOID)
	reeds(Vector3(.43,.64,.04),13,1.03,.44)
	frame = prev

func seawall(side:float,z:float,x:float,length:float) -> void:
	frame = Transform3D.IDENTITY
	var p := Vector3((x+14.)*side,.19,z)
	box(p,Vector3(28.,1.24,length),ROCK)
	box(p+Y*.64,Vector3(27.84,.1,length-.11),MOSS)
	for j in int(length/2.5):
		var base := Vector3(side*(x+.13),.26,z-length*.5+1.24+j*2.5)
		box(base,Vector3(.51,1.31,2.41),vary(ROCK),STONE,Basis(X,rand(-.061,.041)))
		for i in 3:
			var size := rand(.29,.98)
			var pos3 := base+Vector3(-side*rand(.16,.88),-.19,rand(-1.,1.))
			box(pos3,Vector3(size*.73,size*.55,size),vary(ROCK),STONE,Basis.from_euler(Vector3(rand(-.52,.46),rand(-.67,.67),.4)))
		if j%2==0:
			reeds(base+Y*.59,5,rand(.39,1.27),.87)

func residence(wings:int,floors:int,material:Color,kind:int,ruin:=false) -> void:
	# Several stair cores with balconies, missing outer bays and partial slabs.
	var width := wings*3.1
	box(Vector3(0.,-.59,-3.18),Vector3(width+.31,1.31,6.76),ROCK)
	for level in floors:
		var y := 1.49+level*3.
		var missing := ruin and level>floors-3
		var amount := wings-1 if missing else wings
		var wall := Vector3(-1.55 if missing else 0.,y,-3.18)
		box(wall,Vector3(width-(3.1 if missing else .0),2.96,6.36),material,kind)
		box(wall+Y*1.49,Vector3(width+.3-(3.12 if missing else 0.),.18,6.72),ROCK)
		for i in amount:
			var p := Vector3((i+.5)*3.1-width*.5,y+.09,.031)
			window(p,1.76,1.63,2)
			if level!=0 and (i+level/2)%3==0:
				box(p-Y*1.16+Z*.56,Vector3(2.42,.16,1.31),CREAM)
				box(p-Y*.68+Z*1.15,Vector3(2.36,.86,.08),vary(Color("84989c")),STEEL)
				for s:float in [-1,1]:
					beam(p+X*1.13*s-Y*.26,p+X*1.13*s-Y*.26+Z*1.21,.065,GUNMETAL)
		if missing:
			var section := Vector3(width*.5-3.1,y-1.42,-2.14)
			box(section+X*1.35-Y*.64,Vector3(3.21,.174,4.27),ROCK,STONE,Basis(Z,-.42))
			for j in 7:
				var p := section+Z*rand(-1.93,1.9)
				pipe(p,p+Vector3(rand(1.3,2.61),rand(-1.1,.12),.03),.029,IRON,STEEL,4)
	# End wall windows seen while approaching the development.
	var prev := frame
	for s:float in [-1,1]:
		frame=prev*Transform3D(Basis(Y,PI*.5*s),Vector3(width*.5*s,0.,-3.2))
		for y in floors:
			if s==1 and ruin and y>floors-3: continue
			for i:float in [-1.4,1.4]:
				window(Vector3(i,1.49+y*3.,.039),1.27,1.51)
	frame=prev
	box(Vector3(-width*.24,floors*3.+.81,-3.4),Vector3(3.2,1.57,3.8),material,kind)
	pipe(Vector3(-1.,floors*3.,-4.1),Vector3(-.84,floors*3.+3.81,-4.1),.065)
	for k in 3:
		beam(Vector3(-1.5,floors*3.+3.56-k*.39,-4.1),Vector3(-.38,floors*3.+3.56-k*.39,-4.1),.035)
	ivy(Vector3(-2.01,floors*3.+.19,.25),1.41,2.98,9)
	if ruin: tree(Vector3(width*.45,3.,-1.),6.2)

func cabin(w:float,h:float,roof:Color) -> void:
	box(Vector3(0,h*.5,-2.7),Vector3(w,h,5.4),CREAM,PLASTER)
	face(Vector3(-w*.5,h,0),Vector3(w*.5,h,0),Vector3(0,h+1.84,0),Vector3(0,h+1.84,0),BRICK,CLAY)
	for s:float in [-1,1]:
		box(Vector3(s*w*.25,h+.88,-2.7),Vector3(w*.65,.16,6.04),roof,STEEL,Basis(Z,-s*atan(3.68/w)))
		window(Vector3(s*w*.31,h*.56,.025),1.22,1.47)
	window(Vector3(0,h+.64,.027),.86,.69)
	box(Vector3(0,1.04,.061),Vector3(1.13,2.08,.23),PINE,WOOD)
	box(Vector3(0,2.32,.37),Vector3(1.69,.13,1.43),roof,STEEL,Basis(X,.13))
	box(Vector3(-w*.29,h+1.05,-2.93),Vector3(.57,2.57,.61),BRICK,CLAY)
	ivy(Vector3(-w*.47,h+.18,.29),.48,2.03,5)

func neighborhood() -> void:
	seawall(-1.,-48.,10.04,34.)
	place(-12.2,.87,-51.9,1.31)
	residence(5,5,Color("cca174"),PLASTER,true)
	place(-11.94,.87,-37.4,1.04)
	cabin(7.38,3.78,Color("597772"))
	place(-13.47,.87,-45.3)
	tree(Vector3.ZERO,7.77)
	place(-13.92,.87,-60.21,.47)
	streetlight(Vector3(1.84,0.,4.69),-.41)
	reeds(Vector3(0.,-.13,.44),24,1.58,2.81)
	place(-21.8,.87,-44.5,.51)
	residence(3,7,BRICK,CLAY)
	place(-12.,.87,-56.,1.3)
	boat(Vector3(1.71,.078,.64),.33,.27,Color("495c67"))
	place(-11.48,.87,-54.,1.42)
	# District heating pipes running beside the old service road.
	for j in 2:
		var p := Vector3(-9.,1.16+j*.47,.11)
		pipe(p,p+X*21.,.196,IRON,STEEL,9)
		for k in 9:
			pipe(p+X*(k*2.5),p+X*(k*2.5+.11),.233,GUNMETAL,STEEL,9)
			if j==0:
				beam(p+X*(k*2.5),p+X*(k*2.5)-Y*1.24,.17,GUNMETAL)

func tower() -> void:
	var color := Color("9d6044")
	# Tapered steel lattice, central riser, radial braces and riveted tank.
	pipe(Vector3.ZERO,Y*10.,.57,ROCK,STONE,14,.43)
	for j in 6:
		var d := X.rotated(Y,TAU*j/6.)
		var next := X.rotated(Y,TAU*(j+1)/6.)
		pipe(d*2.08,d*1.54+Y*9.31,.119,GUNMETAL,STEEL,6)
		pipe(d*2.08-Y*.16,d*2.02+Y*.72,.31,ROCK,STONE,7)
		for i in 3:
			var r := 2.08-.18*i
			var y := 3.08*i
			beam(d*r+Y*y,next*(r-.18)+Y*(y+3.08),.068,GUNMETAL)
			beam(next*r+Y*y,d*(r-.18)+Y*(y+3.08),.068,IRON)
			beam(d*r+Y*y,next*r+Y*y,.12,IRON)
	pipe(Y*8.75,Y*10.26,1.24,color,STEEL,28,2.51)
	pipe(Y*10.26,Y*14.19,2.51,color,STEEL,28)
	for i:float in [10.26,11.46,12.77,14.18]:
		pipe(Y*i,Y*(i+.083),2.56,GUNMETAL,STEEL,28)
	pipe(Y*9.74,Y*9.9,2.88,GUNMETAL,STEEL,28)
	for i in 24:
		var a := X.rotated(Y,TAU*i/24.)*2.76
		var b := X.rotated(Y,TAU*(i+1)/24.)*2.76
		beam(a+Y*9.84,a+Y*10.64,.043,GUNMETAL)
		beam(a+Y*10.64,b+Y*10.64,.041,IRON)
		beam(a+Y*9.74,a*.47+Y*9.19,.079,GUNMETAL)
	pipe(Y*14.18,Y*14.41,2.79,GUNMETAL,STEEL,28)
	pipe(Y*14.41,Y*15.61,2.82,Color("667571"),STEEL,28,.32)
	pipe(Y*15.54,Y*15.87,.35,GUNMETAL,STEEL,12,.31,true)
	pipe(Y*15.8,Y*16.89,.044)
	ladder(Vector3(-.48,.06,2.09),9.78)
	ladder(Vector3(.84,9.79,2.61),4.97)
	cable(Vector3(-1.55,9.92,.1),Vector3(8.63,7.51,-11.5),1.49)
	cable(Vector3(1.55,9.81,1.43),Vector3(5.43,4.98,9.63),2.18)
	box(Vector3(0.,.29,.21),Vector3(5.3,.51,5.52),ROCK)
	ivy(Vector3(-2.02,.52,3.01),.68,.91,9)

func hangar(width:float,depth:float) -> void:
	box(Vector3(0.,-.63,-depth*.5),Vector3(width+.67,1.36,depth+.53),ROCK)
	var r := width*.5
	var mid := Vector3(0.,3.31,0.)
	for s:float in [-1,1]:
		box(Vector3(s*r,1.67,-depth*.5),Vector3(.41,3.44,depth),CREAM,PLASTER)
		box(Vector3(s*r*.76,1.68,0),Vector3(.5*r,3.36,.46),CREAM,PLASTER)
		box(Vector3(s*r*.51,1.61,-.19),Vector3(.32*r,3.19,.17),Color("52716e"),STEEL)
	for j in 16:
		var a := mid+X.rotated(Z,PI*j/16.)*r
		var b := mid+X.rotated(Z,PI*(j+1)/16.)*r
		face(a,b,mid,mid,CREAM,PLASTER)
		if j not in [5,6]:
			face(a,b,b-Z*depth,a-Z*depth,ROCK,STONE)
		for i in 5:
			var shift := Z*i*depth*.25
			beam(a-shift,b-shift,.18,GUNMETAL)
	for i in 4:
		window(Vector3((i-1.5)*1.57,4.27,.031),1.28,1.01)
	ivy(Vector3(-r*.59,3.5,.23),1.47,2.68,8)

func garages(n:int) -> void:
	for i in n:
		var p := X*(i-float(n-1)*.5)*3.79
		box(p+Y*1.57-Z*2.53,Vector3(3.77,3.14,5.06),BRICK,CLAY)
		box(p+Y*3.17-Z*2.5,Vector3(3.81,.18,5.52),ROCK)
		panel(p+Y*1.32+Z*.024,3.16,2.64,SHADE,VOID)
		for j:float in [-1,1]:
			var angle := 0. if i!=1 else -.83*j
			var base := p+Y*1.32+X*1.57*j+Z*.081
			box(base-X.rotated(Y,angle)*.78*j,Vector3(1.51,2.58,.11),vary(Color("527171"),.39),STEEL,Basis(Y,angle))
		if i%2==0:
			reeds(p+Y*3.21,12,.69,1.46)

func factory() -> void:
	seawall(1.,-47.6,9.05,22.4)
	place(10.23,.86,-45.7,-.28)
	tower()
	place(15.09,.86,-53.47,-1.23)
	hangar(10.3,15.2)
	place(10.97,.92,-37.12,-.23)
	reeds(Vector3.ZERO,41,1.14,1.42)
	ivy(Vector3(-.63,0.,.75),1.04,1.07,8)
	place(13.9,.86,-39.62,-.51)
	streetlight(Vector3(.22,.0,-3.26),1.01)
	tree(Vector3(-2.41,0.,-1.68),4.22)
	place(18.5,.86,-45.,-.91)
	garages(3)
	place(8.84,.82,-52.34)
	tree(Vector3.ZERO,2.78,true)
	place(11.9,.87,-54.63,-1.32)
	car(Vector3.ZERO,-.11)

func works() -> void:
	# Brick boiler house. Gaps in the stepped roof leave only the trusses.
	box(Vector3(0.,3.26,-5.7),Vector3(18.,6.52,11.4),BRICK,CLAY)
	for i in 5:
		var x := i*3.6-7.2
		if i!=4:
			face(Vector3(x-1.8,6.52,0),Vector3(x+1.8,6.52,0),Vector3(x+1.8,8.94,0),Vector3(x+1.8,8.94,0),BRICK,CLAY)
			box(Vector3(x,7.76,-5.67),Vector3(4.44,.15,11.73),GUNMETAL,STEEL,Basis(Z,.59))
		for j in 3:
			var a := Vector3(x-1.8,6.52,-5.7*j)
			beam(a,a+Vector3(3.6,2.42,0),.147,IRON)
			beam(a+X*3.6,a+Vector3(3.6,2.42,0),.16,GUNMETAL)
		window(Vector3(x,3.27,.025),2.51,4.78,4)
		box(Vector3(x-1.74,3.25,.04),Vector3(.28,6.53,.47),BRICK,CLAY)
	chimney(Vector3(-5.89,6.51,-8.63),17.81,1.28)
	chimney(Vector3(.07,6.51,-8.71),12.27,1.12)
	ladder(Vector3(8.81,.04,.32),7.44)
	tree(Vector3(7.7,5.91,-2.97),5.58)

func outskirts() -> void:
	seawall(-1.,-94.,16.8,41.)
	place(-20.87,.87,-98.,1.11)
	works()
	place(-19.9,.87,-80.,1.19)
	garages(3)
	place(-21.36,.87,-111.,.99)
	cabin(6.7,3.11,IRON)
	seawall(1.,-82.,14.59,34.)
	place(19.52,.87,-77.,-.94)
	residence(4,4,Color("b8b8b1"),PLASTER,true)
	place(18.84,.87,-91.,-1.06)
	hangar(8.01,17.41)
	# A battery of linked grain silos and elevated conveyor on the far bank.
	seawall(1.,-167.,27.,48.)
	place(33.81,.87,-168.,-.94)
	for i in 4:
		var p := Vector3((i-1.5)*5.97,0.,0.)
		pipe(p,p+Y*17.,2.85,CREAM,PLASTER,16)
		pipe(p+Y*17.,p+Y*18.78,2.89,GUNMETAL,STEEL,16,.47,true)
	pipe(Vector3(-9.,19.,0.),Vector3(11.45,19.,0.),.41,IRON,STEEL,8)
	box(Vector3(13.4,10.67,-.31),Vector3(4.,21.34,4.69),BRICK,CLAY)
	for i in 6:
		window(Vector3(13.4,1.81+i*3.24,2.07),2.,1.9)
	beam(Vector3(14.,17.42,0.),Vector3(17.,8.21,-14.),1.51,GUNMETAL)
	seawall(-1.,-187.,31.,33.)
	place(-39.,.87,-187.,1.3)
	residence(4,6,CREAM,PLASTER)
	seawall(-1.,-286.,51.,29.)
	place(-58.,.87,-286.,1.38)
	hangar(14.1,27.)
	seawall(1.,-313.,57.,29.)
	place(67.,.87,-313.,-1.41)
	residence(5,5,BRICK,CLAY,true)

func greens() -> void:
	# Shoreline debris and floating rosettes leave an open centre lane.
	for side:float in [-1,1]:
		for i in 14:
			var p := Vector3(side*rand(.49,.85),.025,rand(-1.51,-.08))
			var size := rand(.025,.079)
			var color := vary(Color("748449"),.39)
			var a := rand(0.,TAU)
			for k in 8:
				var u := X.rotated(Y,a+k*.74)*size
				var v := X.rotated(Y,a+(k+1)*.74)*size
				face(p+u,p+v,p,p,color,PAD,.008,.008)
			if i%6==0:
				for k in 6:
					var v := X.rotated(Y,k*TAU/6.)*size*.5
					face(p-v*.52,p+v*.52,p+v.cross(Y)+Y*.046,p+v.cross(Y)+Y*.046,Color("eedaa8"),PAD,.008,.008)
		reeds(Vector3(side*1.03,-.08,-1.34),14,.38,.29,true)
		for j in 35:
			var p := Vector3(side*rand(3.14,4.93),.011,rand(-15.4,-12.1))
			var d := Vector3(rand(-.17,.23),.009,rand(-.32,.34))
			beam(p,p+d,rand(.023,.08),vary(PINE),WOOD,.018)
		for j in 23:
			var p := Vector3(side*rand(3.16,4.28),rand(.01,.17),-14.47+rand(-.41,.84))
			box(p,Vector3(rand(.08,.46),rand(.08,.47),rand(.06,.32)),vary(ROCK),STONE,Basis.from_euler(Vector3(rand(-1.,1.),rand(.1,2.1),rand(-.3,.51))))
	# A broken oak clings to the east of the bridge.
	tree(Vector3(7.46,2.46,-23.11),4.61)
	tree(Vector3(5.41,.1,-20.47),2.89,true)
	ivy(Vector3(6.41,2.54,-19.49),1.22,1.14,19)
	for k in 9:
		reeds(Vector3(5.43+rand(-.68,.78),-.11,-22.+rand(-1.73,2.1)),14,rand(.51,1.46),.68,true)
