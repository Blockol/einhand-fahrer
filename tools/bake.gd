extends SceneTree
## Rechnet alle festen Formen vorab aus und legt sie in models/ ab. Aufruf: godot --headless -s tools/bake.gd
## Liegen neue Blender-Ausgaben in quellen/blend/cars/, werden sie dabei übernommen.

const Cut := preload("res://tools/cut.gd")
const RAW := "res://quellen/blend/cars/"


func _initialize() -> void:
	Kit.baking = true
	# Nur die Formen der großen Ereignisse neu rechnen: -- neu
	if "neu" in OS.get_cmdline_user_args():
		_big()
		print("GEBACKEN")
		quit()
		return
	var dir := DirAccess.open(RAW)
	if dir:
		for f in dir.get_files():
			if f.ends_with(".json"):
				_car(f.get_basename())
	for id: String in Parts.ITEMS:
		if id == "stock" and ResourceLoader.exists("res://models/part_stock.res"):
			continue
		_save("part_" + id, Parts._model(id))
	for id: String in ["wing_l", "wing_r"]:
		_save("part_" + id, Parts._model(id))
	for id: String in ["dachs_body", "dachs_head"]:
		_save("part_" + id, Parts._model(id))
	for id: String in Stages.PARTS:
		_save(id, Stages.PARTS[id].call())
	for id: String in Rider.PARTS:
		_save(id, Rider.PARTS[id].call())
	for id: String in Lookout.PARTS:
		_save(id, Lookout.PARTS[id].call())
	for id: String in Walker.PARTS:
		_save(id, Walker.PARTS[id].call())
	for id: String in Wild.PARTS:
		_save(id, Wild.PARTS[id].call())
	for id: String in Beast.PARTS:
		_save(id, Beast.PARTS[id].call())
	for id: String in ["coin", "rock", "balloon"]:
		_save("sky_" + id, Soar.make(id))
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
	_save("crow_fold", Crow._fold())
	_save("deer_body", Deer._body())
	_save("deer_crown", Deer._antlers())
	_save("deer_thigh_0", Deer._thigh(0))
	_save("deer_thigh_1", Deer._thigh(1))
	_save("deer_shin", Deer._shin())
	for n in 3:
		_save("boulder_%d" % n, RoadEvents._boulder(n))
	for id: String in ["works_cone", "works_board", "works_sign", "works_pile", "cam_box", "ramp"]:
		_save(id, RoadEvents._model(id))
	_big()
	for id: String in Cockpit.PIECES:
		if id.ends_with("shell"):
			_cabin(id, "van" if id.begins_with("van") else "wagon")
		else:
			_save("cockpit_" + id, Cockpit.piece(id))
	print("GEBACKEN")
	quit()


## Trennt vom Innenraum ab, was über die Karosserie hinausragt, und schneidet die Türen am Umriss.
func _cabin(id: String, kind: String) -> void:
	var pre := "cockpit_" + ("van_" if kind == "van" else "")
	var bits := Cut.pick(Cut.soup(Cockpit.piece(id).surface_get_arrays(0)), func(c: Vector3, _n: Vector3, _u: Vector2) -> bool:
		return c.y > 1.45 or (c.y > 1.15 and absf(c.x) > 0.56) or (c.y > 1.03 and absf(c.x) > 0.66) or absf(c.x) > 0.812 or (kind == "wagon" and c.y > 0.94 and c.z > 1.80) or (c.z < -0.98 and c.y > 0.8))
	_keep(pre + "hull", bits[0])
	_keep(pre + "shell", bits[1])
	var trim := Cut.empty()
	for i in 2:
		var parts := Cut.door(Cut.soup(Cockpit.door_mesh([-1.0, 1.0][i], kind == "van").surface_get_arrays(0)), PlayerCar.DOORS[kind], [-1.0, 1.0][i], 0.0)
		_keep(pre + ["door_l", "door_r"][i], parts[0])
		Cut.join(trim, parts[1])
	_keep(pre + "trim", trim)


func _keep(id: String, s: Array) -> void:
	var m := ArrayMesh.new()
	Cut.surface(m, s, "")
	_save(id, m)


## Kanten, die erst bei offener Tür zu sehen sind. on_car: am Rahmen, sonst an der Tür.
func _edges(kind: String, s: float, on_car: bool) -> Array:
	var k := Kit.new()
	var o: Array = PlayerCar.DOORS[kind]
	var wide: float = PlayerCar.CARS[kind]["half"].x - 0.02
	var x := s * (wide + 0.755) * 0.5
	var t := wide - 0.755
	var dark := Color(0.085, 0.085, 0.09)
	var out := 0.012 if on_car else -0.012
	var belt := 1.0 if kind == "wagon" else 1.10
	k.use(Kit.RUBBER, 0.1, 0.004)
	k.box(Vector3(x, (o[0].y + belt) * 0.5, o[1].x + out), Vector3(t, belt - o[0].y, 0.02), dark)
	k.box(Vector3(x, (o[0].y + belt) * 0.5, o[0].x - out), Vector3(t, belt - o[0].y, 0.02), dark)
	k.box(Vector3(x, o[0].y - out, (o[0].x + o[1].x) * 0.5), Vector3(t, 0.02, o[1].x - o[0].x), dark)
	if not on_car:
		k.box(Vector3(x, belt - 0.02, (o[0].x + o[1].x) * 0.5), Vector3(t, 0.02, o[1].x - o[0].x - 0.03), dark)
		k.use(Kit.CHROME, 0.2, 0.003).box(Vector3(x, 0.80, o[1].x - 0.001), Vector3(t * 0.4, 0.09, 0.006), Color(0.5, 0.5, 0.5))
	return Cut.soup(k.mesh().surface_get_arrays(0))


## Zerlegt die Karosserie eines Spielerautos in Rumpf, zwei Türen und die dunkle Innenseite.
func _split(id: String, kind: String, raw: Dictionary) -> void:
	var out := {"": ArrayMesh.new(), "_door_l": ArrayMesh.new(), "_door_r": ArrayMesh.new()}
	var inner := Cut.empty()
	var belt := 0.99 if kind == "wagon" else 1.15
	for sf: String in raw:
		# Die Rückseiten der Scheiben fehlen, sonst sähe man von innen gegen dunkles Glas.
		var src: Array = Cut.pick(raw[sf], func(c: Vector3, n: Vector3, u: Vector2) -> bool:
			# Beim Kombi läuft unter dem Dach eine geschlossene Platte durch, die sähe man durch die offene Tür.
			if kind == "wagon" and absf(n.y) > 0.8 and c.y > 0.9 and c.y < 1.0 and absf(c.x) < 0.75 and c.z > -0.88 and c.z < 1.86 and sf != "glow":
				return true
			var flat := int(u.x + 0.5) in [Kit.GLASS, Kit.RUBBER]
			return flat and sf == "rest" and c.y > belt and c.y < (1.5 if kind == "wagon" else 1.9) and absf(c.z) < 2.32 and n.dot(Vector3(c.x, 0, c.z - 0.3 if absf(c.x) < 0.7 else 0.0).normalized()) < -0.3)[1]
		for i in 2:
			var parts := Cut.door(src, PlayerCar.DOORS[kind], [-1.0, 1.0][i], 0.5)
			src = parts[1]
			if sf == "rest":
				Cut.join(parts[0], _edges(kind, [-1.0, 1.0][i], false))
			Cut.surface(out[["_door_l", "_door_r"][i]], parts[0], sf)
		Cut.surface(out[""], src, sf)
		if sf != "glow":
			Cut.join(inner, Cut.liner(src))
	for i in 2:
		Cut.join(inner, _edges(kind, [-1.0, 1.0][i], true))
	for part: String in out:
		_save("car_" + id + part, out[part])
	# Hinter der Windschutzscheibe ist die Karosserie geschlossen. Von innen muss man dort hinaussehen.
	var c: Dictionary = PlayerCar.CARS[kind]
	var low: Vector3 = c["low"]
	var high: Vector3 = c["top"]
	var run := (high - low).normalized()
	var face := Vector3.RIGHT.cross(run)
	var slim: float = (c["pane"].x - c["pane"].y) / low.distance_to(high)
	inner = Cut.carve(inner, [[face, face.dot(low) + 0.12], [-face, -face.dot(low) + 0.12], [run, run.dot(high) - 0.01], [-run, -run.dot(low) - 0.01],
		[Vector3(1, 0, 0) + run * slim, c["pane"].x - 0.01 + slim * run.dot(low)], [Vector3(-1, 0, 0) + run * slim, c["pane"].x - 0.01 + slim * run.dot(low)]])[1]
	var m := ArrayMesh.new()
	Cut.surface(m, inner, "rest")
	_save("car_" + id + "_liner", m)


## Räder je Achse, um die Achsmitte gebaut. Der Name jeder Fläche sagt, wo sie hingehört: axle_z_y_radius.
func _axles(id: String, d: Dictionary) -> void:
	var m := ArrayMesh.new()
	for key: String in d:
		if not key.begins_with("axle"):
			continue
		var at := key.split("_")
		var mid := Vector3(0, float(at[2]), float(at[1]))
		var s := Cut.empty()
		for i in d[key][0].size() / 3:
			s[0].append(Vector3(d[key][0][i * 3], d[key][0][i * 3 + 1], d[key][0][i * 3 + 2]) - mid)
			s[1].append(Vector3(d[key][1][i * 3], d[key][1][i * 3 + 1], d[key][1][i * 3 + 2]))
			s[2].append(Color(d[key][2][i * 4], d[key][2][i * 4 + 1], d[key][2][i * 4 + 2], d[key][2][i * 4 + 3]))
			s[3].append(Vector2(d[key][3][i * 2], d[key][3][i * 2 + 1]))
		Cut.surface(m, s, key)
	if m.get_surface_count() > 0:
		_save("car_%s_axles" % id, m)


func _big() -> void:
	for id: String in Perils.PARTS:
		if id != "works_sign":
			_save(id, Perils.PARTS[id].call())
	for n in 3:
		_save("cow_body_%d" % n, Cow._body(n))
		_save("cow_head_%d" % n, Cow._head(n))
		_save("cow_tail_%d" % n, Cow._whip(n))
		_save("cow_thigh_%d" % n, Cow._thigh(n))
		_save("cow_shin_%d" % n, Cow._shin(n))


func _car(id: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RAW + id + ".json"))
	_axles(id, d)
	var im := ImporterMesh.new()
	var raw := {}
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
		raw[s] = Cut.soup(st.commit_to_arrays())
		st.index()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays(), [], {}, null, s)
	if id in ["player", "bus"]:
		_split(id, "van" if id == "bus" else "wagon", raw)
		return
	_save("part_stock" if id == "wheel" else "car_" + id, im.get_mesh())


func _save(id: String, m: ArrayMesh) -> void:
	for i in m.get_surface_count():
		m.surface_set_material(i, null)
	var e := ResourceSaver.save(m, "res://models/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
	if e != OK:
		print("FEHLER beim Speichern ", id)
