extends SceneTree

func _initialize():
	run.call_deferred()

func touch(id:int,pos:Vector2,down:bool):
	var e:=InputEventScreenTouch.new()
	e.index=id
	e.position=pos
	e.pressed=down
	root.push_input(e,true)

func drag(id:int,pos:Vector2):
	var e:=InputEventScreenDrag.new()
	e.index=id
	e.position=pos
	root.push_input(e,true)

func run():
	var main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://map_%s_"%Time.get_ticks_usec())
	root.add_child(main)
	main.start()
	await process_frame
	var v=main.get_child(-1)
	var w=v.world
	assert(w.tiles.size()==4096)
	assert(w.Art.PRODUCTION.get_size()==Vector2(192,64))
	assert(w.Art.BUILDINGS.get_size()==Vector2(800,320))
	for id in range(12):
		assert(w.Art.badge(id).get_image().get_used_rect().has_area())
	for pair in [[6,2],[7,3],[8,4]]:
		assert(w.phase(2,0,1,pair[0],pair[1])==0)
		assert(w.phase(0,0,1,pair[0],pair[1])==-1)
		assert(w.phase(0,2,1,pair[0],pair[1])==pair[0])
		assert(w.phase(0,2,2,pair[0],pair[1])==pair[1])
	for i in range(4096):
		assert(w.index(w.cell(w.iso(w.point(i))))==i)
	for c in w.STARTERS:
		assert(not w.COOP.has_point(c))
	var unique:={}
	for bed in v.BED:
		var location=w.cell(bed)
		assert(not unique.has(location) and not w.COOP.has_point(location))
		assert(not Rect2i(28,27,7,6).has_point(location))
		assert(not w.STARTERS.has(location) and not w.Rules.MILL.has_point(location))
		unique[location]=true
	assert(unique.size()==80)
	var fence:=Vector2i(30,33)
	var key:=str(w.index(fence))
	main.state.farm.placed[key]=0
	w.refresh()
	assert(w.route(Vector2i(29,33)) and not fence in w.path)
	main.state.farm.placed.erase(key)
	w.refresh()
	assert(w.route(Vector2i(29,33)) and fence in w.path)
	assert(w.route(Vector2i(31,29)))
	for q in w.path:
		assert(not w.grid.is_point_solid(q))
		assert(q.x!=31 or q.y>32 or q.y<30)
	assert(not w.route(Vector2i(2,2)))
	for tick in range(180):
		w.walk(0.05)
	assert(w.player==Vector2i(31,29))
	var p:Vector2=v.world.to_global(v.BED[0])
	var water:int=main.state.farm.water
	touch(1,p,true)
	drag(1,p-Vector2(100,0))
	touch(1,p-Vector2(100,0),false)
	assert(w.focus.x>90 and main.state.farm.water==water)
	v.recenter()
	var a:=Vector2(360,260)
	var b:=Vector2(560,260)
	var before:Vector2=w.to_local((a+b)/2)
	touch(1,a,true)
	touch(2,b,true)
	drag(2,b+Vector2(100,0))
	touch(2,b,false)
	touch(1,a,false)
	assert(is_equal_approx(w.zoom,1.5))
	assert(w.to_local(Vector2(510,260)).distance_to(before)<0.01)
	assert(main.state.farm.water==water)
	w.zoom_at(v.center,0.01)
	assert(w.zoom==0.5)
	w.focus=w.iso(Vector2i(56,26))
	w.align()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/qa-assets/rio.png")
	var original=w.tiles.duplicate()
	v.leave()
	await process_frame
	main.summary()
	await process_frame
	assert(main.get_child(-1).world.tiles==original)
	print("PASS: 4096 isometric tiles, path, drag, pinch, limits and seed reload")
	quit()
