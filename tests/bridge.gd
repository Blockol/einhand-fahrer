extends Node
## Nur in Testversionen: führt Befehle aus der Browserkonsole aus (window.cmds).
var game: Node
var jumps := preload("res://tests/jumps.gd").new()


func ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(a)
	return out


var _each: Expression


func _process(_d: float) -> void:
	# window.each läuft in jedem Bild, für Messreihen.
	if _each:
		_each.execute([Track, self, JavaScriptBridge], game)
	var each: Variant = JavaScriptBridge.eval("window.each?[window.each,window.each=''][0]:''", true)
	if each != null and str(each) != "":
		_each = Expression.new()
		if _each.parse(str(each), ["Track", "T", "JavaScriptBridge"]) != OK:
			print("ERROR each ", _each.get_error_text())
			_each = null
	var cmd: Variant = JavaScriptBridge.eval("(window.cmds&&window.cmds.length)?window.cmds.shift():''", true)
	if cmd == null or str(cmd) == "":
		return
	var e := Expression.new()
	if e.parse(str(cmd), ["Track", "T", "JavaScriptBridge"]) != OK:
		print("PARSE ", e.get_error_text(), " in ", cmd)
		return
	print("RES ", cmd, " -> ", e.execute([Track, self, JavaScriptBridge], game))
