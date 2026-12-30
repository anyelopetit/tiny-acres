extends "res://ui/kit.gd"

const Game=preload("res://core/game.gd")
const Cat=Game.Cat
const Goals=preload("res://ui/goals.gd")
const Props=preload("res://props.gd")
var farm
var page:String
var tab:int
var selected:int
var notice:String
var footprint:=Rect2i()
var valid:=false
var countdown:Label
var waiting:Label
var bar:Panel
var state:String

func _draw():
	if not sees_map() or not visible: return
	if page!="Colocar":
		var edge:=farm.board.get_transform()*Props.outline(footprint) as PackedVector2Array
		edge.append(edge[0])
		draw_polyline(edge,Color("542d1b"),6)
		draw_polyline(edge,Color("fff0a0"),3)
		return
	var color:=Color("85ff65") if valid else Color("ff6047")
	for x in range(footprint.position.x,footprint.end.x):
		for y in range(footprint.position.y,footprint.end.y):
			var center:=Game.Map.to_screen(Vector2i(x,y))
			var points:=PackedVector2Array()
			for offset in [Vector2.UP*16,Vector2.RIGHT*32,Vector2.DOWN*16,Vector2.LEFT*32,Vector2.UP*16]:
				points.append(farm.board.get_transform()*(center+offset))
			draw_colored_polygon(points.slice(0,4),Color(color,0.45))
			draw_polyline(points,color,2)
	var b:={"kind":placing(),"rot":farm.placement.rot,"x":farm.target.x,"y":farm.target.y}
	draw_set_transform_matrix(farm.board.get_transform()*Transform2D(0,Props.middle(footprint)))
	Props.stamp(self,b,fence_links())
	draw_set_transform_matrix(Transform2D.IDENTITY)

## Fichas que dejan ver y tocar la finca.
func sees_map()->bool:
	return page in ["Colocar","Edificio","Terreno"]

func placing()->String:
	var op:Dictionary=farm.placement
	return op.item if op.op=="build" else farm.game.s.placed[op.uid].kind

func fence_links()->int:
	return Props.links(farm.game,farm.target,farm.placement.get("uid","")) if placing()=="fence" else 0

func update_time():
	if is_instance_valid(waiting):
		var left:int=farm.game.order_wait(selected)
		if left==0:
			render()
			return
		waiting.text="Nuevo pedido en %d:%02d"%[left/60,left%60]
	if visible and page=="Edificio":
		show_batch()
		return
	if not visible or not is_instance_valid(countdown): return
	var work:Dictionary=farm.game.s.work
	if work.is_empty():
		render()
		return
	var seconds:int=maxi(0,work.ready_at-farm.game.s.time)
	countdown.text="Obra · %d:%02d"%[seconds/60,seconds%60]


func open(view,title:String):
	var again:bool=visible and page==title and title=="Colocar"
	farm=view
	page=title
	tab=0
	selected=0
	notice=""
	render()
	if not again: present(view.host.state.reduced)

func render():
	clear()
	countdown=null
	waiting=null
	queue_redraw()
	bar=null
	mouse_filter=MOUSE_FILTER_IGNORE if sees_map() else MOUSE_FILTER_STOP
	stage.mouse_filter=mouse_filter
	get_child(0).visible=not sees_map()
	match page:
		"Edificio": building()
		"Terreno": land()
		"Perfil": profile()
		"Acciones": actions()
		"Pedidos": orders()
		"Colocar": placement()
		"Ampliar": confirm_house()
		_: plans()

func choose(index:int):
	selected=index
	notice=""
	render()

func category(index:int):
	tab=index
	choose(0)

func execute(op:Dictionary):
	var spot:Dictionary=farm.placement.duplicate()
	if farm.send(op):
		if page=="Colocar" and op.op=="build" and Cat.BUILDINGS[op.item].get("decor",false):
			keep_placing(spot)
			return
		if page=="Edificio" and op.op!="store":
			render()
			return
		if page!="Pedidos":
			hide()
			return
		notice="Pedido cambiado" if op.op=="swap_order" else "¡Entrega completada!"
	elif farm.frozen:
		hide()
		return
	else:
		notice=farm.info.text
	render()

func thumbnail(id:String,r:Rect2):
	Goals.thumbnail(self,id,r,mini(farm.game.s.house+1,Cat.HOUSE.size()-1))

func listed(index:int)->Array:
	if index==2: return Cat.TOOLS.keys()
	var ids:Array=["house"] if index==0 else []
	for key in Cat.BUILDINGS:
		if Cat.BUILDINGS[key].get("decor",false)==(index==1): ids.append(key)
	return ids

## Abre la pestaña donde está esa pieza.
func find(id:String):
	for i in 3:
		if listed(i).has(id):
			tab=i
			choose(listed(i).find(id))

func plans():
	var s:Dictionary=farm.game.s
	wood(Rect2(60,80,840,398))
	panel(Rect2(80,115,453,339),"26536a","153642")
	for x in range(99,529,29): panel(Rect2(x,124,1,320),"37667b",Ink,0,0)
	for y in range(131,450,29): panel(Rect2(90,y,430,1),"37667b",Ink,0,0)
	panel(Rect2(545,115,333,339),Paper)
	header("Construcción",s.coins)
	var tabs:=["Finca","Jardín","Taller"]
	for i in 3:
		button(tabs[i],Rect2(93+i*144,129,137,49),category.bind(i),Green if i==tab else Paper)
	var ids:=listed(tab)
	for i in ids.size():
		var r:=Rect2(99+i%3*140,193+i/3*124,130,113)
		button("",r,choose.bind(i),"ffdb84" if selected==i else Paper)
		thumbnail(ids[i],Rect2(r.position+Vector2(26,2),Vector2(78,75)))
		label("Casa" if ids[i]=="house" else farm.Names[ids[i]],Rect2(r.position+Vector2(0,74),Vector2(130,31)),20)
	var id:String=ids[selected]
	var stage_id:=mini(s.house+1,Cat.HOUSE.size()-1)
	var data:Dictionary=Cat.HOUSE[stage_id] if id=="house" else (Cat.TOOLS[id] if tab==2 else Cat.BUILDINGS[id])
	var stored:int=s.stored.get(id,0)
	label("Casa C%d"%stage_id if id=="house" else farm.Names[id],Rect2(554,124,312,39),28)
	thumbnail(id,Rect2(559,162,100,99))
	if id!="fountain" and not farm.host.state.reduced: Finish.pulse(stage.get_child(-1))
	var req:="Nivel %d"%data.level
	if data.has("house"): req+=" · C%d"%data.house
	label(req,Rect2(655,173,208,31),21)
	var detail:="Herramienta"
	if data.has("size"): detail="%d × %d casillas"%[data.size.x,data.size.y]
	label(detail,Rect2(655,209,208,30),20)
	var col:=0
	for k in ["coins","wood","stone"]:
		if not data.get(k,0): continue
		var x:=557+col*105
		var have:int=s.coins if k=="coins" else farm.game.item(k)
		if k=="coins": picture(Art.sprite(0,true),Rect2(x+31,263,36,36))
		else: icon(k,Rect2(x+31,263,36,36))
		label(str(data[k]) if k=="coins" else "%d/%d"%[have,data[k]],Rect2(x,300,98,28),20,Ink if have>=data[k] else "ac3420")
		col+=1
	var caption:="Colocar"
	var action:Callable=start_build.bind(id)
	var hint:="%d:%02d min"%[data.time/60,data.time%60] if data.get("time",0)>0 else "Guardados · %d"%stored
	var enabled:bool=s.level>=data.level and s.house>=data.get("house",0)
	if tab==2:
		caption="Mejorar" if s[data.tool]<data.to else "Mejorada"
		enabled=enabled and s[data.tool]<data.to
		action=execute.bind({"op":"tool","item":id})
		hint="Banco de trabajo"
	elif id=="house":
		caption="Ampliar" if s.house<stage_id else "Nivel máximo"
		enabled=enabled and s.house<stage_id
		action=farm.show_page.bind("Ampliar")
	elif stored>0: caption="Usar guardado"
	if not s.work.is_empty(): hint="Obra en curso"
	label(notice if notice!="" else hint,Rect2(548,334,327,34),20)
	if not s.work.is_empty() and notice=="":
		countdown=stage.get_child(-1)
		update_time()
	button(caption,Rect2(574,380,274,56),action,Green,enabled)

func start_build(id:String):
	hide()
	farm.start_placing({"op":"build","item":id,"rot":0},farm.Map.from_screen(farm.focus))

func confirm_house():
	wood(Rect2(169,90,622,348))
	panel(Rect2(186,121,588,298),Paper)
	header("Ampliar",farm.game.s.coins)
	thumbnail("house",Rect2(375,132,210,145))
	label("Recuperarás semillas y adornos del área.",Rect2(192,278,576,40),23)
	button("Volver",Rect2(223,338,192,56),farm.show_page.bind("Construir"),Paper)
	button("Confirmar",Rect2(490,338,245,56),execute.bind({"op":"upgrade_house","confirm":true}))
	label(notice,Rect2(192,394,576,25),18)

## Ficha sobre la finca. Devuelve el lado izquierdo libre para el texto.
func card(id:String,title:String,detail:String):
	wood(Rect2(81,379,798,146))
	stage.get_child(0).mouse_filter=MOUSE_FILTER_STOP
	panel(Rect2(103,396,96,103),Paper)
	portrait(id,Rect2(108,401,86,93))
	var name_label:Label=label(title,Rect2(211,390,190,42),26,Paper)
	name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	var text:Label=label(detail,Rect2(405,390,390,42),20,"ffdb99")
	text.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
	return text

## Dibujo recortado a su tamaño, para que llene el marco.
func portrait(id:String,r:Rect2):
	var tex:=AtlasTexture.new()
	var model:=Props.MODELS.find(id)
	if model>=0:
		var size:=Vector2(farm.V.WIDTHS[model+6]+4,farm.V.HEIGHTS[model+6]+2)
		tex.atlas=farm.Houses
		tex.region=Rect2(farm.V.region(model+6,224,5).position+Vector2(farm.V.BASE)-Vector2(size.x/2,size.y-2),size)
	elif id=="":
		tex.atlas=Props.Terrain.WILD
		tex.region=Rect2(8,16,80,76)
	else:
		thumbnail(id,r)
		return
	tex.filter_clip=true
	picture(tex,r)

func actions_row(entries:Array):
	var width:float=(651-(entries.size()-1)*10)/entries.size()
	for i in entries.size():
		var e:Array=entries[i]
		button(e[0],Rect2(211+i*(width+10),441,width,55),e[1],e[2],e[3] if e.size()>3 else true,22)

func price(id:String)->String:
	var stored:int=farm.game.s.stored.get(id,0)
	return "%d en el baúl"%stored if stored>0 else "%d oro"%Cat.BUILDINGS[id].coins

func placement():
	var op:Dictionary=farm.placement
	var id:=placing()
	var info:Dictionary=Cat.BUILDINGS[id]
	var preview=Game.from_state(farm.game.s)
	var reason:String=preview.apply(op,farm.game.s.time).error
	footprint=Game.rect_of({"kind":id,"rot":op.rot,"x":farm.target.x,"y":farm.target.y})
	valid=reason==""
	var hint:="Toca otra casilla o confirma"
	if id=="fence" and fence_links()>0: hint="Se une con "+fences(fence_links())
	card(id,farm.Names[id],notice if notice!="" else (farm.problem(reason) if reason!="" else hint))
	var entries:=[["Terminar",stop_placing,"b2472b"]]
	# Los edificios tienen un solo dibujo: girarlos no cambiaría nada a la vista.
	if id=="bench" or (id=="fence" and fence_links()==0): entries.append(["Girar",farm.rotate,Paper])
	entries.append(["Mover aquí" if op.op=="move" else "Poner · "+price(id),execute.bind(op.duplicate()),Green,valid])
	actions_row(entries)

func fences(mask:int)->String:
	var n:=0
	for i in 4: n+=mask>>i&1
	return "1 cerca" if n==1 else "%d cercas"%n

func stop_placing():
	hide()
	farm.mode({})

## Después de un adorno se sigue con otro igual en la casilla libre de al lado.
func keep_placing(op:Dictionary):
	op.erase("id")
	var from:Vector2i=farm.target
	var first:=1 if op.rot%2==1 else 0
	for i in 4:
		var next:Vector2i=from+farm.Map.DIRS[(first+i)%4]*Game.rect_of({"kind":op.item,"rot":op.rot,"x":0,"y":0}).size
		if farm.game.build_error(op.item,next,op.rot)=="":
			farm.start_placing(op,next)
			return
	farm.start_placing(op,from)
	notice="Toca otra casilla libre"
	render()

func building():
	var uid:String=farm.game.placed_at(farm.target)
	if uid=="":
		hide()
		return
	var b:Dictionary=farm.game.s.placed[uid]
	footprint=Game.rect_of(b)
	state=farm.game.batch_state(uid)
	var decor:bool=Cat.BUILDINGS[b.kind].get("decor",false)
	var move:=["Mover",move_building.bind(uid),Paper,not b.has("building")]
	var detail:=""
	var entries:=[move]
	if decor:
		var mask:=Props.links(farm.game,Vector2i(b.x,b.y)) if b.kind=="fence" else 0
		if mask>0: detail="Unida con "+fences(mask)
		elif b.kind in ["fence","bench"]: entries.append(["Girar",turn.bind(uid),Paper])
		entries.append(["Guardar en baúl",execute.bind({"op":"store","uid":uid}),Paper])
		entries.append(["Poner otra · "+price(b.kind),another.bind(b.kind,int(b.rot)),Green])
	elif b.has("building"): detail="En obra"
	elif b.kind=="stand":
		detail="Añade un hueco de pedidos"
		entries.append(["Ver pedidos",farm.show_page.bind("Pedidos"),Green])
	elif Cat.RECIPES.has(b.kind):
		var recipe:Dictionary=Cat.RECIPES[b.kind]
		match state:
			"ready":
				detail="¡Listo! "+farm.goods(recipe.out)
				entries.append(["Recoger",execute.bind({"op":"collect_batch","uid":uid}),Green])
			"idle":
				var enough:=true
				var needs:=PackedStringArray()
				for item in recipe["in"]:
					enough=enough and farm.game.item(item)>=recipe["in"][item]
					needs.append("%s %d/%d"%[farm.Names[item],farm.game.item(item),recipe["in"][item]])
				detail=" · ".join(needs)+" → "+farm.goods(recipe.out)
				entries.append(["Producir · "+clock(recipe.time),execute.bind({"op":"start_batch","uid":uid}),Green,enough])
	countdown=card(b.kind,farm.Names[b.kind],notice if notice!="" else detail)
	actions_row(entries)
	button("×",Rect2(812,388,50,44),hide,"d64429",true,30)
	if state in ["working","building"]:
		panel(Rect2(405,426,390,12),"543019",Ink,5,2)
		bar=panel(Rect2(407,428,2,8),"62a442","62a442",3,0)
		show_batch()

func clock(seconds:int)->String:
	return "%d:%02d:%02d"%[seconds/3600,seconds/60%60,seconds%60] if seconds>=3600 else "%d:%02d"%[seconds/60,seconds%60]

## Tiempo que falta para el lote o la obra. Al terminar, la ficha cambia sola.
func show_batch():
	var uid:String=farm.game.placed_at(farm.target)
	if uid=="" or farm.game.batch_state(uid)!=state:
		render()
		return
	if not is_instance_valid(bar): return
	var b:Dictionary=farm.game.s.placed[uid]
	var total:int=Cat.BUILDINGS[b.kind].time if state=="building" else Cat.RECIPES[b.kind].time
	var left:int=maxi(0,(farm.game.s.work.ready_at if state=="building" else b.batch_at+total)-farm.game.s.time)
	countdown.text=("En obra · faltan " if state=="building" else "Produciendo · faltan ")+clock(left)
	bar.size.x=maxf(2,386.0*(total-left)/total)

func move_building(uid:String):
	var b:Dictionary=farm.game.s.placed[uid]
	hide()
	farm.start_placing({"op":"move","uid":uid,"rot":b.rot},Vector2i(b.x,b.y))

func turn(uid:String):
	var b:Dictionary=farm.game.s.placed[uid]
	farm.target=Vector2i(b.x,b.y)
	execute({"op":"move","uid":uid,"x":b.x,"y":b.y,"rot":posmod(b.rot+1,2)})

func another(kind:String,rot:int):
	hide()
	keep_placing({"op":"build","item":kind,"rot":rot})

func land():
	var sector:=Game.Map.sector_of(farm.target)
	footprint=Rect2i(sector*Game.Map.SECTOR,Vector2i.ONE*Game.Map.SECTOR)
	var reason:String=farm.game.can_buy_sector(sector)
	card("","Terreno",notice if notice!="" else "8 × 8 casillas · Tienes %d oro"%farm.game.s.coins)
	actions_row([["Cerrar",hide,Paper],["Comprar · %d oro"%farm.game.sector_price(),execute.bind({"op":"buy_sector","sx":sector.x,"sy":sector.y}),Green,reason==""]])

func orders():
	var s:Dictionary=farm.game.s
	wood(Rect2(78,81,804,389))
	panel(Rect2(95,114,770,336),"aa602e")
	header("Pedidos",s.coins)
	var count:int=s.orders.size()
	var normal:=selected<count
	var special:=selected==count
	for i in count+2:
		var title:="Pedido %d"%(i+1) if i<count else ("Especial" if i==count else "Cesta")
		var y:=125+i*52
		button(title,Rect2(116,y,224,46),choose.bind(i),"ffdb84" if i==selected else Paper,true,21)
		panel(Rect2(129,y+14,15,15),"cf4424",Ink,8,2)
	panel(Rect2(364,124,477,306),Paper,"723718",9)
	var items:Dictionary=s.orders[selected].goods if normal else (Cat.SPECIAL if special else Cat.BASKET)
	var op:={"op":"deliver_order","index":selected} if normal else {"op":"deliver_special" if special else "deliver_basket"}
	var preview=Game.from_state(s)
	var result:Dictionary=preview.apply(op,s.time)
	var reward:="Cesta final" if not normal and not special else "%d oro  ·  +%d XP"%[Game.order_pay(items),farm.game.order_xp(items) if normal else Cat.ORDER_XP]
	label(reward,Rect2(378,135,450,42),27,"33602e")
	var i:=0
	for id in items:
		var x:=int(602-items.size()*73+i*146)
		var have:int=farm.game.item(id)
		icon(id,Rect2(x+31,179,84,78))
		label(farm.Names[id],Rect2(x,257,146,31),21)
		label("%d / %d"%[have,items[id]],Rect2(x,288,146,28),22,"397025" if have>=items[id] else "a53b22")
		i+=1
	var hint:String="" if result.ok else farm.problem(result.error)
	if count==0: hint="Pedidos desde el nivel %d"%Cat.ORDER_LEVEL
	var line=label(notice if notice!="" else hint,Rect2(369,316,465,37),20)
	if normal and farm.game.order_wait(selected)>0:
		waiting=line
		update_time()
	if normal:
		button("Cambiar",Rect2(391,359,188,53),execute.bind({"op":"swap_order","index":selected}),Paper)
	button("Entregar",Rect2(615 if normal else 503,359,196,53),execute.bind(op),Green,result.ok)

func set_mode(tool:String):
	hide()
	farm.mode({},tool)

func refill():
	hide()
	farm.travel(Game.Map.EXIT,{"op":"refill"},"water")

func actions():
	var s:Dictionary=farm.game.s
	panel(Rect2(286,73,388,388),"804321","ffc869",194,6)
	panel(Rect2(303,90,354,354),"245432","442112",177,4)
	var points:=[Vector2(480,90),Vector2(663,217),Vector2(600,386),Vector2(360,386),Vector2(297,217)]
	var titles:=["Cultivar","Caminar","Recargar","Regar en fila","Sembrar en fila"]
	var tools:=["","walk","","water_many","sow_many"]
	for i in 5:
		var pos:Vector2=points[i]-Vector2(94,52)
		var locked:bool=i>=3 and s.level<Cat.DRAG_LEVEL
		var action:Callable=refill if i==2 else set_mode.bind(tools[i])
		button("",Rect2(pos,Vector2(188,104)),action,Paper,not locked)
		picture(Art.sprite([2,6,1,1,10][i],true),Rect2(pos+Vector2(67,4),Vector2(54,53)))
		label(titles[i]+(" · Nv.%d"%Cat.DRAG_LEVEL if locked else ""),Rect2(pos+Vector2(0,58),Vector2(188,40)),16 if locked else 19,Paper if locked else Ink)
	label("Acciones",Rect2(395,183,170,42),32,Paper)
	button("Cerrar",Rect2(409,242,142,58),hide,"bd4523")
	button("Editar nombre",Rect2(360,469,240,52),func(): page="Perfil"; render(),Paper)

func profile():
	wood(Rect2(200,90,560,323))
	panel(Rect2(220,119,520,269),Paper)
	header("Perfil",farm.game.s.coins)
	var s:Dictionary=farm.game.s
	var edit:=LineEdit.new()
	edit.text=s.name
	edit.placeholder_text="Nombre"
	place(edit,Rect2(280,173,400,56))
	edit.mouse_filter=MOUSE_FILTER_STOP
	button("Guardar nombre",Rect2(352,297,256,55),func(): execute({"op":"rename","name":edit.text}))
	label(notice,Rect2(280,242,400,37),20,Ink)
