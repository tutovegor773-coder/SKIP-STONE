extends "res://ui/glass.gd"

var page := 0
var toast := ""
var toast_time := 0.0
var pulse := -1.0
var feedback := ""
var active_screen := ""
var goals := []
var dragging := false
var stats_tab := false
var surf_tab := false
const COLOURS := [DIM,Color("98f6bd"),ICE,Color("dbabff"),GOLD]
const SORTS := ["all","rarity","bounce","speed","control","glide","favorites"]

func show_screen(id: String) -> void:
	active_screen = id
	page = 0
	pressed = ""
	press_id = -100
	toast_time = 0
	pulse = -1
	appear = 0
	stats_tab = false
	surf_tab = false
	zones.clear()
	match id:
		"index": page = floori(game.index.find(game.preview_stone)/12.0)
		"achievements": goals = p.achievements()
		"goal": goals = p.challenges() if game.mode == 3 else p.daily()
	queue_redraw()

func notify(s: String) -> void:
	toast = s
	toast_time = 1.65

func _process(dt: float) -> void:
	tick += dt
	appear = minf(1,appear+dt*5.0)
	modulate.a = 1.0 if active_screen=="play" else 0.25 + 0.75 * ease(appear,0.42)
	pulse -= dt
	toast_time -= dt
	if appear<1 or toast_time>-0.1 or active_screen in ["tour","replay","unlock"] or active_screen in ["play","menu","splash","collection","locations"]:
		queue_redraw()

func _draw() -> void:
	if not game: return
	layout()
	zones.clear()
	frost.visible = false
	var dim := 0.40
	match active_screen:
		"menu","play","locations","tour","replay": dim = 0.0
		"splash": dim = 0.64
		"collection": dim = 0.18
		"unlock": dim = smoothstep(0.0,0.65,game.age)*0.34
	if dim>0: draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.05,0.115,dim))
	# Keep the world visible at the horizon while preserving text contrast.
	draw_texture_rect(vignette,Rect2(Vector2.ZERO,size),false)
	var offset := 0.0 if active_screen=="play" else (16.0-30.0*sin(appear*PI))*(1.0-appear)**2
	draw_set_transform(Vector2((size.x-W*zoom)*0.5,margin+offset),0,Vector2.ONE*zoom)
	match active_screen:
		"splash": wordmark(h*0.43)
		"menu": home()
		"mode": modes()
		"play": play_hud()
		"collection": collection()
		"index": library()
		"unlock": unlocked()
		"tour","replay":
			var is_tour := active_screen=="tour"
			txt(Copy.LOCATIONS[5][langs] if is_tour else t("replay"),C,58,25,Color.WHITE,true)
			if not is_tour:
				txt("%s    ·    %.2f×"%[meters(game.replay.distance),game.replay.rate],C,98,19,ICE,true)
			btn("skip",t("skip"),h-63,false,"",220,55)
		"locations": locations()
		"settings": settings()
		"records": records()
		"goal","achievements": checklist()
		"result": result()
		"pause":
			txt(t("pause"),C,h*0.30,42,Color.WHITE,true)
			btn("continue",t("continue"),h*0.46,true,"continue")
			btn("again",t("again"),h*0.46+80)
			btn("menu",t("menu"),h*0.46+160)
	if toast_time>0:
		glass(Rect2(42,h*0.40-27,396,54))
		txt(toast,C,h*0.4,19,GOLD,true,355)

func wordmark(y: float) -> void:
	var s := "Skip Stone"
	var sz := 62
	var origin := Vector2(-logo.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x * 0.50-7,18)
	draw_set_transform(Vector2(size.x/2,margin+y*zoom),-0.108,Vector2.ONE*zoom)
	draw_string_outline(logo,origin+Vector2(1,5),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,8,Color("082758c9"))
	draw_string(logo,origin+Vector2(0,3),s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color("3381d4"))
	draw_string_outline(logo,origin,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,2,Color("9ad3ff"))
	draw_string(logo,origin,s,HORIZONTAL_ALIGNMENT_LEFT,-1,sz,Color("ecfaff"))
	var pts := PackedVector2Array()
	for i in 51:
		var r := i/50.0
		pts.append(Vector2(-150+245*r,53-50*r+41*r*r))
	draw_polyline(pts,Color("0a66f58a"),7,true)
	draw_polyline(pts,ICE,2.1,true)
	for j in 2:
		var path := PackedVector2Array()
		for i in 65:
			var a := TAU*i/64
			path.append(Vector2(111,62)+Vector2((44+15*j)*cos(a),(6+3*j)*sin(a)))
		draw_polyline(path,Color("7ad3ffb2"),1.6,true)
	draw_set_transform(Vector2((size.x-W*zoom)*0.5,margin),0,Vector2.ONE*zoom)

func home() -> void:
	wordmark(h*0.126)
	txt(Copy.LOCATIONS[p.location][langs].to_upper(),C,h*0.228,16,Color("dcf4ff"),true,365)
	var anchor := h-392
	btn("mode",t("play"),anchor,true,"play",370,70)
	btn("mode0",Copy.MODES[0][langs],anchor+77,false,"",164,56,131)
	var surf := Rect2(224,anchor+49,207,56)
	zones["mode5"] = surf
	glass(surf,false,28,pressed=="mode5")
	icon("wave",Vector2(250,anchor+80),0.72)
	txt("Stone Surf",313,anchor+77,18,Color.WHITE,true)
	txt("BETA",392,anchor+77,13,GOLD,true)
	var panel := Rect2(49,anchor+124,382,154)
	backdrop(panel,29)
	glass(panel,false,29)
	for i in 2:
		var id := "collection" if i==0 else "locations"
		var cy := anchor+163+i*76
		zones[id] = Rect2(50,cy-36,380,72)
		icon(id,Vector2(94,cy),1.04,GOLD if pressed==id else ICE)
		txt(t(id),133,cy,20,ICE if pressed==id else Color.WHITE,true,214,-1)
		icon("right",Vector2(393,cy),0.69,DIM)
	draw_line(Vector2(84,anchor+201),Vector2(396,anchor+201),Color("ffffff40"),1,true)
	for j in 3:
		var id:String = ["records","achievements","settings"][j]
		var x := 97+j*143
		disc(id,x,h-72,id)
		txt(t(id),x,h-26,15,Color.WHITE,true,137)

func modes() -> void:
	title("mode")
	var unit := minf(128,h*0.136)
	for i in 6:
		var id := "mode%d" % i
		var y := 119 + i*unit + (h-820)*0.15
		var rect := Rect2(29,y-2,422,unit-16)
		zones[id] = rect
		glass(rect,i==game.mode,25,id==pressed)
		var center := rect.get_center().y
		var col: Color = [ICE,Color("81e4fa"),Color("a2edcd"),GOLD,Color("d9b5ff"),Color("4cf4db")][i]
		txt("%02d"%(i+1),69,center,26,col,true)
		txt(Copy.MODES[i][langs],108,center-16,23,Color.WHITE,true,264,-1)
		txt(Copy.DETAILS[i][langs],108,center+17,16,DIM,false,298,-1)
		icon("right",Vector2(423,center),0.7,col)

func unlock_button(owned: bool,price: int) -> void:
	var label := t("select") if owned else t("open")+"   ·   "+str(price)
	var bottom := h-52 if active_screen=="collection" else h-71
	btn("choose",label,bottom,true,"",333,64)
	if not owned: icon("coin",Vector2(366,bottom),0.95,GOLD)

func locations() -> void:
	title("locations",true)
	var id: int = game.preview_place
	var center := h-370
	glass(Rect2(28,center-55,424,110),false,27)
	txt(Copy.LOCATIONS[id][langs],C,center-12,26,Color.WHITE,true,296)
	txt("%02d   /   06"%(id+1),C,center+24,16,ICE,true)
	disc("left",70,center,"left")
	disc("right",410,center,"right")
	for j in 6:
		var key := "loc%d"%j
		var rect := Rect2(31+71*j,center+71,62,48)
		zones[key] = rect
		glass(rect,j==id,18,key==pressed)
		if j in p.owned_locations: txt("%02d"%(j+1),rect.get_center().x,rect.get_center().y,17,ICE,true)
		else: txt(str(p.location_price(j)),rect.get_center().x,rect.get_center().y,16,GOLD,true)
	if id==5:
		btn("weather",Copy.WEATHER[p.settings.weather][langs]+"   ›",center+168,false,"",240,55,151)
		btn("tour",t("tour"),center+168,false,"",164,55,365)
	unlock_button(id in p.owned_locations,p.location_price(id))

func collection() -> void:
	title("collection")
	disc("index",432,52,"grid")
	var id: int = game.preview_stone
	var s: Dictionary = game.prop
	var color: Color = COLOURS[s.rarity]
	txt(Copy.RARITY[s.rarity][langs].to_upper(),C,h*0.122,15,color,true)
	txt(local(s),C,h*0.165,30,Color.WHITE,true,378)
	disc("left",47,h*0.323,"left")
	disc("right",433,h*0.323,"right")
	disc("favorite",433,h*0.235,"filled" if id in p.favorites else "star")
	disc("zoom_in",433,h*0.412,"plus")
	disc("zoom_out",47,h*0.412,"minus")
	draw_style_box(style(Color("05162775"),Color.TRANSPARENT,20,0,0),Rect2(27,h*0.444,426,h*0.078))
	txt(s.description_en if langs else s.description,C,h*0.466,17,Color.WHITE,true,409)
	var units := "%d %s   ·   %.1f %s   ·   %.2f %s"%[s.mass,t("g"),s.size,t("cm"),s.density,t("density")]
	txt(units if langs else units.replace(".",","),C,h*0.501,16,ICE,true)
	var y := h*0.539
	var sheet := Rect2(26,y,428,160)
	backdrop(sheet,25)
	glass(sheet,false,25)
	var pin: int = game.pin
	var other := Catalog.stone(pin) if pin>=0 else {}
	for i in 6:
		var key: String = ["speed","bounce","control","glide","flatness","water_drag"][i]
		var x := 47+210*floori(i/3.0)
		var sy := y+23+(i%3)*47
		txt(t(key),x,sy,15,Color.WHITE,true,117,-1)
		txt("%d"%roundi(100*s[key]),x+176,sy,15,color,true,40,1)
		bar(x,sy+18,176,s[key],color)
		if pin>=0:
			var mx: float = x+176*other[key]
			draw_line(Vector2(mx,sy+11),Vector2(mx,sy+25),GOLD,3,true)
	if pin>=0: txt(t("pinned")+"  ·  "+local(other),C,y+179,15,GOLD,true,395)
	else: txt(t("rotation"),C,y+179,14,DIM,true,415)
	btn("sort",t(SORTS[game.order])+"  ›",h-163,false,"",195,48,135)
	btn("compare",t("compare")+("  ×" if pin>=0 else ""),h-163,pin>=0,"",195,48,345)
	draw_style_box(style(Color("06182895"),Color.TRANSPARENT,17,0,0),Rect2(79,h-132,322,35))
	txt("%d / %d"%[p.owned_stones.size(),Catalog.TABLE.size()],133,h-115,16,ICE,true)
	icon("coin",Vector2(308,h-115),0.81,GOLD)
	txt(str(p.coins),327,h-115,17,GOLD,true,90,-1)
	unlock_button(id in p.owned_stones,s.price)

func library() -> void:
	title("index")
	var count := Catalog.TABLE.size()
	var pages := ceili(count/12.0)
	btn("sort",t(SORTS[game.order])+"  ›",128,false,"",192,51,129)
	txt("%s   %d / %d"%[t("added"),p.owned_stones.size(),count],343,128,16,ICE,true,210)
	var step := minf(111.0,(h-271.0)/6)
	for i in mini(12,count-page*12):
		var id: int = game.index[i+page*12]
		var info := Catalog.stone(id)
		var x := 22+222*(i%2)
		var y := 180+step*floori(i/2.0)
		var key := "pick%d"%id
		var cell := Rect2(x,y,214,step-10)
		glass(cell,game.preview_stone==id,21,pressed==key)
		zones[key] = cell
		draw_circle(Vector2(x+24,y+22),9,info.color,true,-1,true)
		draw_circle(Vector2(x+24,y+22),9,COLOURS[info.rarity],false,1.3,true)
		txt(Copy.RARITY[info.rarity][langs],x+40,y+21,13,COLOURS[info.rarity],true,128,-1)
		if id in p.favorites: icon("filled",Vector2(x+187,y+22),0.7)
		elif id in p.owned_stones: icon("check",Vector2(x+188,y+22),0.66)
		txt(local(info),x+14,y+step*0.58,18,Color.WHITE,true,187,-1)
	disc("left",105,h-54,"left")
	disc("right",375,h-54,"right")
	txt("%d / %d"%[page+1,pages],C,h-54,18,ICE,true)

func unlocked() -> void:
	var info:Dictionary = game.prop
	var c:Color = COLOURS[info.rarity]
	txt(t("added").to_upper(),C,h*0.173,18,ICE,true)
	for j in 24:
		var phi:float = TAU*j/24+game.age*0.11
		var dist:float = 173+21*sin(j*6.39+game.age*1.85)
		var point := Vector2(C,h*0.405)+Vector2.from_angle(phi)*Vector2(dist,dist*0.68)
		draw_circle(point,1.6+sin(game.age*3+j),c,true,-1,true)
	if game.age>0.38:
		txt(Copy.RARITY[info.rarity][langs].to_upper(),C,h*0.64,18,c,true)
		txt(local(info),C,h*0.7,34,Color.WHITE,true,425)
		btn("equip",t("select"),h-113,true,"check")
		btn("back",t("collection"),h-43,false,"",290,47)

func settings() -> void:
	title("settings")
	var unit := minf(79,h*0.074)
	var start := 112.0+(h-850)*0.14
	var box := Rect2(21,start,438,unit*10+9)
	backdrop(box,27)
	glass(box,false,27)
	for i in 10:
		var key: String = ["music","ambient","sfx","haptic","surf_haptic","strength","shake","quality","fps","language"][i]
		var y := start+unit*(i+0.53)
		txt(("Preset" if langs else "Сила отклика") if key=="strength" else t(key),48,y,18,Color.WHITE,true,163,-1)
		if i<5:
			var v: float = p.settings[key]
			zones[key] = Rect2(209,y-27,181,54)
			bar(220,y,154,v,ICE,true)
			txt("%d" % roundi(v*100),417,y,17,ICE,true)
		else:
			var value := ""
			match key:
				"strength": value = Copy.FEEL[roundi(p.settings.haptic*3)][langs]
				"shake": value = t("on" if p.settings.shake else "off")
				"quality": value = Copy.QUALITY[p.settings.quality+1][langs]
				"fps": value = str(p.settings.fps)+" FPS"
				"language": value = "English" if langs else "Русский"
			btn(key,value,y,false,"",201,49,331)
			icon("right",Vector2(411,y),0.58)
	btn("tutorial",t("tutorial"),h-58,false,"",358,56)

func records() -> void:
	title("records")
	btn("stats",t("stats"),133,not stats_tab and not surf_tab,"",145,52,87)
	btn("history",t("history"),133,stats_tab,"",145,52,240)
	btn("surf_stats","Stone Surf",133,surf_tab,"",145,52,393)
	var y := 202.0
	backdrop(Rect2(24,y-12,432,590),26)
	glass(Rect2(24,y-12,432,590),false,26)
	if stats_tab:
		if p.history.is_empty(): txt(t("empty"),C,440,23,DIM,true)
		for i in p.history.size():
			var item: Dictionary = p.history[i]
			txt("%02d"%(i+1),57,y+23+i*56,16,GOLD,true)
			txt(local(Catalog.stone(item.stone)),92,y+23+i*56,17,DIM,false,180,-1)
			txt(meters(item.distance),426,y+23+i*56,19,Color.WHITE,true,134,1)
	else:
		var keys := ["best","score","skips","combo","throws","total","perfects","collection"]
		var values := [meters(p.best_distance),p.best_score,p.best_skips,"×%d"%p.best_combo,p.throws,meters(p.total_distance),p.total_perfects,"%d / %d"%[p.owned_stones.size(),Catalog.TABLE.size()]]
		if surf_tab:
			var r: Dictionary = p.surf_stats
			keys = ["best","max_speed","surf_distance","surf_duration","surf_count","best_count","skips","total","throws","score"]
			values = [meters(r.best_distance),"%d %s"%[r.max_speed*3.6,t("kmh")],meters(r.surf_distance),"%.1f %s"%[r.surf_duration,t("seconds")],r.surf_count,r.best_count,r.best_skips,meters(r.total_distance),r.throws,r.best_score]
		var step := 56 if surf_tab else 70
		for i in keys.size():
			txt(t(keys[i]),54,y+34+i*step,19,DIM,false,205,-1)
			txt(str(values[i]),425,y+34+i*step,23,ICE,true,165,1)
	wallet(h-36)

func checklist() -> void:
	title("achievements" if active_screen=="achievements" else ("challenge" if game.mode==3 else "daily"))
	var n := 5
	var pages := ceili(float(goals.size())/n)
	for i in mini(n,goals.size()-page*n):
		var g: Dictionary = goals[page*n+i]
		var y := 112+i*111
		glass(Rect2(24,y,432,97),false,19)
		txt(local(g),44,y+28,19,Color.WHITE,true,307,-1)
		if g.done: icon("check",Vector2(407,y+29),1.0,Color("9af6be"))
		else:
			icon("coin",Vector2(383,y+28),0.75,GOLD)
			txt("+%d"%g.reward,438,y+28,17,GOLD,true,47,1)
		bar(47,y+67,250,float(g.progress)/maxi(g.target,1))
		txt("%d / %d" % [g.progress,g.target],432,y+67,16,DIM,false,114,1)
	if pages>1:
		disc("left",103,714,"left")
		disc("right",377,714,"right")
		txt("%d  /  %d"%[page+1,pages],C,714)
	if active_screen=="goal": btn("start",t("start"),h-61,true,"start")
	else: wallet(h-53)

func play_hud() -> void:
	disc("pause",50,55,"pause")
	if game.mode!=2:
		txt(t("distance"),C,45,19,Color.WHITE,true)
		txt(meters(sim.distance),C,86,40,Color.WHITE,true,205)
		glass(Rect2(355,24,112,102),false,21)
		icon("crown",Vector2(411,48),1,GOLD)
		txt(t("best"),411,77,15,Color.WHITE,true)
		txt(meters(p.surf_stats.best_distance if game.mode==5 else p.best_distance),411,102,17,Color.WHITE,true,103)
		if sim.active:
			txt("%s  %d    ·    %d %s"%[t("skips"),sim.skips,roundi(sim.speed*3.6),t("kmh")],C,128,16,Color.WHITE,true,218)
		if game.mode==5:
			if sim.active:
				bar(132,157,216,sim.surf_charge,Color("65f2cd"))
			else:
				txt(t("beta")+"   ·   BETA",C,141,16,GOLD,true)
		if game.mode==1: txt("%s   %d  ·  ×%d"%[t("series"),p.endless_score+sim.score,p.endless_combo],C,162,17,GOLD,true)
		if game.mode in [3,4]: txt(Copy.MODES[game.mode][langs],C,162,17,GOLD,true)
	if not sim.active:
		var q:float = game.gesture.power()
		var launch:bool = game.gesture.tracking and game.gesture.travel()>40.0
		var origin := Vector2(C,h*0.615)
		var arrow := Vector2(game.gesture.direction()*100.0 if launch else 0.0,-(48+q*74+5*sin(tick*4)))
		draw_line(origin,origin+arrow,Color("0f75cfa0"),11,true)
		draw_line(origin,origin+arrow,ICE,3,true)
		for signum in [-1,1]:
			draw_line(origin+arrow,origin+arrow-arrow.normalized().rotated(signum*0.6)*23,ICE,4,true)
		if launch: bar(118,h*0.65,244,q,GOLD)
		glass(Rect2(42,h-120,396,86),false,29)
		txt(t("launch" if launch else "swipe"),C,h-92,22,Color.WHITE,true,362)
		txt(("%d %%"%int(q*100)) if launch else t("hold" if game.mode==5 else "steer"),C,h-60,16,ICE,false,352)
		return
	if sim.sinking: return
	if sim.surfing:
		glass(Rect2(73,h-126,334,77),false,26)
		txt(t("jump"),C,h-102,18,Color.WHITE,true,302)
		txt(meters(sim.surf_distance),C,h-72,20,ICE,true)
		return
	var target := Vector2(C,h*0.76)
	var a:float = clampf(sim.time_to_contact/0.55,0,1)
	var color:Color = GOLD if absf(sim.time_to_contact)<=sim.perfect_window else ICE
	draw_circle(target,44,Color("041b3359"),true,-1,true)
	draw_arc(target,36,0,TAU,64,color,3,true)
	draw_arc(target,36+53*a,0,TAU,80,Color(0.3,0.77,1,1.0-a*0.56),4,true)
	draw_circle(target,6,color,true,-1,true)
	if game.mode==5:
		txt(t("hold") if sim.surf_charge>0.15 else t("tap"),C,h*0.90,19,Color.WHITE,true)
	elif not p.tutorial_done or sim.skips<1:
		txt(t("tap"),C,h*0.897,20,Color.WHITE,true)
		if not p.tutorial_done: txt(t("timing"),C,h*0.934,17,ICE)
	if sim.skips>0 and game.mode!=2:
		txt("×%d"%sim.combo,401,h*0.39,46,ICE,true,120)
		txt(t("combo"),401,h*0.39+42,19,Color.WHITE,true)
	if pulse>0: txt(feedback,C,h*0.29-22+30*pulse,27,GOLD,true)

func result() -> void:
	var gain: Dictionary = game.gain
	var y := h*0.117
	txt(t("new" if gain.record else "summary"),C,y-24,28,GOLD if gain.record else ICE,true)
	txt(meters(sim.distance),C,y+52,54,Color.WHITE,true)
	backdrop(Rect2(34,y+130,412,276),30)
	glass(Rect2(34,y+130,412,276),false,30)
	var rows := ["skips","perfects","combo","series" if game.mode==1 else "score","earned"]
	var data := [str(sim.skips),str(sim.perfects),"×%d"%sim.best_combo,str(p.endless_score if game.mode==1 else sim.score),"+%d"%gain.reward]
	if game.mode==5:
		rows[1] = "surf_count"
		rows[2] = "surf_distance"
		data[1] = str(sim.surf_count)
		data[2] = meters(sim.surf_distance)
	for i in rows.size():
		txt(t(rows[i]),63,y+162+i*52,19,DIM,false,214,-1)
		txt(data[i],412,y+162+i*52,21,GOLD if i==4 else Color.WHITE,true,141,1)
	icon("coin",Vector2(340,y+370),0.9,GOLD)
	if not gain.saved: txt(t("save_failed"),C,y+445,18,GOLD,true)
	elif not gain.unlocked.is_empty():
		txt(local(gain.unlocked[0]),C,y+445,20,GOLD,true)
	elif sim.perfects==0 and game.mode!=5: txt(t("miss"),C,y+445,17,ICE,true)
	if game.replay.frames.size()>1: btn("replay",t("replay"),h-211,false,"play",310,55)
	btn("again",t("again"),h-134,true,"again",348,68)
	btn("menu",t("menu"),h-56)
