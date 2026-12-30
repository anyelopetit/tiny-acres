extends SceneTree
## Lo que guía al jugador: objetivos que llevan a su sitio, contadores, recursos y celebración de nivel.
const Goals=preload("res://ui/goals.gd")
var view
var main

func _initialize():
	run.call_deferred()

func shot(id:String):
	for i in 2: await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/guide-"+id+".png")

func calm():
	for modal in [view.shop,view.journal,view.workshop,view.social,view.levelup,view.panel]: modal.hide()
	view.signs.clear_mark()

func plant(amount:int,crop:String):
	var s:Dictionary=view.game.s
	s.plots.clear()
	for i in amount:
		var c:=Vector2i(24+i%10,34+i/10)
		s.plots[view.Game.key(c)]={"crop":crop if i%7 else "wheat","watered_at":[s.time,s.time-600,-1,s.time-999999][(i/3)%4]}
	view.refresh()

func run():
	for pair in [[45,"45 s"],[61,"2 min"],[720,"12 min"],[3600,"1 h"],[12000,"3 h 20"]]:
		assert(Goals.brief(pair[0])==pair[1],Goals.brief(pair[0]))
	main=load("res://main.tscn").instantiate()
	main.disk=preload("res://store.gd").new("user://guide_%d_"%Time.get_ticks_usec())
	root.add_child(main)
	await process_frame
	main.new_campaign()
	await process_frame
	view=main.get_child(-1)
	main.state.reduced=true
	var s:Dictionary=view.game.s
	# Todos los objetivos de todos los niveles abren una pantalla o señalan una casilla.
	for level in view.Cat.MAX_LEVEL+1:
		s.level=level
		for g in view.game.mission().goals:
			calm()
			Goals.go(view,g.id,g.need)
			assert(view.busy() or view.panel.visible or view.signs.mark.x>=0,"%d %s"%[level,g.id])
		for id in Goals.unlocks(level):
			calm()
			Goals.open(view,id)
			assert(view.busy() or view.panel.visible,id)
	calm()
	Goals.go(view,"axe",2)
	assert(view.workshop.tab==2 and view.workshop.selected==0)
	calm()
	# Cada novedad aparece en un solo nivel, salvo la casa, que tiene una etapa en cada uno.
	var seen:={}
	for level in range(1,view.Cat.MAX_LEVEL+1):
		for id in Goals.unlocks(level):
			assert(id=="house" or not seen.has(id),id)
			seen[id]=true
	s.level=1
	Goals.go(view,"clear_tree",2)
	assert(view.game.obstacle_at(view.signs.mark)=="tree")
	await shot("ir")
	calm()
	# Para sembrar señala una casilla que de verdad se puede labrar.
	s.plots={}
	s.seeds={"carrot":3}
	Goals.go(view,"harvest_carrot",5)
	var trial=view.Game.from_state(s)
	assert(trial.apply({"op":"till","x":view.signs.mark.x,"y":view.signs.mark.y},s.time).ok)
	calm()
	# Con todo labrado, primero hay que quitar maleza.
	for x in range(29,34):
		for y in range(29,34): s.plots["%d,%d"%[x,y]]={"crop":"radish","watered_at":-1}
	s.level=15
	Goals.go(view,"harvest_carrot",5)
	assert(view.game.obstacle_at(view.signs.mark)=="weed")
	calm()
	# Contadores.
	s.level=10
	for amount in [5,40,80]:
		plant(amount,"corn")
		await shot("cultivos-%d"%amount)
		var boxes:Array=view.signs.boxes
		if DisplayServer.get_name()!="headless": assert(not boxes.is_empty())
		for i in boxes.size():
			for j in i: assert(not boxes[i].intersects(boxes[j]))
	view.zoom_by(0.1)
	await shot("lejos")
	assert(view.signs.boxes.all(func(b): return b.size==Vector2(34,34)))
	view.zoom_by(1.7)
	# Textos de recursos.
	s.energy=view.game.energy_max()-2
	s.energy_at=s.time-60
	assert("Completa en 5 min" in Goals.resource(view.game,1))
	assert(view.problem("no_energy")=="Sin energía · +1 en 2 min")
	view.explain(1)
	assert(view.info.text.begins_with("Energía"))
	# Ayuda según la finca.
	s.plots={"30,33":{"crop":"radish","watered_at":-1}}
	assert("regarlos" in Goals.hint(view))
	s.water=0
	assert("Sin agua" in Goals.hint(view))
	s.plots["30,33"].watered_at=0
	assert("cosecharlos" in Goals.hint(view))
	s.plots={}
	s.seeds={}
	assert("Mercado" in Goals.hint(view))
	# Una celebración por nivel, sin tocar el premio.
	for level in [1,2,5]:
		s=view.game.s
		s.level=level
		s.claimed=false
		s.since={}
		s.xp=view.Cat.XP_TO_LEAVE[level]
		s.house=5
		for g in view.Cat.MISSIONS[level].goals:
			if g[0] in ["axe","pick"]: s[g[0]]=g[1]
			else: s.stats[g[0]]=g[1]
		s.stats.orders=9
		s.orders_at_5=0
		while s.sectors.size()<7: s.sectors.append("%d,1"%s.sectors.size())
		view.show_page("Misiones")
		assert(view.game.mission().can_claim,str(level))
		await shot("misiones-%d"%level)
		var op:={"op":"claim"}
		assert(view.send(op))
		assert(view.levelup.visible and not view.journal.visible and not view.hud.visible)
		await shot("nivel-%d"%(level+1))
		var coins:int=view.game.s.coins
		view.levelup.hide()
		assert(view.send(op) and not view.levelup.visible and view.game.s.coins==coins)
		assert(main.campaign_save.read().state.level==level+1)
	# También celebra si se sube al entregar un pedido.
	s=view.game.s
	s.claimed=true
	s.xp=view.Cat.XP_TO_LEAVE[s.level]-1
	for id in s.orders[0].goods: s.items[id]=s.orders[0].goods[id]
	var level_before:int=s.level
	view.show_page("Pedidos")
	view.workshop.execute({"op":"deliver_order","index":0})
	assert(view.game.s.level==level_before+1 and view.levelup.visible and not view.workshop.visible)
	view.levelup.hide()
	assert(view.hud.visible)
	view.show_page("Misiones")
	await shot("misiones")
	print("PASS: objetivos, contadores, recursos, ayuda y celebración de nivel")
	quit()
