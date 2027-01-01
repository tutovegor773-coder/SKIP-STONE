extends SceneTree
# --headless --path SKIP_STONE_FINAL --script res://tests/lake_test.gd
const Village = preload("res://environments/abandoned.gd")
const Rig = preload("res://scripts/rig.gd")
const Palette = preload("res://materials/palettes.gd")
const Tuning = preload("res://resources/balance.tres")
var problems := 0

func check(condition:bool, message:String) -> void:
	if not condition:
		printerr("Abandoned Lake: ",message)
		problems += 1

func _initialize() -> void:
	run.call_deferred()

func project(cam:Transform3D, p:Vector3, aspect:float) -> Vector2:
	var local := cam.affine_inverse() * p
	var scale := -2.*local.z*tan(deg_to_rad(32.))
	return Vector2(.5+local.x/(scale*aspect), .5-local.y/scale)

func run() -> void:
	for path in Village.ASSETS:
		check(ResourceLoader.exists(Village.BASE+path), "missing "+path)
	if problems:
		quit(1)
		return
	var lake := Village.new()
	root.add_child(lake)
	for quality in 4:
		lake.configure(quality, Palette.for_scene(5,2))
		lake.set_wind(.12)
		for weather in 5:
			lake.update_light(Palette.for_scene(5,weather))
		check(lake.get_child_count()==7,"district count after quality change")
	var triangles := 0
	var mural := PackedVector3Array()
	for child: MeshInstance3D in lake.get_children():
		check(child.layers==Village.SHORE,"reflection layer "+child.name)
		check(child.mesh!=null and child.material_override is ShaderMaterial,"missing mesh or material")
		if child.mesh==null: continue
		var arrays := child.mesh.surface_get_arrays(0)
		var points:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var tags:PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		triangles += arrays[Mesh.ARRAY_INDEX].size()/3
		var margin := INF
		var closest := Vector3.ZERO
		for i in points.size():
			var p := points[i]
			if roundi(tags[i].x)==4:
				mural.append(p)
			# Check the worst-case lateral throw and a little headroom above
			# the maximum ballistic apex. Small floating leaves are deliberate.
			if p.y<.09 or p.y>2.42 or p.z>0.: continue
			var distance := absf(p.x)+p.z*Tuning.spread
			if distance<margin:
				margin = distance
				closest = p
		check(margin>.12, "%s narrows throw lane at %s (%.3f m)"%[child.name,closest,margin])
	check(mural.size()==4 and mural.has(Village.MURAL_LEFT) and mural.has(Village.MURAL_RIGHT), "G472 must be a facade quad")
	check(triangles>=12000 and triangles<=80000,"mesh budget")
	var idle := Transform3D(Basis.from_euler(Vector3(Rig.SHORE_PITCH,0.,0.)),Rig.SHORE)
	check(Village.tour(1.).is_equal_approx(idle),"camera return does not match idle rig")
	var prev := Village.tour(0.)
	var center:Vector3 = (Village.MURAL_LEFT+Village.MURAL_RIGHT)*.5
	for i in range(1,321):
		var view := Village.tour(i/320.)
		check(view.is_finite() and view.origin.y>.3,"invalid eye position")
		check(view.origin.distance_to(prev.origin)<.28,"discontinuous tour path")
		prev = view
	check(project(Village.tour(.625),center,.46).distance_to(Vector2(.5,.5))<.09,"mural reveal off centre")
	for aspect: float in [.46,.5,.5625]:
		for yaw: float in [-.008,.008]:
			var view := Transform3D(Basis.from_euler(Vector3(Rig.SHORE_PITCH,yaw,0.)),Rig.SHORE)
			# Painted glyphs sit within the outer 7% of the stencil.
			var a := project(view,Village.MURAL_LEFT.lerp(Village.MURAL_RIGHT,.07),aspect)
			var b := project(view,Village.MURAL_LEFT.lerp(Village.MURAL_RIGHT,.93),aspect)
			check(a.x>.009 and b.x<.49 and b.x-a.x>.29, "G472 width or horizontal bounds")
			check(a.y<.43 and b.y>.19, "G472 enters the upper HUD")
	print("LAKE: ",triangles," triangles; ",problems," failures")
	lake.free()
	quit(1 if problems else 0)
