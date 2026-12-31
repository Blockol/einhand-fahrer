class_name Sfx
extends Node
## Alle Töne werden beim Start berechnet. Eigene Radiomusik kommt aus res://radio.

const RATE := 22050
static var _me: Sfx
static var on_play := Callable()

var engine := AudioStreamPlayer.new()
var radio := AudioStreamPlayer.new()
var radio_on := false
var radio_volume := 0.6
var station_name := ""
var _sounds := {}
var _songs: Array[Dictionary] = []
var _song := 0


func _ready() -> void:
	_me = self
	_sounds["horn"] = _make(0.45, func(t: float) -> float: return (signf(sin(t * TAU * 370)) + signf(sin(t * TAU * 466))) * 0.22 * minf(1.0, (0.45 - t) * 12.0))
	_sounds["crash"] = _make(0.7, func(t: float) -> float: return randf_range(-1, 1) * exp(-t * 7.0) + sin(t * 380.0) * exp(-t * 11.0) * 0.7)
	_sounds["thud"] = _make(0.18, func(t: float) -> float: return sin(TAU * 120.0 * t * (1.0 - t * 2.0)) * exp(-t * 22.0) + randf_range(-0.3, 0.3) * exp(-t * 60.0))
	_sounds["coin"] = _make(0.35, func(t: float) -> float: return sin(TAU * (988.0 if t < 0.07 else 1319.0) * t) * exp(-t * 8.0) * 0.5)
	_sounds["click"] = _make(0.05, func(t: float) -> float: return randf_range(-0.6, 0.6) * exp(-t * 120.0))
	_sounds["splash"] = _make(0.5, func(t: float) -> float: return randf_range(-0.6, 0.6) * sin(minf(t * 20.0, PI / 2)) * exp(-t * 7.0))
	var loop := _make(0.5, func(t: float) -> float:
		var v := 0.0
		for h in 6:
			v += sin(TAU * 40.0 * (h + 1) * t + h) / (h + 1.5)
		return v * 0.35)
	loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
	loop.loop_end = loop.data.size() / 2
	engine.stream = loop
	engine.volume_db = -60
	add_child(engine)

	# Kleiner Autolautsprecher: ohne Bass und Höhen, leicht übersteuert.
	var bus := AudioServer.bus_count
	AudioServer.add_bus(bus)
	AudioServer.set_bus_name(bus, "Radio")
	var high := AudioEffectHighPassFilter.new()
	high.cutoff_hz = 450
	var low := AudioEffectLowPassFilter.new()
	low.cutoff_hz = 2900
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
	for file in ResourceLoader.list_directory("res://radio"):
		if file.get_extension() in ["ogg", "mp3", "wav"]:
			_songs.append({"name": file.get_basename(), "stream": load("res://radio/" + file)})
	if _songs.is_empty():
		_songs.append({"name": "Testmelodie", "stream": _melody()})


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


static func play(sound: String, db := 0.0, pitch := 1.0) -> void:
	if _me == null:
		return
	if on_play.is_valid():
		on_play.call(sound, db, pitch)
	var p := AudioStreamPlayer.new()
	p.stream = _me._sounds[sound]
	p.volume_db = db - 6.0
	p.pitch_scale = pitch
	_me.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()


func set_engine(running: bool, rpm: float) -> void:
	if running and not engine.playing:
		engine.play()
	engine.volume_db = lerpf(engine.volume_db, (-22.0 + rpm * 7.0) if running else -60.0, 0.1)
	engine.pitch_scale = 0.7 + rpm * 1.6


func toggle_radio() -> void:
	radio_on = not radio_on
	play("click")
	if radio_on:
		_start_song()
	else:
		radio.stop()


func set_radio_volume(v: float) -> void:
	radio_volume = clampf(v, 0.0, 1.0)
	radio.volume_db = linear_to_db(maxf(radio_volume * radio_volume, 0.0001))


func next_song() -> void:
	_song = (_song + 1) % _songs.size()
	if radio_on:
		_start_song()


func _start_song() -> void:
	radio.stream = _songs[_song]["stream"]
	station_name = _songs[_song]["name"]
	set_radio_volume(radio_volume)
	radio.play()
