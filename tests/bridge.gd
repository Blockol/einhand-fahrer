extends Node
## Nur in Testversionen: führt Befehle aus der Browserkonsole aus (window.cmds).
var game: Node
var jumps := preload("res://tests/jumps.gd").new()


func ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(a)
	return out


func _process(_d: float) -> void:
	var cmd: Variant = JavaScriptBridge.eval("(window.cmds&&window.cmds.length)?window.cmds.shift():''", true)
	if cmd == null or str(cmd) == "":
		return
	var e := Expression.new()
	if e.parse(str(cmd), ["Track", "T"]) != OK:
		print("PARSE ", e.get_error_text())
		return
	print("RES ", cmd, " -> ", e.execute([Track, self], game))
