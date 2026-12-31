# Deterministic texture baker. Run via --headless --script res://environments/bake_detail.gd.
extends SceneTree

var rng := RandomNumberGenerator.new()
var atlas := Image.create_empty(512, 768, false, Image.FORMAT_RGBA8)

func _init() -> void:
	rng.seed = 709831
	var source := FastNoiseLite.new()
	source.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	source.frequency = 0.008
	source.fractal_octaves = 7
	source.fractal_gain = 0.54
	var volume := source.get_seamless_image(1024, 1024, false, false, 0.22)
	source.frequency = 0.044
	source.fractal_octaves = 4
	source.fractal_gain = 0.35
	var wave := source.get_seamless_image(1024, 1024, false, false, 0.12)
	var detail := Image.create_empty(1024, 1024, false, Image.FORMAT_RGB8)
	for y in 1024:
		for x in 1024:
			var dx := wave.get_pixel((x+1)%1024,y).r - wave.get_pixel((x+1023)%1024,y).r
			var dy := wave.get_pixel(x,(y+1)%1024).r - wave.get_pixel(x,(y+1023)%1024).r
			detail.set_pixel(x,y,Color(volume.get_pixel(x,y).r, clampf(0.5+dx*3,0,1),clampf(0.5+dy*3,0,1)))
	detail.save_png("res://assets/world/detail.png")
	var bend := rng.randf_range(-15,15)
	var trunk := Color(0.23,0.17,0.135)
	line(Vector2(257,766), Vector2(257+bend,4), 8, trunk)
	for j in 145:
		var age := float(j) / 145
		var y := 700 - age * 682 + rng.randf_range(-5,5)
		var start := Vector2(257 + bend * (1.-y/766.), y)
		var span := 235 * pow(1.-age,0.68) * rng.randf_range(0.58,1.)
		var side := 1. if j%2 == 0 else -1.
		var dir := Vector2(span*side, (0.25-age*0.49)*span + rng.randf_range(-12,10))
		line(start,start+dir, 2.6*(1.-age)+1., trunk)
		var value := rng.randf_range(0.3,1.3)
		for k in 27:
			var f := rng.randf()
			var end := start + dir*f - Vector2(0,22*sin(f*PI)*(1.-age))
			var length := rng.randf_range(0.08,0.31) * span + 7
			var twig := Vector2(side*rng.randf_range(0.25,1.0), rng.randf_range(-0.88,1.2) - f*0.6) * length
			var c := clampf(value*(0.43+f*0.52)*rng.randf_range(0.55,1.), 0.14, 1.)
			line(end,end+twig,2.7,Color(c*0.82,c,c*0.84))
			for n in 14:
				var p := end + twig*rng.randf()
				var needle := Vector2(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.))*rng.randf_range(3.,16.)
				var lum := c * rng.randf_range(0.65,1.15)
				line(p,p+needle,1.6,Color(lum*0.87,lum,lum*0.7))
	atlas.fix_alpha_edges()
	atlas.save_png("res://assets/world/spruce.png")
	quit()

func line(a:Vector2, b:Vector2, width:float, color:Color) -> void:
	var steps := ceili((b-a).length()) + 1
	for s in steps:
		var t := float(s)/steps
		var p := a.lerp(b,t)
		var radius := roundi(width*(1.-t*0.84))
		for y in range(maxi(0, int(p.y)-radius), mini(768,int(p.y)+radius+1)):
			for x in range(maxi(0, int(p.x)-radius), mini(512,int(p.x)+radius+1)):
				atlas.set_pixel(x,y,color)
