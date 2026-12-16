extends Node
## Does P keep the palette, docked or not? Starts the piece from a prefs file
## it writes, presses P undocked and then docked, and reads the file back
## after each: the palette must follow P, and docked, nothing else in the
## file may change. It writes prefs.cfg, so it refuses to run unless
## XDG_DATA_HOME points somewhere of its own (never the user's real prefs):
##   XDG_DATA_HOME=<scratch> Godot --headless --path game res://tools/prefs_probe.tscn

const PREFS := "user://prefs.cfg"

var _failed := 0


func _check(what: String, ok: bool) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failed += 1


func _press(main: Node, key: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.pressed = true
	main._unhandled_key_input(ev)


func _read() -> ConfigFile:
	var cfg := ConfigFile.new()
	cfg.load(PREFS)
	return cfg


func _ready() -> void:
	var data := OS.get_environment("XDG_DATA_HOME")
	var home := OS.get_environment("HOME")
	if data == "" or data == home.path_join(".local/share"):
		push_error("prefs_probe: set XDG_DATA_HOME to a scratch folder; it writes prefs.cfg")
		get_tree().quit(2)
		return
	print("prefs_probe: user:// is %s" % ProjectSettings.globalize_path("user://"))
	var names := Palette.THEMES.keys()
	var start: String = names[0]
	var seed := ConfigFile.new()
	seed.set_value("look", "palette", start)
	seed.set_value("look", "minimal", true)
	seed.set_value("look", "desktop", false)
	seed.set_value("look", "backing", 2)
	seed.set_value("window", "position", Vector2i(123, 45))
	seed.save(PREFS)

	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	_check("loads the saved palette %s" % start, Palette.theme_name == start)

	_press(main, KEY_P)
	var undocked := _read()
	var second: String = names[1 % names.size()]
	_check("undocked P saves the next palette (%s)" % second,
		undocked.get_value("look", "palette", "") == second)

	var before := _read()
	main.set_docked(true, Rect2i(40, 40, 200, 200), "prefs_probe")
	await get_tree().process_frame
	_press(main, KEY_P)
	var third: String = names[2 % names.size()]
	var docked := _read()
	_check("docked P saves the next palette (%s)" % third,
		docked.get_value("look", "palette", "") == third)
	for key in [["look", "minimal"], ["look", "desktop"], ["look", "backing"], ["window", "position"]]:
		_check("docked P leaves %s/%s as it was (%s)" % [key[0], key[1], str(before.get_value(key[0], key[1]))],
			docked.get_value(key[0], key[1]) == before.get_value(key[0], key[1]))
	_press(main, KEY_M)  # the dock owns the modes: M does nothing docked
	_check("docked, the modes stay unsaved", _read().get_value("look", "minimal") == before.get_value("look", "minimal"))

	main.set_docked(false, Rect2i(), "prefs_probe")
	await get_tree().process_frame
	_check("undocked again, the palette is still %s" % third,
		_read().get_value("look", "palette", "") == third and Palette.theme_name == third)

	print("prefs_probe: %s (%d failed)" % ["green" if _failed == 0 else "RED", _failed])
	get_tree().quit(0 if _failed == 0 else 1)
