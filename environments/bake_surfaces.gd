# godot --headless --path . --script res://environments/bake_surfaces.gd
# Linear channels. These compressed, mipmapped atlases contain no colour data.
extends SceneTree

const SIDE := 512
var rng := RandomNumberGenerator.new()

func _init() -> void:
	rng.seed = 710929
	_pack(_stone(),"mineral_surface")
	_pack(_waves(),"capillary")
	quit()

func _pack(bitmap:Image, id:String) -> void:
	bitmap.generate_mipmaps()
	var packed := ImageTexture.create_from_image(bitmap)
	var path := "res://assets/world/%s.res"%id
	var result := ResourceSaver.save(packed,path,ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
	print(id," ",ResourceLoader.load(path).get_size())

func _noise(freq:float, octaves:int, ridged:=false) -> Image:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi_range(0,1000000)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = freq
	noise.fractal_octaves = octaves
	noise.fractal_gain = .54
	if ridged: noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	return noise.get_seamless_image(SIDE,SIDE,false,false,.2)

func _stone() -> Image:
	var rock := _noise(.024,6)
	var chips := _noise(.09,3,true)
	var out := Image.create_empty(SIDE,SIDE,false,Image.FORMAT_RGBA8)
	var field := PackedFloat32Array()
	field.resize(SIDE*SIDE)
	for y in SIDE:
		for x in SIDE:
			var r := rock.get_pixel(x,y).r
			var c := chips.get_pixel(x,y).r
			var seam := smoothstep(.032,.0,absf(r-.57))
			field[x+y*SIDE] = r*.42+c*.115-seam*.021
	for y in SIDE:
		for x in SIDE:
			var dx := field[(x+1)%SIDE+y*SIDE]-field[(x+SIDE-1)%SIDE+y*SIDE]
			var dy := field[x+((y+1)%SIDE)*SIDE]-field[x+((y+SIDE-1)%SIDE)*SIDE]
			var v := Vector3(-dx,-dy,.21).normalized()
			var r := rock.get_pixel(x,y).r
			var c := chips.get_pixel(x,y).r
			var seam := 1.-smoothstep(.004,.024,absf(r-.57))
			var rough := clampf(.43+c*.37-seam*.27+(r-.5)*.54,.12,.95)
			var tone := clampf(r*.63+.44*c+seam*.23,0.,1.)
			out.set_pixel(x,y,Color(.5+.5*v.x,.5+.5*v.y,rough,tone))
	return out

func _waves() -> Image:
	# Periodic directional Fourier spectrum. Bake the two partials together so
	# filtering remains stable at the horizon, even under oblique projection.
	var table := PackedFloat32Array()
	for i in SIDE: table.append(cos(TAU*i/SIDE))
	var nx := PackedFloat32Array()
	var nz := PackedFloat32Array()
	nx.resize(SIDE*SIDE)
	nz.resize(SIDE*SIDE)
	for n in 64:
		var az := rng.randfn(0.,.51)
		var k := 4.+38.*pow(rng.randf(),2.3)
		var kx := roundi(sin(az)*k)
		var kz := roundi(cos(az)*k)
		var phase := rng.randi_range(0,SIDE-1)
		var amp := Vector2(kx,kz).normalized() * (.039/(1.+.034*k))
		for y in SIDE:
			var i := y*SIDE
			var p := kz*y+phase
			for x in SIDE:
				var a := table[(p+x*kx)&(SIDE-1)]
				nx[i+x] += amp.x*a
				nz[i+x] += amp.y*a
	var out := Image.create_empty(SIDE,SIDE,false,Image.FORMAT_RGBA8)
	var bubbles := _noise(.042,3,true)
	var eddy := _noise(.012,5)
	for y in SIDE:
		for x in SIDE:
			var i := x+y*SIDE
			var r := bubbles.get_pixel(x,y).r
			var f := eddy.get_pixel(x,y).r
			out.set_pixel(x,y,Color(clampf(.5+nx[i]*1.65,0.,1.),clampf(.5+nz[i],0.,1.),r,f))
	return out
