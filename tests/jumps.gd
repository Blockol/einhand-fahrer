extends RefCounted
## Sprünge zu bestimmten Orten für Testbilder.


static func to(g: Node, s: float, lat: float) -> void:
	g.s = s
	for i in 6:
		g.track.update(g.s, true)
	g.pos = g.track.at(g.s, lat)
	g.lat = lat
	g.head = g.track.heading(g.s)
	g.vel = Vector3.ZERO


static func biome(g: Node, b: int) -> void:
	for i in 400:
		to(g, g.s + 60.0, 6.2)
		if g.track.biome_at(g.s) == b and g.track.biome_at(g.s - 100.0) == b and not g.track.alt:
			return


static func station(g: Node, local: Vector3) -> void:
	var i: int = g.track.stations[0]["i"]
	to(g, i * Track.STEP, 6.2)
	g.pos = Transform3D(Basis(Vector3.UP, g.track.main.head[i]), g.track.main.pos[i]) * local


static func fork(g: Node) -> void:
	for i in 100:
		if g.track.alt:
			break
		to(g, g.s + 40.0, 6.2)
	to(g, g.track.fork_at * Track.STEP - 5.0, 2.1)
