# Run in the editor binary after editing landforms.gd.
# godot --headless --script res://environments/bake_landscape.gd
extends SceneTree

const Forms := preload("res://environments/landforms.gd")

func _init() -> void:
	for key in 5:
		var land := Forms.new(key,2)
		save_mesh(land.ridge_mesh(),"ridge%d"%key)
		save_mesh(land.coast_mesh(),"coast%d"%key)
		if key==2:
			save_mesh(land.palms(),"palms")
		if key==0:
			save_mesh(land.grass(),"grass")
			save_mesh(land.water(),"water")
	quit()

func save_mesh(mesh:ArrayMesh, id:String) -> void:
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0))
	if id!="water" and id!="grass":
		importer.generate_lods(25.,60.,[])
	var result := ResourceSaver.save(importer.get_mesh(),"res://assets/world/%s.res"%id,ResourceSaver.FLAG_COMPRESS)
	assert(result==OK)
