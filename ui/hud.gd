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

func show_screen(id: String) -> void:
	active_screen = id
	page = 0
	pressed = ""
	press_id = -100
	toast_time = 0
	pulse = -1
	appear = 0
	stats_tab = false
	zones.clear()
	match id:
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
	if appear<1 or toast_time>-0.1 or active_screen in ["play","menu","splash","collection","locations"]:
		queue_redraw()

func _draw() -> void:
	if not game: return
	layout()
	zones.clear()
	var dim := 0.40
	match active_screen:
		"menu","play","locations": dim = 0.0
		"splash": dim = 0.64
		"collection": dim = 0.25
	if dim>0: draw_rect(Rect2(Vector2.ZERO,size),Color(0.01,0.05,0.115,dim))
	# Keep the world visible at the horizon while preserving text contrast.
	draw_texture_rect(vignette,Rect2(Vector2.ZERO,size),false)
	var offset := 0.0 if active_screen=="play" else 10.0*(1.0-appear)**2
	draw_set_transform(Vector2((size.x-W*zoom)*0.5,margin+offset),0,Vector2.ONE*zoom)
	match active_screen:
		"splash": wordmark(h*0.43)
		"menu": home()
		"mode": modes()
		"play": play_hud()
		"collection": collection()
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
	var y := h*0.233
	if langs:
		txt("Skip stones, break records",C,y,21,Color.WHITE,true)
		txt("and discover new shores",C,y+28,21,Color.WHITE,true)
	else:
		txt("Пускай камни,",C,y,21,Color.WHITE,true)
		txt("ставь рекорды",C,y+27,21,Color.WHITE,true)
		txt("и открывай новые миры",C,y+54,21,Color.WHITE,true)
	var base := h*0.51
	btn("mode",t("play"),base,true,"play",330,70)
	var rows := ["locations","collection","records","achievements","settings"]
	var step := minf(72,h*0.073)
	for i in rows.size():
		var key: String = rows[i]
		btn(key,t(key),base+step*(i+1)+13,false,key,330,step-7)

func modes() -> void:
	title("mode")
	var unit := minf(132,h*0.143)
	for i in 5:
		var id := "mode%d" % i
		var y := 139 + i*unit + (h-820)*0.15
		var rect := Rect2(29,y-2,422,unit-16)
		zones[id] = rect
		glass(rect,i==game.mode,25,id==pressed)
		var center := rect.get_center().y
		var col: Color = [ICE,Color("81e4fa"),Color("a2edcd"),GOLD,Color("d9b5ff")][i]
		txt("%02d"%(i+1),69,center,26,col,true)
		txt(Copy.MODES[i][langs],108,center-16,23,Color.WHITE,true,264,-1)
		txt(Copy.DETAILS[i][langs],108,center+17,16,DIM,false,298,-1)
		icon("right",Vector2(423,center),0.7,col)

func unlock_button(owned: bool,price: int) -> void:
	var label := t("select") if owned else t("open")+"   ·   "+str(price)
	btn("choose",label,h-71,true,"",333,64)
	if not owned: icon("coin",Vector2(366,h-71),0.95,GOLD)

func locations() -> void:
	title("locations",true)
	var id: int = game.preview_place
	var center := h*0.61
	glass(Rect2(28,center-55,424,110),false,27)
	txt(Copy.LOCATIONS[id][langs],C,center-12,26,Color.WHITE,true,296)
	txt("%02d   /   05"%(id+1),C,center+24,16,ICE,true)
	disc("left",70,center,"left")
	disc("right",410,center,"right")
	for j in 5:
		var key := "loc%d"%j
		var rect := Rect2(42+81*j,center+81,72,48)
		zones[key] = rect
		glass(rect,j==id,18,key==pressed)
		if j in p.owned_locations: icon("check",rect.get_center(),0.74,ICE)
		else: txt(str(p.location_price(j)),rect.get_center().x,rect.get_center().y,16,GOLD,true)
	unlock_button(id in p.owned_locations,p.location_price(id))

func collection() -> void:
	title("collection",true)
	var id: int = game.preview_stone
	var s := Catalog.stone(id)
	var color: Color = [DIM,Color("9df0c0"),ICE,Color("d6a5ff"),GOLD][s.rarity]
	txt(Copy.RARITY[s.rarity][langs].to_upper(),C,h*0.158,17,color,true)
	txt(local(s),C,h*0.207,33,Color.WHITE,true,385)
	disc("left",56,h*0.353,"left")
	disc("right",424,h*0.353,"right")
	txt("%02d  /  25     ·     %d %s" % [id+1,int(s.mass),t("g")],C,h*0.48,18,DIM,true)
	var y := h*0.54
	glass(Rect2(36,y,408,180),false,25)
	for i in 3:
		var key: String = ["speed","bounce","control"][i]
		txt(t(key),62,y+39+i*51,18,Color.WHITE,true,126,-1)
		bar(206,y+39+i*51,206,s[key],color)
	unlock_button(id in p.owned_stones,s.price)

func settings() -> void:
	title("settings")
	var unit := minf(88,h*0.094)
	var start := 112.0+(h-850)*0.14
	glass(Rect2(21,start,438,unit*8+9),false,27)
	for i in 8:
		var key: String = ["music","ambient","sfx","haptic","shake","quality","fps","language"][i]
		var y := start+unit*(i+0.53)
		txt(t(key),48,y,18,Color.WHITE,true,163,-1)
		if i<4:
			var v: float = p.settings[key]
			zones[key] = Rect2(209,y-27,181,54)
			bar(220,y,154,v,ICE,true)
			txt("%d" % roundi(v*100),417,y,17,ICE,true)
		else:
			var value := ""
			match key:
				"shake": value = t("on" if p.settings.shake else "off")
				"quality": value = Copy.QUALITY[p.settings.quality+1][langs]
				"fps": value = str(p.settings.fps)+" FPS"
				"language": value = "English" if langs else "Русский"
			btn(key,value,y,false,"",201,49,331)
			icon("right",Vector2(411,y),0.58)
	btn("tutorial",t("tutorial"),h-58,false,"",358,56)

func records() -> void:
	title("records")
	btn("stats",t("stats"),133,not stats_tab,"",194,52,135)
	btn("history",t("history"),133,stats_tab,"",194,52,345)
	var y := 202.0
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
		var values := [meters(p.best_distance),p.best_score,p.best_skips,"×%d"%p.best_combo,p.throws,meters(p.total_distance),p.total_perfects,"%d / 25"%p.owned_stones.size()]
		for i in keys.size():
			txt(t(keys[i]),54,y+37+i*70,19,DIM,false,205,-1)
			txt(str(values[i]),425,y+37+i*70,23,ICE,true,165,1)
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
		txt(meters(p.best_distance),411,102,17,Color.WHITE,true,103)
		if game.mode==1: txt("%s   %d  ·  ×%d"%[t("series"),p.endless_score+sim.score,p.endless_combo],C,142,17,GOLD,true)
		if game.mode in [3,4]: txt(Copy.MODES[game.mode][langs],C,142,17,GOLD,true)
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
		txt(("%d %%"%int(q*100)) if launch else t("steer"),C,h-60,16,ICE,false,352)
		return
	if sim.sinking: return
	var target := Vector2(C,h*0.76)
	var a:float = clampf(sim.time_to_contact/0.55,0,1)
	var color:Color = GOLD if absf(sim.time_to_contact)<=sim.perfect_window else ICE
	draw_circle(target,44,Color("041b3359"),true,-1,true)
	draw_arc(target,36,0,TAU,64,color,3,true)
	draw_arc(target,36+53*a,0,TAU,80,Color(0.3,0.77,1,1.0-a*0.56),4,true)
	draw_circle(target,6,color,true,-1,true)
	if not p.tutorial_done or sim.skips<1:
		txt(t("tap"),C,h*0.897,20,Color.WHITE,true)
		if not p.tutorial_done: txt(t("timing"),C,h*0.934,17,ICE)
	if sim.skips>0 and game.mode!=2:
		txt("×%d"%sim.combo,401,h*0.39,46,ICE,true,120)
		txt(t("combo"),401,h*0.39+42,19,Color.WHITE,true)
		txt("%s  %d"%[t("skips"),sim.skips],C,game_count_y(),18,Color.WHITE,true)
	if pulse>0: txt(feedback,C,h*0.29-22+30*pulse,27,GOLD,true)

func game_count_y() -> float:
	return 136.0 if game.mode==0 else 178.0

func result() -> void:
	var gain: Dictionary = game.gain
	var y := h*0.16
	txt(t("new" if gain.record else "summary"),C,y-24,28,GOLD if gain.record else ICE,true)
	txt(meters(sim.distance),C,y+52,54,Color.WHITE,true)
	glass(Rect2(34,y+130,412,276),false,30)
	var rows := ["skips","perfects","combo","series" if game.mode==1 else "score","earned"]
	var data := [str(sim.skips),str(sim.perfects),"×%d"%sim.best_combo,str(p.endless_score if game.mode==1 else sim.score),"+%d"%gain.reward]
	for i in rows.size():
		txt(t(rows[i]),63,y+162+i*52,19,DIM,false,214,-1)
		txt(data[i],412,y+162+i*52,21,GOLD if i==4 else Color.WHITE,true,141,1)
	icon("coin",Vector2(340,y+370),0.9,GOLD)
	if not gain.unlocked.is_empty():
		txt(local(gain.unlocked[0]),C,y+445,20,GOLD,true)
	elif sim.perfects==0: txt(t("miss"),C,y+445,17,ICE,true)
	btn("again",t("again"),h-178,true,"again",348,68)
	btn("menu",t("menu"),h-93)
