extends SceneTree
func _initialize():
	run.call_deferred()
func run():
	var a=load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(a)
	a.zoom=2.8
	a._layout()
	for v in [0.,1.]:
		a._change("wrinkle",v)
		await process_frame
		await RenderingServer.frame_post_draw
		var im=root.get_texture().get_image()
		im.resize(800,450)
		im.save_png("res://tmp/wcheck%d.png"%int(v))
	quit()
