class_name RoadEvents
extends Node3D
## Seltene Ereignisse am Weg: Krähenschwarm auf der Straße und ein Baum, der umstürzt.
## Wo sie liegen, gehört zur Strecke (track.flocks, track.falls) und ist deshalb bei allen gleich.

const FALL := 1.7
const TREE := 12.5

var game: Node
var _birds: Array[Crow] = []
var _tree := Node3D.new()
var _shown := -1


func _ready() -> void:
	for n in 7:
		var c := Crow.new()
		c.scale = Vector3.ONE * 1.7
		c.visible = false
		add_child(c)
		_birds.append(c)
	_tree.visible = false
	add_child(_tree)


func reset() -> void:
	_shown = -1


func update(delta: float) -> void:
	_crows(delta)
	_falling(delta)


func _crows(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var best := {}
	for f in t.flocks:
		if best.is_empty() or absf(f["i"] * Track.STEP - s) < absf(best["i"] * Track.STEP - s):
			best = f
	var near: bool = not best.is_empty() and absf(best["i"] * Track.STEP - s) < 170.0
	for b in _birds:
		b.visible = near and best["up"] < 6.0
	if not near:
		return
	var at: float = best["i"] * Track.STEP
	var v: float = game.vel.length()
	if best["up"] < 0.0 and at - s < maxf(9.0, v * 0.75) and at > s - 6.0:
		best["up"] = 0.0
		if not game.coop.guest:
			Sfx.play("caw", 0.0)
			Sfx.play("wings", 0.0)
	if best["up"] >= 0.0:
		best["up"] += delta
		# Wer schnell mitten hindurchfährt, fängt sich eine ein.
		if not game.coop.guest and not best["hit"] and s > at - 2.0:
			best["hit"] = true
			if v > 9.0 and absf(game.lat - best["lat"]) < 3.4:
				game.spawn_item("crow")
				Sfx.play("caw", 3.0)
				game.shout("Eine Krähe im Auto!", "Pack sie und wirf sie aus dem Fenster")
	var rng := RandomNumberGenerator.new()
	rng.seed = best["i"]
	for n in _birds.size():
		var b := _birds[n]
		var ds := rng.randf_range(-4.0, 4.0)
		var dl := rng.randf_range(-2.6, 2.6)
		var turn := rng.randf() * TAU
		var delay := rng.randf() * 0.35
		var rise := rng.randf_range(3.2, 5.5)
		var out := rng.randf_range(-6.0, 6.0) + signf(dl) * 3.0
		var u := maxf(best["up"] - delay, 0.0)
		var p := t.at(at + ds + u * 6.5, best["lat"] + dl + out * u * 0.8)
		var hop := absf(sin(Time.get_ticks_msec() * 0.004 + n * 2.0)) * 0.03 if u == 0.0 and n % 3 == 0 else 0.0
		b.position = p + Vector3.UP * (0.19 + hop + rise * u * (0.6 + u * 0.25))
		b.flap = move_toward(b.flap, 1.0 if u > 0.0 else 0.0, delta * 6.0)
		b.rotation = Vector3(0.35 * minf(u * 3.0, 1.0), lerp_angle(turn, t.heading(at) - out * 0.12, minf(u * 3.0, 1.0)), 0)


func _falling(delta: float) -> void:
	var t: Track = game.track
	var s: float = game.s
	var best := {}
	for f in t.falls:
		var ahead: float = f["i"] * Track.STEP - s
		if ahead > -60.0 and ahead < 260.0:
			best = f
			break
	_tree.visible = not best.is_empty()
	if best.is_empty():
		return
	var i: int = best["i"]
	var ahead: float = i * Track.STEP - s
	var v: float = game.vel.length()
	# Spät genug, dass man sofort reagieren muss: Er schlägt etwa eine gute halbe Sekunde vor dem Auto auf.
	if best["t"] <= 0.0 and v > 6.0 and ahead < 11.0 + v * 1.9 and ahead > 12.0 and not game.coop.guest:
		best["t"] = 0.001
		# Bersten und Aufschlag sind eine Aufnahme, der Aufschlag liegt genau bei FALL.
		Sfx.play("timber")
		game.shout("Achtung, ein Baum!", "Weich nach links aus" if best["side"] > 0.0 else "Weich nach rechts aus")
	if best["t"] > 0.0:
		best["t"] += delta
		if best["t"] >= FALL and not best["down"]:
			best["down"] = true
			t.fell(best)
			if not game.coop.guest and ahead > -30.0:
				game._shake = maxf(game._shake, clampf(1.0 - absf(ahead) / 90.0, 0.0, 1.0) * 0.5)
	if _shown != i:
		_shown = i
		for c in _tree.get_children():
			c.queue_free()
		var look := MeshInstance3D.new()
		look.mesh = t._prop("fir_snow" if t.main.biome[i] == Track.Biome.SNOW else "fir2")
		look.scale = Vector3.ONE * (TREE / (15.0 if t.main.biome[i] == Track.Biome.SNOW else 20.0))
		_tree.add_child(look)
		var k := Kit.new().use(Kit.WOOD, 0.6, 0.0)
		var bark := Color(0.40, 0.29, 0.19)
		k.cyl(Vector3(0, TREE * 0.4, 0), 0.36, 0.13, TREE * 0.8, 14, bark)
		# Äste rundum, damit der Baum auch liegend von Weitem als Hindernis zu erkennen ist.
		for n in 26:
			var y := 1.6 + n * 0.34
			var a := n * 2.4
			var long := lerpf(1.9, 0.7, n / 26.0)
			k.rod(Vector3(0, y, 0), Vector3(cos(a) * long, y + 0.45, sin(a) * long), 0.05, bark.darkened(0.15), 6)
		k.node(_tree)
	var side: float = best["side"]
	var fall := clampf(best["t"] / FALL, 0.0, 1.0)
	var lean := pow(fall, 2.4) * 1.49
	if best["down"]:
		# Federt beim Aufschlagen kurz nach.
		var after: float = best["t"] - FALL
		lean -= absf(sin(after * 9.0)) * 0.05 * exp(-after * 4.0)
	_tree.position = t.at(i * Track.STEP, side * (Track.EDGE + 2.0)) + Vector3.UP * (0.15 + 0.25 * fall)
	_tree.basis = Basis(Vector3.UP, t.heading(i * Track.STEP)) * Basis(Vector3.BACK, lean * side)
