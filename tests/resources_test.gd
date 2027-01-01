extends SceneTree
# This test loads resources without instantiating the editor-only bakers.
const Catalog = preload("res://stones/catalog.gd")
const Copy = preload("res://localization/copy.gd")
var failures := 0
var counts := {}

func _init() -> void:
	call_deferred("_test")

func check(ok:bool,msg:String) -> void:
	if not ok:
		push_error(msg)
		failures += 1

func walk(folder:String) -> void:
	var dir := DirAccess.open(folder)
	check(dir!=null,folder)
	if dir==null: return
	if folder!="res://" and dir.file_exists(".gdignore"): return
	for part in dir.get_directories():
		if not part.begins_with("."): walk(folder.path_join(part))
	for file in dir.get_files():
		var ext := file.get_extension()
		if ext not in ["gd","gdshader","tres","res","tscn","wav","png"]: continue
		var path := folder.path_join(file)
		var resource := load(path)
		check(resource!=null,"Missing or invalid asset "+path)
		if resource is Script: check(resource.can_instantiate(),"Invalid script "+path)
		if resource is PackedScene:
			var scene: Node = resource.instantiate()
			check(scene!=null,"Broken scene "+path)
			if scene:
				# Let _ready attach runtime children before testing orderly teardown.
				if "save_path" in scene: scene.save_path = "user://resource_probe.json"
				root.add_child(scene)
				scene.queue_free()
		counts[ext] = int(counts.get(ext,0))+1

func _test() -> void:
	walk("res://")
	var names := {}
	var kinds := {}
	var tiers := [0,0,0,0,0]
	var geometry := {}
	for id in Catalog.TABLE.size():
		var s := Catalog.stone(id)
		check(s.mass>0 and s.size>0 and s.density>0 and s.description!="" and s.description_en!="","Incomplete stone "+str(id))
		check(not names.has(s.name),"Duplicate name "+s.name)
		names[s.name] = true
		if Catalog.is_mineral(id): tiers[s.rarity] += 1
		kinds[Catalog.TABLE[id][14]] = true
		for attr in ["speed","bounce","control","flatness","glide","water_drag"]:
			check(s[attr]>0 and s[attr]<=1,s.name+" "+attr)
		var model := Catalog.model(id)
		var hull := hash(model.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		check(not geometry.has(hull),"Duplicate mesh "+s.name)
		geometry[hull] = true
		check(model.mesh.surface_get_material(0) is ShaderMaterial,s.name)
		model.free()
	check(names.size()==63 and tiers==[10,10,10,10,10],"Mineral tiers")
	check(Copy.LOCATIONS.size()==6 and Copy.MODES.size()==6,"Menu coverage")
	for tag in Copy.TEXT: check(Copy.TEXT[tag].size()==2,"Translation "+tag)
	await create_timer(0.55).timeout
	print("RESOURCES ",counts," models=",geometry.size()," forms=",kinds.size()," tiers=",tiers," failures=",failures)
	quit(1 if failures>0 else 0)
