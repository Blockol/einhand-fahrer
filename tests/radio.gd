extends SceneTree
## Prüft: jeder Song einmal, bevor gemischt wird, und nie derselbe direkt hintereinander.


func _initialize() -> void:
	var x := Sfx.new()
	root.add_child(x)
	await process_frame
	var n: int = x._songs.size()
	var bad := 0
	var last := -1
	for round_no in 200:
		var seen := {}
		for i in n:
			var p := x.pick_song()
			bad += 1 if (p == last and n > 1) or seen.has(p) else 0
			seen[p] = true
			last = p
	print("RADIO songs=%d fehler=%d kassette=%.2fs %s" % [n, bad, x.tape.stream.get_length(), x._songs.map(func(s: Dictionary) -> String: return "%s %.0fs" % [s["name"], s["stream"].get_length()])])
	quit()
