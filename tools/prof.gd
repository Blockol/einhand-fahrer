extends SceneTree
## Misst, wie lange die einzelnen Bauschritte dauern.
func _t(n: String, f: Callable) -> void:
	var t := Time.get_ticks_msec()
	f.call()
	print("PROF %s %d ms" % [n, Time.get_ticks_msec() - t])
func _initialize() -> void:
	_t("paint", func(): Kit.paint())
	_t("parts", func():
		for id in Parts.ITEMS: Parts.model(id))
	_t("cars", func():
		for t in Cars.TYPES:
			for v in Cars.TYPES[t]["colors"].size(): Cars.traffic(t, v))
	_t("ground", func(): Track.material("ground"))
	var tr := Track.new()
	root.add_child(tr)
	_t("setup", func(): tr.setup(3))
	_t("props", func():
		for k in Track.PROPS: tr._prop(k))
	_t("chunks", func(): tr.update(120.0, true))
	var n := Node3D.new()
	_t("station", func(): Station.build(n, tr, 40, Vector3.ZERO, 0.0))
	_t("cockpit", func():
		var c := Cockpit.new()
		root.add_child(c))
	_t("sfx", func():
		var s := Sfx.new()
		root.add_child(s)
		if s.has_method("warm_up"): s.warm_up())
	quit()
