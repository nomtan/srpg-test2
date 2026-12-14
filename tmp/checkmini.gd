extends SceneTree
func _initialize():
	go.call_deferred()
func go():
	var a=load("res://samples/JRPGCharacterEdit2.tscn").instantiate()
	root.add_child(a)
	for m in a.models: print(m.get_aabb())
	a._change("inner",Color("ff32ca"))
	a._change("lash",1.)
	a._change("arms",.82)
	for i in range(6):
		a.zoom=[1.15,2.8,2.8,1.15,1.15,1.15][i]
		a._layout()
		if i==2: a._change("blink",1.)
		if i==3:
			a._change("blink",0.)
			a._change("arms",1.15)
			a.pivot.rotation.y=1.57
		if i==4:
			a._change("pace",3.)
			a._change("phase",1.57)
		if i==5:
			a._change("female",1)
			a.pivot.rotation.y=0.
			a._change("phase",0.)
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tmp/m%d.png"%i)
	quit()
