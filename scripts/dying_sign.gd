class_name DyingSign
extends Node3D
## Leuchtschrift mit Wackelkontakt: Einzelne Buchstaben flackern, einer ist fast tot.

var _letters: Array[Label3D] = []
var _t := randf() * 20.0


static func make(text: String, at: Vector3, size: float) -> DyingSign:
	var me := DyingSign.new()
	me.position = at
	var font := UI.font()
	var lines := text.split("\n")
	var high := font.get_height(90) * size
	for row in lines.size():
		var wide := font.get_string_size(lines[row], HORIZONTAL_ALIGNMENT_LEFT, -1, 90).x * size
		for n in lines[row].length():
			var c := lines[row][n]
			if c == " ":
				continue
			var from := font.get_string_size(lines[row].left(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 90).x * size
			var till := font.get_string_size(lines[row].left(n + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 90).x * size
			var l := Label3D.new()
			l.text = c
			l.font = font
			l.font_size = 90
			l.pixel_size = size
			l.position = Vector3((from + till - wide) * 0.5, ((lines.size() - 1) * 0.5 - row) * high, 0)
			me.add_child(l)
			me._letters.append(l)
	return me


func _process(delta: float) -> void:
	_t += delta
	# Ab und zu setzt das ganze Schild kurz aus.
	var out := fmod(_t, 7.3) < 0.9 and sin(_t * 61.0) > 0.1
	for n in _letters.size():
		var on := 1.0
		var beat := sin(_t * (2.1 + n * 0.37) + n * 5.1)
		if n % 5 == 3:
			on = 0.12 + (0.9 if beat > 0.55 and sin(_t * 47.0 + n) > -0.2 else 0.0)
		elif beat > 0.82 and sin(_t * 38.0 + n * 3.0) > 0.0:
			on = 0.25
		if out:
			on *= 0.15
		_letters[n].modulate = Color(on, on * 0.98, on * 0.93)
