extends SceneTree
## Rechnet alle festen Formen vorab aus und legt sie in models/ ab. Aufruf: godot --headless -s tools/bake.gd
## Liegen neue Blender-Ausgaben in quellen/blend/cars/, werden sie dabei übernommen.

const RAW := "res://quellen/blend/cars/"


func _initialize() -> void:
	Kit.baking = true
	var dir := DirAccess.open(RAW)
	if dir:
		for f in dir.get_files():
			if f.ends_with(".json"):
				_car(f.get_basename())
	for id: String in Parts.ITEMS:
		if id == "stock" and ResourceLoader.exists("res://models/part_stock.res"):
			continue
		_save("part_" + id, Parts._model(id))
	var t := Track.new()
	for kind: String in Track.PROPS:
		_save("prop_" + kind, t._make_prop(kind))
	t.free()
	_save("station", Station._build_mesh())
	_save("slots", Slots._build())
	_save("gate_slat", Station._slat())
	_save("gate_sill", Station._sill())
	_save("slots_drawer", Slots._build_drawer())
	_save("shop", Shop._build())
	_save("kauz_body", Shop._man_body())
	_save("kauz_head", Shop._man_head())
	_save("kauz_beard", Shop._man_beard())
	_save("bay_table", Track._table())
	_save("truck_flat", Station.truck())
	_save("crow_body", Crow._body())
	_save("crow_head", Crow._skull())
	_save("crow_wing", Crow._wing(false))
	_save("crow_tip", Crow._wing(true))
	for id: String in Cockpit.PIECES:
		_save("cockpit_" + id, Cockpit.piece(id))
	print("GEBACKEN")
	quit()


func _car(id: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RAW + id + ".json"))
	var im := ImporterMesh.new()
	for s: String in ["body", "rest", "glow"]:
		var v: Array = d[s][0]
		if v.is_empty():
			continue
		var n: Array = d[s][1]
		var c: Array = d[s][2]
		var u: Array = d[s][3]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in v.size() / 3:
			st.set_normal(Vector3(n[i * 3], n[i * 3 + 1], n[i * 3 + 2]))
			st.set_color(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
			st.set_uv(Vector2(u[i * 2], u[i * 2 + 1]))
			st.add_vertex(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]))
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, s)
	_save("part_stock" if id == "wheel" else "car_" + id, im.get_mesh())


func _save(id: String, m: ArrayMesh) -> void:
	for i in m.get_surface_count():
		m.surface_set_material(i, null)
	var e := ResourceSaver.save(m, "res://models/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
	if e != OK:
		print("FEHLER beim Speichern ", id)
