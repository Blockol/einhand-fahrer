class_name Sfx
extends Node
## Aufnahmen aus res://sounds, einige kleine Töne werden berechnet. Eigene Radiomusik kommt aus res://radio.

const RATE := 22050
static var _me: Sfx
static var on_play := Callable()

## Jeder Name kann mehrere Aufnahmen haben, sie wechseln sich zufällig ab. Zweiter Wert: Lautstärke.
const TAKES := {
	"horn": [["hupe"], 0.0], "crash": [["crash_1", "crash_2"], 3.0], "tap": [["stoss_klein"], 0.0], "bump": [["stoss_mittel"], 0.0],
	"door_open": [["tuer_auf_1", "tuer_auf_2"], 0.0], "door_close": [["tuer_zu_1", "tuer_zu_2"], 0.0],
	"start": [["motorstart"], 0.0], "gear": [["gang"], 0.0], "brake_on": [["handbremse_1", "handbremse_2"], 0.0], "brake_off": [["handbremse_los"], -2.0],
	"tires": [["reifen_1", "reifen_2", "reifen_3"], -7.0], "bill": [["geldschein"], -4.0], "slide": [["schotter_1", "schotter_2", "schotter_3"], -2.0], "scrape": [["kratzen"], -3.0],
	"radio_on": [["radio_an"], -4.0], "radio_off": [["radio_aus"], -4.0], "forest": [["nachtwald"], -18.0], "cricket": [["grille"], -22.0],
	"timber": [["baum_1", "baum_2"], 0.0],
	"rocks": [["stein_1", "stein_2"], 1.0], "hooves": [["hufe"], -6.0], "flash": [["blitzer"], -3.0], "airhorn": [["zughupe"], -5.0],
	"thunder": [["donner_1", "donner_2", "donner_3"], -4.0],
	"bell_rail": [["glocke"], -4.0], "trainhorn": [["zughorn"], -2.0], "train": [["zug"], 1.0], "avalanche": [["lawine"], -1.0], "twister": [["wirbel"], -2.0],
	"moo": [["kuh_1", "kuh_2"], -4.0], "plank": [["bohle_1", "bohle_2", "bohle_3"], -3.0], "wave": [["welle"], 1.0], "plash": [["platsch"], 0.0], "barrel": [["fass_1", "fass_2"], -3.0],
	"nitro_go": [["nitro_an"], 0.0], "snore": [["schnarchen_1", "schnarchen_2", "schnarchen_3", "schnarchen_4"], -11.0],
	"gate_up": [["tor_auf"], 0.0], "gate_down": [["tor_zu"], 0.0],
	"caw": [["kraehe_1", "kraehe_2", "kraehe_3", "kraehe_4"], -5.0], "wings": [["fluegel_1", "fluegel_2", "fluegel_3"], -3.0],
}
const LOOPS := {"idle_in": "leerlauf_innen", "idle_out": "leerlauf_aussen", "drive": "motor_1", "push": "motor_2", "stones": "steine", "rain": "regen", "wind": "wind", "air": "fahrtwind", "night": "nacht", "pour": "eingiessen", "nitro": "nitro"}
const SILENT := -60.0

var _loops := {}
var _last_take := {}
var _forest_t := 60.0
var _night_calls: Array = []
var _boost := false
var _cricket_t := 12.0
var radio := AudioStreamPlayer.new()
var tape := AudioStreamPlayer.new()
var radio_on := false
var radio_volume := 0.6
var station_name := ""
var _sounds := {}
var _songs: Array[Dictionary] = []
var _song := -1
var _queue: Array[int] = []
## Im Browser spielt web/radio.js die Songs, unabhängig vom Bildtakt des Spiels.
var _web: JavaScriptObject
## Als Gast bestimmt der Host, was läuft.
var led := false
var _next_seek := 0
var _check := 0.0


func _ready() -> void:
	_me = self
	_sounds["horn"] = _make(0.45, func(t: float) -> float: return (signf(sin(t * TAU * 370)) + signf(sin(t * TAU * 466))) * 0.22 * minf(1.0, (0.45 - t) * 12.0))
	_sounds["crash"] = _make(0.7, func(t: float) -> float: return randf_range(-1, 1) * exp(-t * 7.0) + sin(t * 380.0) * exp(-t * 11.0) * 0.7)
	_sounds["thud"] = _make(0.18, func(t: float) -> float: return sin(TAU * 120.0 * t * (1.0 - t * 2.0)) * exp(-t * 22.0) + randf_range(-0.3, 0.3) * exp(-t * 60.0))
	_sounds["coin"] = _make(0.35, func(t: float) -> float: return sin(TAU * (988.0 if t < 0.07 else 1319.0) * t) * exp(-t * 8.0) * 0.5)
	_sounds["click"] = _make(0.05, func(t: float) -> float: return randf_range(-0.6, 0.6) * exp(-t * 120.0))
	_sounds["splash"] = _make(0.5, func(t: float) -> float: return randf_range(-0.6, 0.6) * sin(minf(t * 20.0, PI / 2)) * exp(-t * 7.0))
	_sounds["ratchet"] = _make(0.06, func(t: float) -> float: return (randf_range(-0.5, 0.5) + sin(t * 9000.0) * 0.4) * exp(-t * 90.0))
	_sounds["gulp"] = _make(0.22, func(t: float) -> float: return sin(TAU * (150.0 * t + 900.0 * t * t)) * sin(minf(t / 0.22, 1.0) * PI) * 0.8)
	_sounds["burp"] = _make(0.45, func(t: float) -> float: return signf(sin(TAU * (95.0 - 40.0 * t) * t)) * (0.6 + 0.4 * sin(t * 150.0)) * sin(t / 0.45 * PI) * 0.35)
	_sounds["shot"] = _make(1.3, func(t: float) -> float: return randf_range(-1, 1) * (exp(-t * 30.0) + 0.28 * exp(-t * 4.5)) + sin(t * 420.0) * exp(-t * 16.0) * 0.7)
	# Klingel, Gebrummel des Alten, knarzender Baum
	_sounds["bell"] = _make(1.1, func(t: float) -> float: return (sin(TAU * 2093.0 * t) + sin(TAU * 4186.0 * 1.003 * t) * 0.45 + sin(TAU * 5650.0 * t) * 0.22) * exp(-t * 5.0) * 0.38)
	_sounds["mumble"] = _make(1.7, func(t: float) -> float:
		var word := maxf(sin(t * 17.0) * 0.6 + sin(t * 7.3) * 0.5, 0.0)
		var pitch := 104.0 + sin(t * 5.1) * 22.0 + sin(t * 13.0) * 9.0
		var buzz := fposmod(t * pitch, 1.0) * 2.0 - 1.0
		return buzz * (0.55 + 0.45 * sin(TAU * (430.0 + sin(t * 9.0) * 170.0) * t)) * word * minf(1.0, (1.7 - t) * 5.0) * 0.30)
	_sounds["creak"] = _make(1.6, func(t: float) -> float:
		var tick := exp(-fposmod(t * (9.0 + t * 26.0), 1.0) * 7.0)
		return (randf_range(-0.6, 0.6) + sin(TAU * (190.0 - t * 40.0) * t) * 0.7) * tick * minf(t * 4.0, 1.0) * minf(1.0, (1.6 - t) * 6.0))
	_sounds["wipe"] = _make(0.16, func(t: float) -> float: return randf_range(-0.22, 0.22) * sin(t / 0.16 * PI))
	for sound: String in TAKES:
		var list: Array[AudioStream] = []
		for file: String in TAKES[sound][0]:
			if ResourceLoader.exists("res://sounds/%s.ogg" % file):
				list.append(load("res://sounds/%s.ogg" % file))
		if not list.is_empty():
			_sounds[sound] = list
	for sound: String in LOOPS:
		if not ResourceLoader.exists("res://sounds/%s.ogg" % LOOPS[sound]):
			continue
		var p := AudioStreamPlayer.new()
		var stream: AudioStreamOggVorbis = load("res://sounds/%s.ogg" % LOOPS[sound])
		stream.loop = true
		p.stream = stream
		p.volume_db = SILENT
		add_child(p)
		_loops[sound] = p

	# Kleiner Autolautsprecher: wenig Bass, Höhen weg, leicht übersteuert.
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Radio")
	var high := AudioEffectHighPassFilter.new()
	high.cutoff_hz = 380
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 2700
	var dist := AudioEffectDistortion.new()
	dist.mode = AudioEffectDistortion.MODE_OVERDRIVE
	dist.drive = 0.12
	for fx: AudioEffect in [high, low, dist]:
		AudioServer.add_bus_effect(bus, fx)
	radio.bus = "Radio"
	# Im Browser wirken Filter nur in dieser Wiedergabeart.
	radio.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	radio.finished.connect(next_song)
	add_child(radio)
	for folder: String in ["res://radio/"]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in ResourceLoader.list_directory(folder):
			if file.get_extension() not in ["ogg", "mp3", "wav"]:
				continue
			if file.get_basename() == "kassette":
				tape.stream = load(folder + file)
			else:
				_songs.append({"name": file.get_basename(), "stream": load(folder + file)})
	if OS.has_feature("web"):
		_web = JavaScriptBridge.get_interface("Radio")
	if _songs.is_empty() and _web == null:
		_songs.append({"name": "Testmelodie", "stream": _melody()})
	if tape.stream == null:
		# Selbst gebautes Einlegen: Klappe, Einrasten, Motor läuft an.
		tape.stream = _make(0.9, func(t: float) -> float:
			var v := randf_range(-1, 1) * (exp(-t * 60.0) * 0.6 + exp(-absf(t - 0.22) * 90.0) * 0.8 + exp(-absf(t - 0.42) * 110.0))
			return v + sin(t * 700.0) * exp(-absf(t - 0.42) * 70.0) * 0.5 + randf_range(-0.05, 0.05) * smoothstep(0.45, 0.6, t) * (0.9 - t) * 3.0)
	tape.bus = "Radio"
	tape.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	tape.finished.connect(_play_song)
	add_child(tape)


func _make(length: float, f: Callable) -> AudioStreamWAV:
	var data := PackedByteArray()
	var n := int(length * RATE)
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE), -1.0, 1.0) * 30000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	return s


func _melody() -> AudioStreamWAV:
	var notes := [0, 4, 7, 12, 9, 7, 4, 7, 5, 9, 12, 9, 7, 5, 4, 2]
	var bass := [0, 0, -3, -3, 5, 5, 7, 7]
	var beat := 0.24
	var samples := int(beat * notes.size() * RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var t := float(i) / RATE
		var n := int(t / beat) % notes.size()
		var u := fmod(t, beat)
		var f := 330.0 * pow(2.0, notes[n] / 12.0)
		var b := 165.0 * pow(2.0, bass[n / 2] / 12.0)
		var v := (absf(fmod(t * f, 1.0) * 4.0 - 2.0) - 1.0) * exp(-u * 7.0) * 0.4 + signf(sin(TAU * b * t)) * 0.14
		if n % 4 == 2:
			v += randf_range(-0.3, 0.3) * exp(-u * 40.0)
		data.encode_s16(i * 2, int(clampf(v, -1, 1) * 28000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = samples
	return s


## Jeden Ton einmal unhörbar abspielen, damit der erste echte nicht ruckelt.
func warm_up() -> void:
	var all: Array[AudioStream] = []
	for sound: String in _sounds:
		if _sounds[sound] is Array:
			all.append_array(_sounds[sound])
		else:
			all.append(_sounds[sound])
	for p: AudioStreamPlayer in _loops.values():
		p.volume_db = -80
		p.play()
	for stream in all:
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = -80
		add_child(p)
		p.finished.connect(p.queue_free)
		p.play()


static func play(sound: String, db := 0.0, pitch := 1.0) -> void:
	if _me == null:
		return
	if on_play.is_valid():
		on_play.call(sound, db, pitch)
	_me._start(sound, db, pitch)


## Garagentor: jeder hört es selbst, je nach Abstand. from: schon zurückgelegter Teil der Bewegung.
var _gate: AudioStreamPlayer


func gate(up: bool, db: float, from: float) -> void:
	if is_instance_valid(_gate):
		_gate.queue_free()
	_gate = _start("gate_up" if up else "gate_down", db, randf_range(0.97, 1.03))
	if _gate and from > 0.1:
		_gate.play(from * 3.4)


## Nur hier hörbar, wird nicht an Mitspieler geschickt.
func local(sound: String, db := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	return _start(sound, db, pitch)


func _start(sound: String, db: float, pitch: float) -> AudioStreamPlayer:
	if not _sounds.has(sound):
		return null
	var p := AudioStreamPlayer.new()
	if _sounds[sound] is Array:
		var list: Array = _sounds[sound]
		var i := randi() % list.size()
		if list.size() > 1 and i == _last_take.get(sound, -1):
			i = (i + 1) % list.size()
		_last_take[sound] = i
		p.stream = list[i]
		db += TAKES[sound][1]
	else:
		p.stream = _sounds[sound]
	p.volume_db = db - 6.0
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


## Blendet jeden Dauerton weich ein und aus. soft: je kleiner, desto langsamer der Übergang.
func _loop(sound: String, db: float, delta: float, pitch := 1.0, soft := 3.5) -> void:
	if not _loops.has(sound):
		return
	var p: AudioStreamPlayer = _loops[sound]
	if db > SILENT and not p.playing:
		p.volume_db = -45.0
		p.play()
	p.volume_db = lerpf(p.volume_db, db, 1.0 - exp(-soft * delta))
	p.pitch_scale = pitch
	if db <= SILENT and p.playing and p.volume_db < -52.0:
		p.stop()


## Dauergeräusche mischen. here: in der Fahrt (nicht im Menü), inside: im Auto, engine: Motor läuft.
func ambience(delta: float, here: bool, inside: bool, engine: bool, g: Dictionary) -> void:
	var v: float = g["speed"]
	var rolling := clampf(v / 5.0, 0.0, 1.0)
	var push: float = clampf(g["gas"], 0.0, 1.0)
	engine = engine and here
	_loop("idle_in", lerpf(-24.0, -44.0, maxf(rolling, push)) if engine and inside else SILENT, delta)
	_loop("idle_out", -24.0 if engine and not inside else SILENT, delta)
	var pitch: float = 0.78 + g["rpm"] * 0.42
	var moving := engine and inside and (rolling > 0.02 or push > 0.0)
	_loop("drive", lerpf(-25.0, -5.5, rolling) - push * 4.0 if moving else SILENT, delta, pitch)
	_loop("push", lerpf(-11.0, -3.0, rolling) if moving and push > 0.05 else SILENT, delta, pitch)
	_loop("air", lerpf(-40.0, -20.0, clampf((v - 6.0) / 24.0, 0.0, 1.0)) if here and inside and v > 6.0 else SILENT, delta)
	_loop("stones", lerpf(-22.0, -5.0, clampf(v / 14.0, 0.0, 1.0)) if here and g["stones"] and v > 1.0 else (lerpf(-32.0, -17.0, clampf(v / 14.0, 0.0, 1.0)) if here and g["trail"] and v > 1.0 else SILENT), delta, 0.9 + minf(v, 25.0) * 0.012)
	_loop("rain", (-19.0 if inside else -21.0) if here and g["rain"] else SILENT, delta, 1.0, 1.2)
	_loop("wind", (-13.0 if inside else -9.0) + g.get("rush", 0.0) * 5.0 if here and g["gale"] else (-30.0 if inside else (-28.0 if g["night"] else -17.0)) if here else SILENT, delta, 1.0 + g.get("rush", 0.0) * 0.45, 1.2)
	_loop("night", (-34.0 if inside else -25.0) if here and g["night"] else SILENT, delta, 1.0, 1.2)
	# Nitro: Zünden, dann Brausen, solange es brennt.
	var boost: bool = here and g["nitro"]
	if boost and not _boost:
		_start("nitro_go", 2.0, 1.0)
	_boost = boost
	_loop("nitro", (-10.0 if inside else -7.0) if boost else SILENT, delta, 0.94 + minf(v, 45.0) * 0.004, 9.0)
	_watch_radio(delta)
	_loop("pour", -8.4 if here and g["pour"] else SILENT, delta, 1.0, 9.0)
	# Grillen und Tierrufe: leise, selten und mit zufälligen Pausen, aber nie ohne den ruhigen Nachtklang darunter.
	var bed: AudioStreamPlayer = _loops.get("night")
	var night_heard: bool = here and g["night"] and bed != null and bed.playing and bed.volume_db > -40.0
	for p: Variant in _night_calls.duplicate():
		if not is_instance_valid(p) or p.is_queued_for_deletion():
			_night_calls.erase(p)
		elif not night_heard:
			p.volume_db -= 40.0 * delta
			if p.volume_db < -65.0:
				_night_calls.erase(p)
				p.queue_free()
	if night_heard:
		_cricket_t -= delta
		if _cricket_t <= 0.0:
			_cricket_t = randf_range(25.0, 60.0)
			# Leises Zirpen, das langsam auftaucht und ebenso wieder verschwindet.
			var call := _start("cricket", -14.0 if inside else -8.0, randf_range(0.95, 1.05))
			_night_calls.append(call)
			if call:
				var full := call.volume_db
				var long: float = call.stream.get_length()
				var fade := minf(2.5, long * 0.35)
				call.volume_db = full - 30.0
				var tw := call.create_tween()
				tw.tween_property(call, "volume_db", full, fade)
				tw.tween_interval(maxf(long - fade * 2.0, 0.0))
				tw.tween_property(call, "volume_db", full - 30.0, fade)
		_forest_t -= delta
		if _forest_t <= 0.0:
			_forest_t = randf_range(70.0, 160.0)
			_night_calls.append(_start("forest", 0.0 if not inside else -6.0, 1.0))


func toggle_radio() -> void:
	radio_on = not radio_on
	play("radio_on" if radio_on else "radio_off")
	if not radio_on:
		_stop_song()
	elif led:
		# Welcher Song läuft, sagt gleich der Host.
		_song = -1
		station_name = "KASSETTE ..."
	else:
		_start_song()


## Runde verlassen: Radio ohne Knopfgeräusch aus.
func radio_off() -> void:
	radio_on = false
	_song = -1
	_stop_song()


func _stop_song() -> void:
	if _web:
		_web.stop()
	radio.stop()
	tape.stop()


## Browser-Radio: Songliste abholen, Anzeige setzen, nächsten Song starten.
func _watch_radio(delta: float) -> void:
	_check -= delta
	if _web == null or _check > 0.0:
		return
	_check = 0.25
	_read_names()
	if not radio_on or _song < 0:
		return
	if str(_web.phase()) == "song":
		station_name = _songs[_song]["name"]
	if _web.done() and not led:
		next_song()


func _read_names() -> void:
	if _web and _songs.is_empty():
		var names: Variant = JSON.parse_string(str(_web.names()))
		if names is Array:
			for n: Variant in names:
				_songs.append({"name": str(n)})


## Stand für die Mitfahrer: an, Song, Stelle in Sekunden (-1: Kassette wird eingelegt).
func radio_state() -> Array:
	var at := -1.0
	if radio_on:
		at = float(_web.pos()) if _web else (radio.get_playback_position() if radio.playing else -1.0)
	return [radio_on, _song, snappedf(at, 0.01)]


## Gast: dasselbe Radio wie beim Host. Nur bei deutlichem Versatz springen, sonst stört es mehr als es hilft.
func follow_radio(on: bool, song: int, at: float) -> void:
	_read_names()
	if not on or song < 0 or song >= _songs.size():
		if radio_on and not on:
			radio_on = false
			_stop_song()
		return
	if not radio_on or song != _song:
		radio_on = true
		_song = song
		_begin(maxf(at, 0.0))
	elif _web and at >= 0.0:
		var here := float(_web.pos())
		if here < 0.0 and str(_web.phase()) == "done" and Time.get_ticks_msec() > _next_seek:
			_next_seek = Time.get_ticks_msec() + 5000
			_begin(at)
		elif here >= 0.0 and absf(here - at) > 0.6 and Time.get_ticks_msec() > _next_seek:
			_next_seek = Time.get_ticks_msec() + 5000
			_web.seek(at + 0.05)


func set_radio_volume(v: float) -> void:
	radio_volume = clampf(v, 0.0, 1.0)
	radio.volume_db = linear_to_db(maxf(radio_volume * radio_volume, 0.0001))
	tape.volume_db = radio.volume_db
	if _web:
		_web.volume(radio_volume * radio_volume)


func next_song() -> void:
	if radio_on:
		_start_song()


## Zufällige Reihenfolge: Erst wenn alle liefen, wird neu gemischt, und nie kommt derselbe Song zweimal nacheinander.
func pick_song() -> int:
	if _queue.is_empty():
		for i in _songs.size():
			_queue.append(i)
		_queue.shuffle()
		if _queue.size() > 1 and _queue[0] == _song:
			_queue.push_back(_queue.pop_front())
	_song = _queue.pop_front()
	return _song


## Vor jedem Song wird hörbar eine neue Kassette eingelegt.
func _start_song() -> void:
	_read_names()
	if _songs.is_empty():
		return
	pick_song()
	_begin(0.0)


func _begin(at: float) -> void:
	station_name = "KASSETTE ..."
	set_radio_volume(radio_volume)
	if _web:
		_web.play(_songs[_song]["name"], at)
	else:
		tape.play()


func _play_song() -> void:
	if not radio_on:
		return
	radio.stream = _songs[_song]["stream"]
	station_name = _songs[_song]["name"]
	radio.play()
