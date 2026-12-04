extends SceneTree
func _init() -> void:
	var d := DirAccess.open("res://scripts")
	for f in d.get_files():
		if f.ends_with(".gd"):
			var s = load("res://scripts/" + f)
			print("checked ", f, " ok=", s != null and s.can_instantiate())
	quit()
