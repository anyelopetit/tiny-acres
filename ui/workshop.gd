extends "res://ui/kit.gd"

const Game=preload("res://core/game.gd")
const Cat=Game.Cat
const Garden=preload("res://assets/decorations/garden.png")
var farm
var page:String
var tab:int
var selected:int
var notice:String
var footprint:=Rect2i()
var valid:=false
var countdown:Label
var waiting:Label

func _draw():
	if page!="Colocar" or not visible: return
	var color:=Color("85ff65") if valid else Color("ff6047")
	for x in range(footprint.position.x,footprint.end.x):
		for y in range(footprint.position.y,footprint.end.y):
			var center:=Game.Map.to_screen(Vector2i(x,y))
			var points:=PackedVector2Array()
			for offset in [Vector2.UP*16,Vector2.RIGHT*32,Vector2.DOWN*16,Vector2.LEFT*32,Vector2.UP*16]:
				points.append(farm.board.get_transform()*(center+offset))
			draw_colored_polygon(points.slice(0,4),Color(color,0.45))
			draw_polyline(points,color,2)

func update_time():
	if is_instance_valid(waiting):
		var left:int=farm.game.order_wait(selected)
		if left==0:
			render()
			return
		waiting.text="Nuevo pedido en %d:%02d"%[left/60,left%60]
	if not visible or not is_instance_valid(countdown): return
	var work:Dictionary=farm.game.s.work
	if work.is_empty():
		render()
		return
	var seconds:int=maxi(0,work.ready_at-farm.game.s.time)
	countdown.text="Obra · %d:%02d"%[seconds/60,seconds%60]


func open(view,title:String):
	farm=view
	page=title
	tab=0
	selected=0
	notice=""
	render()
	present(view.host.state.reduced)

func render():
	clear()
	countdown=null
	waiting=null
	queue_redraw()
	match page:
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
	if farm.send(op):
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
	var tex:=AtlasTexture.new()
	if Cat.TOOLS.has(id):
		picture(Art.sprite(3 if Cat.TOOLS[id].tool=="axe" else 4,true),r)
		return
	if id=="house" or id in ["coop","mill","oven","stand"]:
		var frame:=mini(farm.game.s.house+1,Cat.HOUSE.size()-1) if id=="house" else 6+["coop","mill","oven","stand"].find(id)
		tex.atlas=farm.Houses
		tex.region=farm.V.region(frame,224,5)
	elif id=="fountain":
		var c:=r.get_center()
		panel(Rect2(c-Vector2(34,5),Vector2(68,34)),"66bee6","9b8360",16,5)
		panel(Rect2(c-Vector2(6,20),Vector2(12,30)),"eedab5","987853",5)
		panel(Rect2(c-Vector2(12,27),Vector2(24,16)),"90ddfc","567984",8)
		return
	else:
		tex.atlas=Garden
		tex.region=Rect2(["fence","path","flowers","bench"].find(id)*48,0,48,48)
	tex.filter_clip=true
	picture(tex,r)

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
	var ids:Array=["house"] if tab==0 else []
	if tab==2: ids=Cat.TOOLS.keys()
	else:
		for key in Cat.BUILDINGS:
			if Cat.BUILDINGS[key].get("decor",false)==(tab==1): ids.append(key)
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
	farm.mode({"op":"build","item":id,"rot":0})

func confirm_house():
	wood(Rect2(169,90,622,348))
	panel(Rect2(186,121,588,298),Paper)
	header("Ampliar",farm.game.s.coins)
	thumbnail("house",Rect2(375,132,210,145))
	label("Recuperarás semillas y adornos del área.",Rect2(192,278,576,40),23)
	button("Volver",Rect2(223,338,192,56),farm.show_page.bind("Construir"),Paper)
	button("Confirmar",Rect2(490,338,245,56),execute.bind({"op":"upgrade_house","confirm":true}))
	label(notice,Rect2(192,394,576,25),18)

func placement():
	var op:Dictionary=farm.placement
	var id:String=op.item if op.op=="build" else farm.game.s.placed[op.uid].kind
	var preview=Game.from_state(farm.game.s)
	var reason:String=preview.apply(op,farm.game.s.time).error
	footprint=Game.rect_of({"kind":id,"rot":op.rot,"x":farm.target.x,"y":farm.target.y})
	valid=reason==""
	wood(Rect2(81,379,798,146))
	thumbnail(id,Rect2(97,392,104,105))
	var hint:String=farm.problem(reason) if reason!="" else "Giro %d°"%(op.rot*90)
	label(farm.Names[id]+" · "+(notice if notice!="" else hint),Rect2(196,389,645,44),23,Paper)
	button("Girar",Rect2(211,441,119,55),farm.rotate,Paper)
	button("Otra casilla",Rect2(339,441,185,55),hide,Paper)
	button("Cancelar",Rect2(534,441,145,55),set_mode.bind(""),"b2472b")
	button("Confirmar",Rect2(689,441,162,55),execute.bind(op.duplicate()),Green,reason=="")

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
