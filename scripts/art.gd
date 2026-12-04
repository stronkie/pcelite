extends Node
## Loads every picture of the game.  First looks in the folder 'art' next to
## the .exe (so Mark can drop in upgraded pictures with the same names and
## folders, no new build needed), then in the game's own built-in copy.

var cache = {}
var ext_dir = ""

func _ready() -> void:
	ext_dir = OS.get_executable_path().get_base_dir().path_join("art")
	if not OS.has_feature("template"):
		var rp = ProjectSettings.globalize_path("res://")
		if rp != "" and rp != "res://" and DirAccess.dir_exists_absolute(rp.path_join("scripts")):
			ext_dir = rp.path_join("art_override")

## path like "planets/earth.jpg" (the extension may be .jpg or .png; both are tried)
func tex(path: String) -> Texture2D:
	if cache.has(path):
		return cache[path]
	var t: Texture2D = null
	var base = path.get_basename()
	for e in [path.get_extension(), "png", "jpg", "jpeg", "webp"]:
		var p = ext_dir.path_join(base + "." + str(e))
		if FileAccess.file_exists(p):
			var img = Image.load_from_file(p)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				t = ImageTexture.create_from_image(img)
				break
	if t == null:
		for e in [path.get_extension(), "png", "jpg"]:
			var r: String = "res://art/" + base + "." + str(e)
			if ResourceLoader.exists(r):
				t = load(r)
				break
	cache[path] = t
	return t

func has(path: String) -> bool:
	return tex(path) != null

func clear() -> void:
	cache.clear()
