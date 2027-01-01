extends Control

const Copy = preload("res://localization/copy.gd")
const Catalog = preload("res://stones/catalog.gd")
const ICE := Color("b0e8ff")
const BLUE := Color("4abaff")
const GOLD := Color("ffd783")
const DIM := Color("c4d5e7")
const INK := Color("071426")
const W := 480.0
const C := 240.0

var game
var p
var sim
var font: Font
var bold: FontVariation
var logo: FontVariation
var langs := 0
var h := 960.0
var margin := 0.0
var zoom := 1.0
var zones := {}
var pressed := ""
var press_id := -100
var appear := 0.0
var tick := 0.0
var boxes := {}
var frost := ColorRect.new()
var frost_mat := ShaderMaterial.new()
var vignette := GradientTexture2D.new()

func setup(controller) -> void:
	game = controller
	frost_mat.shader = preload("res://shaders/ui_frost.gdshader")
	frost.material = frost_mat
	frost.show_behind_parent = true
	frost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frost.hide()
	add_child(frost)
	p = game.profile
	sim = game.sim
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.gradient = Gradient.new()
	vignette.gradient.offsets = PackedFloat32Array([0.0,0.28,0.43,0.68,1.0])
	vignette.gradient.colors = PackedColorArray([Color("021026a3"),Color("081a3a3b"),Color("05152900"),Color("03102500"),Color("030d1c75")])
	vignette.width = 8
	vignette.height = 512
	vignette.fill_to = Vector2(0,1)
	font = ThemeDB.fallback_font
	bold = FontVariation.new()
	bold.base_font = font
	bold.variation_embolden = 0.60
	logo = FontVariation.new()
	logo.base_font = font
	logo.variation_embolden = 1.5
	logo.variation_transform = Transform2D(Vector2(1,0), Vector2(0.30,1), Vector2.ZERO)

func layout() -> void:
	var safe := Rect2(Vector2.ZERO,size)
	if OS.has_feature("mobile") and DisplayServer.get_name() != "headless":
		var area := Rect2(DisplayServer.get_display_safe_area())
		var ratio := size / Vector2(DisplayServer.screen_get_size())
		if area.has_area():
			safe = Rect2(area.position * ratio,area.size * ratio)
	zoom = minf(safe.size.x / W, safe.size.y / 850.0)
	zoom = maxf(zoom,0.01)
	h = safe.size.y / zoom
	margin = safe.position.y
	langs = int(p.settings.language == "en")

func point(screen: Vector2) -> Vector2:
	return (screen - Vector2((size.x - W * zoom)*0.5,margin)) / zoom

func backdrop(rect:Rect2,rad:float) -> void:
	if game.quality<2: return
	frost.visible = true
	frost.position = rect.position * zoom + Vector2((size.x - W * zoom)*0.5,margin)
	frost.size = rect.size * zoom
	frost_mat.set_shader_parameter("bounds",Vector3(frost.size.x,frost.size.y,rad*zoom))

func hit(pos: Vector2) -> String:
	for id in zones:
		if zones[id].has_point(pos): return id
	return ""

func t(key: String) -> String:
	return Copy.TEXT[key][langs]

func local(d: Dictionary) -> String:
	return str(d.en if langs else d.name)

func meters(value: float) -> String:
	var s := "%.1f" % value
	return (s if langs else s.replace(".",",")) + " " + t("m")

func style(bg: Color, edge: Color, rad: int, width: int, glow: int) -> StyleBoxFlat:
	var key := "%s%s_%d_%d_%d" % [bg.to_html(),edge.to_html(),rad,width,glow]
	if boxes.has(key): return boxes[key]
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = edge
	box.set_corner_radius_all(rad)
	box.set_border_width_all(width)
	box.shadow_size = glow
	box.shadow_color = Color(0.1,0.57,1,0.8) if glow > 7 else Color(0,0.02,0.07,0.48)
	box.shadow_offset = Vector2(0,2 if glow <= 7 else 0)
	if boxes.size()>100: boxes.clear()
	boxes[key] = box
	return box

func glass(rect: Rect2, active:=false, rad:=26, down:=false) -> void:
	var bg := Color("061626ae")
	if active: bg = Color("1271aecc")
	if down: bg = Color("256596ef")
	var rim := Color("cde9ff73") if not active else Color("def8ff")
	draw_style_box(style(bg,rim,rad,2 if active else 1,10 if active else 4),rect)
	var inner := rect.grow(-2.2)
	draw_style_box(style(Color.TRANSPARENT,Color("49bcff85") if active else Color("ecfaff15"),rad-2,1,0),inner)
	var a := inner.position + Vector2(rad,0)
	draw_line(a,a+Vector2(inner.size.x-2*rad,0),Color(1,1,1,0.24),1,true)
	draw_arc(a+Vector2(0,rad-2),rad-2,PI*1.14,PI*1.49,14,Color("d9f6ff72"),1.15,true)

func txt(s: String, x: float,y: float,sz:=21,col:=Color.WHITE,weight:=false,limit:=420.0,align:=0) -> void:
	var f: Font = bold if weight else font
	var w := f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	if w>limit:
		sz = maxi(10,floori(sz*limit/w))
		w = f.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var pt := Vector2(roundf(x-w*(align+1)*0.5),roundf(y+(f.get_ascent(sz)-f.get_descent(sz))*0.5))
	draw_string_outline(f,pt+Vector2(0,1.3),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,4,Color(0,0.04,0.11,0.38))
	draw_string(f,pt,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,col)

func icon(id: String, at: Vector2, scale_icon:=1.0,col:=ICE) -> void:
	var paths := []
	match id:
		"play", "start", "continue", "again":
			draw_colored_polygon(PackedVector2Array([at+Vector2(-7,-12)*scale_icon,at+Vector2(13,0)*scale_icon,at+Vector2(-7,12)*scale_icon]),col)
		"locations":
			paths = [[-16,9,-6,-6,4,9,-16,9],[0,-1,6,-11,16,9,3,9],[-10,1,-6,-1,-3,1],[3,-5,7,-4,9,-5]]
		"collection":
			for i in 3:
				var pos := at + Vector2((i-1)*2,8-8*i)*scale_icon
				draw_style_box(style(col.darkened(0.15*(2-i)),Color("e7fbff"),5,1,0),Rect2(pos-Vector2(14-i*2,4.7)*scale_icon,Vector2(28-i*4,9)*scale_icon))
		"achievements", "stats":
			for i in 3:
				draw_rect(Rect2(at+Vector2(-13+i*10,1-i*6)*scale_icon,Vector2(7,11+i*6)*scale_icon),col)
		"records":
			paths = [[-8,-10,-7,0,-4,4,0,6,4,4,7,0,8,-10,-8,-10],[-8,-7,-14,-7,-12,-1,-6,1],[8,-7,14,-7,12,-1,6,1],[0,6,0,12],[-6,12,6,12]]
		"settings":
			draw_arc(at,9*scale_icon,0,TAU,32,col,5*scale_icon,true)
			for i in 8:
				var axis := Vector2.from_angle(i*PI/4)*scale_icon
				draw_line(at+axis*9,at+axis*14,col,5*scale_icon,true)
		"pause":
			for i in [-1,1]:
				draw_line(at+Vector2(5*i,-10),at+Vector2(5*i,10),col,5,true)
		"left", "back": paths = [[4,-10,-6,0,4,10]]
		"right": paths = [[-4,-10,6,0,-4,10]]
		"check": paths = [[-10,-1,-3,7,11,-8]]
		"crown": paths = [[-13,-8,-8,3,8,3,13,-8,5,-2,0,-12,-5,-2,-13,-8],[-8,8,8,8]]
		"grid":
			for i in 4:
				draw_style_box(style(col,col,2,0,0),Rect2(at+Vector2(-11+13*(i%2),-11+13*floori(i/2.0)),Vector2(9,9)))
		"star","filled":
			var star := PackedVector2Array()
			for i in 11: star.append(at+Vector2.from_angle(PI*0.2*i-PI/2)*(14.0 if i%2==0 else 6.7))
			if id=="filled": draw_colored_polygon(star,GOLD)
			draw_polyline(star,GOLD if id=="filled" else ICE,2.1,true)
		"plus": paths = [[-9,0,9,0],[0,-9,0,9]]
		"minus": paths = [[-9,0,9,0]]
		"wave": paths = [[-15,4,-11,0,-6,0,-2,4,3,4,8,0,12,0,15,3],[-13,-5,-9,-9,-4,-9,1,-5,6,-5,11,-9]]
		"coin":
			draw_circle(at,10*scale_icon,Color("c17b2c"))
			draw_circle(at,9*scale_icon,GOLD,false,2*scale_icon,true)
			paths = [[0,-4,3,0,0,4,-3,0,0,-4]]
	for line in paths:
		var pts := PackedVector2Array()
		for i in range(0,line.size(),2):
			pts.append(at+Vector2(line[i],line[i+1])*scale_icon)
		draw_polyline(pts,col,2.6*scale_icon,true)

func btn(id: String, label: String,y: float,focus:=false,symbol:="",w:=360.0,high:=60.0,x:=C) -> void:
	var box := Rect2(x-w/2,y-high/2,w,high)
	zones[id] = box
	var down := pressed == id
	var stretch := 3.8*sin(appear*PI*2.35)*pow(1.0-appear,1.5)
	glass(box.grow(-3 if down else stretch),focus,int(high/2),down)
	if symbol != "": icon(symbol, Vector2(x-w/2+49,y),1.08)
	txt(label,x+(10 if symbol else 0),y,25 if focus else 21,Color.WHITE,true,w-(110 if symbol else 40))

func disc(id: String,x: float,y: float,symbol: String) -> void:
	var box := Rect2(x-27,y-27,54,54)
	zones[id] = box.grow(3)
	glass(box,false,27,pressed==id)
	icon(symbol,Vector2(x,y))

func bar(x:float,y:float,width:float,fraction:float,col:=BLUE,knob:=false) -> void:
	draw_line(Vector2(x,y),Vector2(x+width,y),Color("ffffff38"),6,true)
	var end := Vector2(x+clampf(fraction,0,1)*width,y)
	draw_line(Vector2(x,y),end,col,6,true)
	if knob:
		draw_circle(end,10,Color.WHITE,true,-1,true)
		draw_circle(end,5,BLUE,true,-1,true)

func title(key:String, money:=false) -> void:
	disc("back",48,52,"left")
	txt(t(key),C,52,30,Color.WHITE,true,302)
	if money: wallet(h-137)

func wallet(y:float) -> void:
	icon("coin",Vector2(195,y),0.94,GOLD)
	txt(str(p.coins),222,y,20,GOLD,true,136,-1)
