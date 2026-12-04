extends SceneTree
func _init():
	for f in ["flight","hud","station","interior","mapscreen","devmenu","game","main","title","cutscene","options","hof","models","snd"]:
		var s = load("res://scripts/%s.gd" % f)
	quit()
