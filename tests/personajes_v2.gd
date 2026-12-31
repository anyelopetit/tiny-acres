extends SceneTree
# Los personajes V2 en la finca real, a 2x y con el zoom inicial, y en el vestuario. Guarda build/v2-*.png.

const Avatar=preload("res://avatar.gd")

func _initialize():
	run.call_deferred()

func shot(id:String):
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png("res://build/v2-"+id+".png")==OK)

func run():
	DirAccess.make_dir_recursive_absolute("res://build")
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://test_v2_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	var view=main.get_child(-1)
	assert(view.actor.look.size()==12)
	await shot("finca-inicio")
	var others:=[[[0,3,5,2,0,0,4,0,0,2,0,0],Vector2(-60,60),1,"wave",0.5],[[4,2,3,4,3,0,7,3,2,0,2,0],Vector2(70,75),0,"chop",0.4],
		[[2,2,1,3,0,1,6,0,2,2,0,2],Vector2(-130,20),7,"water",0.5],[[0,1,2,0,0,2,1,2,0,0,0,0],Vector2(20,110),3,"walk",0.3]]
	for o in others:
		var body:=Avatar.new()
		body.look=o[0]
		view.props.add_child(body)
		body.position=view.actor.position+o[1]
		body.pose(o[3],o[2],o[4])
	view.hud.hide()
	view.zoom_by(2.0/view.zoom)
	view.center()
	await shot("finca-2x")
	print("PASS: personajes V2 en la finca")
	quit()
