# Meter-scale meshes. Only the shoreline and distant ridges are unique per biome.
extends RefCounted

var key: int
var rng := RandomNumberGenerator.new()
var noise := FastNoiseLite.new()
var grain := FastNoiseLite.new()
var quality: int

var vertices := PackedVector3Array()
var texcoords := PackedVector2Array()
var shades := PackedColorArray()
var indices := PackedInt32Array()


func _init(id:int, level:int) -> void:
	key = id
	quality = level
	rng.seed = 3071+key*997
	noise.seed = rng.randi_range(0,10000)
	noise.frequency = .046
	noise.fractal_octaves = 5
	noise.fractal_gain = .54
	grain.seed = rng.randi_range(0,10000)
	grain.frequency = .0028
	grain.fractal_octaves = 8
	grain.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	grain.fractal_gain = .51

func point(v:Vector3, uv:=Vector2.ZERO, c:=Color.WHITE) -> void:
	vertices.append(v)
	texcoords.append(uv)
	shades.append(c)

func face(i:int, step:int) -> void:
	indices.append_array(PackedInt32Array([i, i+step, i+1, i+1, i+step, i+step+1]))

func build(upward:=false, radial:=false) -> ArrayMesh:
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for i in range(0,indices.size(),3):
		var a := indices[i]
		var b := indices[i+1]
		var c := indices[i+2]
		var n := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a]).normalized()
		if (upward and n.y<0) or (radial and n.dot(vertices[a])<0.):
			n = -n
		normals[a] += n
		normals[b] += n
		normals[c] += n
	for i in normals.size():
		if normals[i].length_squared()<.00000000001:
			normals[i] = vertices[i].normalized() if radial else Vector3.UP
		else:
			normals[i] = normals[i].normalized()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = texcoords
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	vertices = PackedVector3Array()
	texcoords = PackedVector2Array()
	shades = PackedColorArray()
	indices = PackedInt32Array()
	return result

func ridge_mesh() -> ArrayMesh:
	var count := 166+quality*47
	var depth := 15+quality*4
	for row in 2:
		var base := vertices.size()
		for j in depth+1:
			var t := float(j)/depth
			for i in count+1:
				var u := float(i)/count * 2.-1.
				var x := u * (860.+absf(u)*520.)
				var z := -823.-row*416.-t*503. + sin(x*.007+row)*83.
				var folds := grain.get_noise_2d(x*.84,z*.88)*.62+noise.get_noise_2d(x*.45,z*.33)*.14
				var summit := absf(u-.18)*1.24+.32
				if key == 3:
					summit = 1.03-1.42*absf(u+.06)
				if key == 2:
					summit = smoothstep(.1,.45,absf(u))*.69
				var h:float = (summit + folds)*[158.,79.,125.,273.,185.][key]*(.51+row*.46)
				if key == 2:
					h *= smoothstep(.16,.42,u)
				var y := (smoothstep(0.,.86,t)*.79+.21*sin(t*PI))*h - 8.
				point(Vector3(x,y,z))
				if i<count and j<depth:
					face(base+j*(count+1)+i,count+1)
	return build(true)

func coast(side:float, distance:float) -> float:
	var d := maxf(distance,0.)
	var curve := .5+.5*sin(.049*d-1.6*side) * cos(.017*d)
	var width:float = [11.,4.,14.,16.,12.][key] + d*.14
	if key == 2 and side<0.:
		width += 84.
	var rough := noise.get_noise_2d(distance*.76,side*76.)*2.7
	return width + curve*width*.47 + rough

func elevation(side:float, d:float, inland:float) -> float:
	var h:float = [.56,.38,.76,.72,.51][key]
	var foothill := smoothstep(-1.,15.,inland)
	var ripple := noise.get_noise_2d(d*.75,inland*side)
	var fold := grain.get_noise_2d(d*1.72,inland*2.3*side)
	var peak := sin(d*.014+side*2.1)*.43+.75
	return -.33+minf(4.,inland)*.19 + foothill * (ripple*3.1 + 1.6) + maxf(inland-8.,0.)*h*(peak*.68 + fold*.57 + ripple*.34)

func coast_mesh() -> ArrayMesh:
	var count := 105+quality*32
	var depth := 19+quality*4
	for side in [-1.,1.]:
		var base := vertices.size()
		for j in depth+1:
			var t := float(j)/depth
			var inland := pow(t,2.52) * 389. - 2.
			for i in count+1:
				var u := float(i)/count
				var d := u*(233.+u*821.)-28.
				var x:float = (coast(side,d)+inland)*side
				var y := elevation(side,d,inland)
				point(Vector3(x,y,-d))
				if j<depth and i<count:
					face(base+j*(count+1)+i,count+1)
	return build(true)

func tree_mesh() -> ArrayMesh:
	for j in 3:
		var angle := PI*j/3.
		var dir := Vector3(cos(angle),0,sin(angle))*.30
		var b := vertices.size()
		point(-dir,Vector2(0,1))
		point(dir,Vector2(1,1))
		point(-dir+Vector3.UP,Vector2(0,0))
		point(dir+Vector3.UP,Vector2(1,0))
		face(b,2)
	return build()

func forest() -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for side in [-1.,1.]:
		for i in 560+quality*160:
			var d := pow(rng.randf(),1.42)*590.-11.
			var inland := rng.randf_range(3.,16.+d*.17)
			var p := Vector3(side*(coast(side,d)+inland), maxf(-.44,elevation(side,d,inland)-1.6),-d)
			var size := rng.randf_range(4.5,12.)*(1.+d*.002)
			if key==3: size *= .82
			var basis := Basis(Vector3.UP,rng.randf()*PI).scaled(Vector3(size*rng.randf_range(.62,1.37),size,size))
			transforms.append(Transform3D(basis,p))
	return transforms

func boulder(faceted:bool, seed_offset:float, distant:=false, pebble:=false) -> ArrayMesh:
	var stacks := 8 if faceted else 13
	var segments := 13 if faceted else 21
	if distant:
		stacks = 5+quality
		segments = 7+quality*2
	if pebble:
		stacks = 3+roundi(quality*.67)
		segments = 5+quality
	for i in stacks+1:
		var angle := float(i)/stacks*PI
		for j in segments+1:
			var longitude := float(j)/segments*TAU
			var v := Vector3(cos(longitude)*sin(angle), cos(angle), sin(longitude)*sin(angle))
			var displacement := .27*noise.get_noise_3dv(v*36.+Vector3.ONE*seed_offset)
			v *= .88 + displacement
			v.x += v.y*.21
			v.y = minf(v.y,.43+v.z*.24+displacement*.55)
			if faceted:
				v.y = maxf(v.y,-.35+v.x*.15)
			point(v)
			if i<stacks and j<segments:
				var k := i*(segments+1)+j
				# The rings collapse to a point at either pole. Omit the
				# degenerate triangle there to avoid zero-area normals.
				if i>0:
					indices.append_array(PackedInt32Array([k,k+segments+1,k+1]))
				if i+1<stacks:
					indices.append_array(PackedInt32Array([k+1,k+segments+1,k+segments+2]))
	return build(false,true)

func rocks(variant:int) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for side in [-1.,1.]:
		for j in 24+quality*11:
			var size := rng.randf_range(.055,.41)
			var x := rng.randf_range(.4,2.7)
			var z := 1.12-.41*x+rng.randf_range(-.64,.71)
			var p := Vector3(side*x,-.04,z)
			if j==0:
				p = Vector3(side*(.65+variant*.22),.009,.35-variant*.23)
				size = .36+variant*.07
			var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(size,size*rng.randf_range(.54,1.34),size*rng.randf_range(.7,1.24)))
			transforms.append(Transform3D(b,p))
		for j in 43:
			var d := pow(rng.randf(),1.37)*487.
			var span := 3.9 if key!=4 else 6.5
			var size := rng.randf_range(.32,span)
			var x := maxf(.14*d+5.,coast(side,d)+rng.randf_range(-span,4.))
			if key==1: size *= .51
			var p := Vector3(side*x,.01,-d)
			var y := rng.randf_range(.17,1.4)*size
			if key==4 and j%5==0:
				y *= 3.9
			var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(size,y,size*.77))
			transforms.append(Transform3D(b,p))
	return transforms

func grass() -> ArrayMesh:
	for side in [-1.,1.]:
		for tuft in 48:
			var x := rng.randf_range(.66,2.2)
			var center := Vector3(side*x,.067,rng.randf_range(.52,1.14)-.14*x)
			for i in 19:
				var p := center + Vector3(rng.randf_range(-.08,.08),0.,rng.randf_range(-.07,.07))
				var h := rng.randf_range(.1,.37)
				var dir := Vector3(rng.randf_range(-.18,.18),h,rng.randf_range(-.16,.16))
				var c := Color(1.,rng.randf_range(.59,1.),.52)
				var b := vertices.size()
				point(p,Vector2.ZERO,c)
				point(p+Vector3.RIGHT*.011,Vector2.RIGHT,c)
				point(p+dir*.42+Vector3.UP*h*.18,Vector2(.0,.54),c)
				point(p+dir*.42+Vector3.UP*h*.18+Vector3.RIGHT*.011,Vector2(.1,.54),c)
				point(p+dir,Vector2.ONE,c)
				face(b,2)
				indices.append_array(PackedInt32Array([b+2,b+4,b+3]))
	return build(true)

func palms() -> ArrayMesh:
	for i in 62:
		var d := rng.randf_range(8.,322.)
		var offset := rng.randf_range(2.,6.)
		var base := Vector3(coast(1.,d)+offset, elevation(1.,d,offset)-.6,-d)
		var h := rng.randf_range(5.1,14.4)
		var bend := rng.randf_range(.31,.82)
		var b := vertices.size()
		var peak := Vector3.ZERO
		for j in 9:
			var t := float(j)/8
			peak = base + Vector3(-sin(t*1.76)*h*bend,h*t,0.)
			for k in 6:
				var angle := k*TAU/5
				point(peak+Vector3(cos(angle),0.,sin(angle))*(.21-.12*t),Vector2.ZERO,Color(.39,.2,.1))
				if k<5 and j<8: face(b+j*6+k,6)
		for j in 14:
			var angle := TAU*j/14.
			var dir := Vector3(cos(angle),0.,sin(angle))
			var across := dir.cross(Vector3.UP)
			var rise := rng.randf_range(.52,3.8)
			var span := rng.randf_range(2.,4.7)
			b = vertices.size()
			for k in 9:
				var t := float(k)/8.
				var p := peak + dir*span*t + Vector3.UP*(rise*t-2.67*t*t)
				var w := .47*sin(t*PI)
				point(p-across*w,Vector2(t,t))
				point(p+across*w,Vector2(1.,t))
				if k<8: face(b+k*2,2)
	return build(true)

func water() -> ArrayMesh:
	var half := 36+quality*8
	var length := 57+quality*8
	for j in length+1:
		var z := float(j)/length
		for i in half*2+1:
			var x := float(i)/half - 1.
			point(Vector3(x*8.+pow(absf(x),7.)*signf(x)*1900.,0.,4.-z*14.-pow(z,8.)*1960.))
			if i<half*2 and j<length:
				face(j*(half*2+1)+i,half*2+1)
	return build(true)

func crown() -> ArrayMesh:
	var n := 86
	for i in n+1:
		var a := TAU*i/n
		var dir := Vector3(cos(a),0.,sin(a))
		var h := .08+.47*pow(rng.randf(),3.)
		point(dir*.65-Vector3.UP*.035,Vector2(a,0.))
		point(dir*.91+Vector3.UP*.067,Vector2(a,.52))
		point(dir*(1.+h*.69)+Vector3.UP*h,Vector2(a,1.))
		if i<n:
			face(i*3,3)
			face(i*3+1,3)
	return build(true)

# The launch shingle slopes into a narrow weedy shelf. This is separate from
# the far banks so neither geometry nor shadows are submitted after takeoff.
func _floor_level(x:float,z:float) -> float:
	return -.27+z*.17+.042*absf(x)-.038*maxf(-z,0.)*maxf(-z,0.)+noise.get_noise_2d(x*42.,z*42.)*.078

func lakebed() -> ArrayMesh:
	const WIDTH := 64
	const DEPTH := 48
	for row in DEPTH+1:
		var t := float(row)/DEPTH
		var z := 2.-t*4.-t*t*10.
		for column in WIDTH+1:
			var u := float(column)/WIDTH * 2.-1.
			var x := u*(3.+t*7.)
			point(Vector3(x,_floor_level(x,z),z))
			if column<WIDTH and row<DEPTH:
				face(row*(WIDTH+1)+column,WIDTH+1)
	return build(true)

func shingle() -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	for n in 194+quality*123:
		var s := .012+.092*pow(rng.randf(),2.5)
		var x := rng.randf_range(-1.65,1.65)
		var z := rng.randf_range(-2.77,.84)
		var pos := Vector3(x,_floor_level(x,z)+s*.06,z)
		var b := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(s,s*rng.randf_range(.41,.96),s*rng.randf_range(.6,1.47)))
		transforms.append(Transform3D(b,pos))
	return transforms

func waterweed() -> ArrayMesh:
	for j in 35:
		var base := Vector3(rng.randf_range(-1.35,1.35),0.,rng.randf_range(-2.35,.17))
		for k in 6:
			var p := base+Vector3(rng.randf_range(-.07,.07),0.,rng.randf_range(-.1,.1))
			p.y = _floor_level(p.x,p.z)-.04
			var h := minf(-p.y-.055,rng.randf_range(.13,.41))
			var angle := rng.randf()*TAU
			var direction := Vector3(cos(angle),0,sin(angle))
			var axis := direction.cross(Vector3.UP)*rng.randf_range(.007,.019)
			var color := Color(.62,rng.randf_range(.48,1.),.24)
			var start := vertices.size()
			for segment in 6:
				var u := segment*.2
				var center := p+direction*h*u*u*.47+Vector3(-.25*h*u,h*u,.27*h*u*u)
				var width := axis*sqrt(maxf(.0001,1.-u))
				point(center+width,Vector2(.0,u),color)
				point(center-width,Vector2(1.,u),color)
				if segment<5: face(start+segment*2,2)
	return build(true)

# Tapered, articulated gulls. UV is the wing span and a phase offset.
func gull() -> ArrayMesh:
	for side in [-1.,1.]:
		var start := vertices.size()
		for q in 7:
			var t := q/6.
			var w := .117*pow(1.-t,.63)
			var p := Vector3(t*side*.77,.15*sin(t*PI),.13*t*t)
			point(p+Vector3(0.,-.02,-w),Vector2(t,0.))
			point(p+Vector3(0.,.015,w),Vector2(t,1.))
			if q<6: face(start+2*q,2)
	var b := vertices.size()
	for j in 5:
		var f := j*.25
		var p := Vector3(.0,-.015,.62*f-.31)
		var w := .072*sin(f*PI)+.028
		point(p+Vector3(w,0,0))
		point(p-Vector3(w,0,0))
		if j<4: face(b+2*j,2)
	return build()

func flock() -> Array[Transform3D]:
	var poses:Array[Transform3D] = []
	for j in 5:
		var lane := j if j%2==0 else -j
		var p := Vector3(-absf(lane)*2.1,rng.randf_range(-.9,1.2),lane*2.7)
		poses.append(Transform3D(Basis(Vector3.UP,-PI*.5).scaled(Vector3.ONE*rng.randf_range(.79,1.31)),p))
	return poses
