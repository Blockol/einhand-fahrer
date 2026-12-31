extends SceneTree
## Rohformen aus tools/blender/gloves.py nach models/glove_*.res. Aufruf: godot --headless -s tools/gloves.gd -- <ordner>
func _initialize() -> void:
	for id: String in ["brown", "black", "wool"]:
		var f := FileAccess.open(OS.get_cmdline_user_args()[0] + "/" + id + ".bin", FileAccess.READ)
		var n := f.get_32()
		var tris := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TANGENT] = f.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
		a[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(tris * 12).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		print(id, " ", n, " ", ResourceSaver.save(m, "res://models/glove_%s.res" % id, ResourceSaver.FLAG_COMPRESS))
	quit()
