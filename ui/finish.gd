extends RefCounted

# Reflejos escalonados y veta dibujados en una sola capa, sin texturas por botón.
static func bevel(b:Button):
	var gloss:=Control.new()
	gloss.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_child(gloss)
	gloss.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gloss.draw.connect(func():
		var w:=gloss.size.x
		var h:=gloss.size.y
		if w<28 or h<28: return
		var light:=Color("fff2a777")
		gloss.draw_rect(Rect2(11,3,w-22,3),light)
		gloss.draw_rect(Rect2(7,6,9,3),light)
		gloss.draw_rect(Rect2(5,9,4,6),light)
		gloss.draw_rect(Rect2(4,13,2,h-25),Color("ffd58350"))
		gloss.draw_rect(Rect2(10,h-10,w-20,5),Color("5c210c55"))
		gloss.draw_rect(Rect2(w-8,12,4,h-24),Color("5c210c37"))
	)
	b.button_down.connect(func(): gloss.position.y=2)
	b.button_up.connect(func(): gloss.position.y=0)

static func grain(node:Control):
	node.draw.connect(func():
		var w:=int(node.size.x)
		for y in range(11,int(node.size.y)-8,16):
			for x in range(14+(y*7)%23,w-38,67):
				var span:=14+(x+y)%18
				node.draw_rect(Rect2(x,y,span,2),Color("74300959"))
				node.draw_rect(Rect2(x+span,y-2,8,2),Color("74300959"))
				node.draw_rect(Rect2(x+4,y+2,span-3,2),Color("ffdb754b"))
	)

static func pulse(node:Control):
	if node.has_meta("pulse"):
		var old:Tween=node.get_meta("pulse")
		if old.is_valid(): old.kill()
	node.pivot_offset=node.size/2
	var t:=node.create_tween()
	node.set_meta("pulse",t)
	t.tween_property(node,"scale",Vector2.ONE*1.12,0.09)
	t.tween_property(node,"scale",Vector2.ONE,0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func sparkle(parent:Control):
	for i in 6:
		var star:=Node2D.new()
		parent.add_child(star)
		star.position=Vector2(parent.size.x if i%2 else 0,24)
		star.draw.connect(func():
			star.draw_rect(Rect2(-3,-3,6,6),Color("ffb52f"))
			star.draw_rect(Rect2(-1,-7,2,14),Color("fff2a4"))
			star.draw_rect(Rect2(-7,-1,14,2),Color("fff2a4"))
			star.draw_rect(Rect2(-2,-2,4,4),Color.WHITE)
		)
		var direction:=Vector2(1 if i%2 else -1,i/2-1).normalized()
		var t:=star.create_tween().set_parallel()
		t.tween_property(star,"position",star.position+direction*39,0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_property(star,"modulate:a",0.0,0.32).set_delay(0.28)
		t.chain().tween_callback(star.queue_free)
