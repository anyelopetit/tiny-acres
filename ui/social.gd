extends "res://ui/kit.gd"

var farm
var online
var net
var league:=false
var offset:=0
var edit:LineEdit

func open(view,title:String):
	farm=view
	online=view.online
	net=online.net
	league=title=="Competiciones"
	offset=0
	online.more=""
	if not online.working: online.said=""
	edit=null
	render()
	present(view.host.state.reduced)

func editing()->bool:
	return is_instance_valid(edit) and (edit.has_focus() or edit.text!="")

func field(hint:String,r:Rect2):
	edit=LineEdit.new()
	edit.placeholder_text=hint
	edit.max_length=16
	edit.add_theme_font_size_override("font_size",19)
	edit.add_theme_stylebox_override("normal",style("5b361f","eead57",10,2))
	place(edit,r)
	edit.mouse_filter=MOUSE_FILTER_STOP

func render():
	var draft:=edit.text if is_instance_valid(edit) and not online.working else ""
	clear()
	edit=null
	wood(Rect2(48,77,864,398))
	panel(Rect2(64,109,832,350),Paper,"703318",16)
	header("Competiciones" if league else "Amigos",farm.game.s.coins)
	picture(Art.sprite(15 if league else 12,true),Rect2(261,36,79,79))
	if league: standings()
	elif not net.available():
		picture(Art.sprite(12,true),Rect2(394,135,172,148))
		label("El juego en línea aún no está configurado.",Rect2(96,282,768,47),25)
		button("Volver a la granja",Rect2(337,353,286,58),hide)
	elif not net.on():
		picture(Art.sprite(12,true),Rect2(92,155,213,199))
		label("Cultiva con tus amigos",Rect2(306,133,551,51),32,"285a32")
		label("Verán tu nombre, aspecto y finca.\nTu oro y tu mochila son privados.",Rect2(306,185,551,71),22)
		button("Activar",Rect2(422,266,309,53),func(): online.act(online.activate.bind("")))
		field("Código de otro teléfono",Rect2(108,359,298,55))
		button("Abrir la finca de otro teléfono",Rect2(421,359,422,55),submit,Paper,true,22)
	elif not net.cloud.is_empty():
		label("Hay dos copias de tu finca",Rect2(99,152,762,60),32)
		label("Elige con cuál seguir. La otra quedará guardada.",Rect2(99,219,762,49),23)
		var c:Dictionary=net.cloud.state
		var s:Dictionary=farm.game.s
		button("La de la nube · Nivel %d · %d XP · %d oro"%[c.level,c.xp,c.coins],Rect2(145,281,670,57),online.use_cloud)
		button("La de este teléfono · Nivel %d · %d XP · %d oro"%[s.level,s.xp,s.coins],Rect2(145,354,670,57),keep_local,Paper)
	elif net.social.is_empty():
		button("Volver a intentar",Rect2(320,246,320,58),retry)
	else: album()
	if is_instance_valid(edit): edit.text=draft
	if not league and online.said!="":
		panel(Rect2(70,477,820,55),"214933","f5bb57")
		label(online.said,Rect2(77,479,806,50),18,Paper)
	if online.working:
		for child in stage.get_children():
			if child is Button and child.text!="×": child.disabled=true

func keep_local():
	online.act(func():
		online.said="Guardada en la nube." if await net.keep_mine(farm.game.s,online.look()) else net.why
	)

func retry():
	online.act(func():
		await online.meet()
		online.said=net.why if net.social.is_empty() else ""
	)

func submit():
	var code:=edit.text.strip_edges()
	if code=="":
		edit.grab_focus()
		return
	if net.on(): online.act(online.call_friend.bind("friend_ask",{"p_code":code}))
	else: online.act(online.activate.bind(code))

func transfer():
	online.act(func():
		var code=await net.rpc_call("link_code")
		online.said="Escribe %s en el otro teléfono. Sirve una vez y es secreto."%code if code is String else net.why
	)

func copy_code():
	DisplayServer.clipboard_set(net.social.code)
	online.said="Código copiado."
	render()

func album():
	var friends:Array=net.social.friends
	button("Copiar · "+net.social.code,Rect2(89,120,244,46),copy_code,Paper,true,19)
	field("Código de amistad",Rect2(348,120,224,46))
	button("Añadir",Rect2(580,120,127,46),submit,Green,true,21)
	button("Liga",Rect2(718,120,147,46),farm.show_page.bind("Competiciones"),"24688b",true,21)
	if friends.size()==1:
		picture(Art.sprite(12,true),Rect2(126,202,165,134))
		label("Invita a alguien",Rect2(97,339,222,35),22,"235734")
		button("Copiar",Rect2(141,378,135,48),copy_code,Green,true,20)
		picture(Art.sprite(15,true),Rect2(669,202,165,134))
		label("Clasificación",Rect2(640,339,222,35),22,"235734")
		button("Ver liga",Rect2(679,378,135,48),farm.show_page.bind("Competiciones"),Green,true,20)
	if friends.is_empty():
		picture(Art.sprite(12,true),Rect2(408,187,144,131))
		label("Comparte tu código para recibir tu primera visita.",Rect2(110,324,740,49),23)
	pager(friends.size(),3)
	for i in range(offset,mini(offset+3,friends.size())):
		card(friends[i],102+(3-mini(3,friends.size()-offset))*127+(i-offset)*255)
	button("Usar mi finca en otro teléfono",Rect2(287,403,386,45),transfer,Paper,true,19)

func pager(count:int,step:int):
	offset=mini(offset,maxi(0,(count-1)/step*step))
	if count<=step: return
	button("‹",Rect2(65,400,66,50),turn.bind(-step),Green,offset>0)
	button("›",Rect2(828,400,66,50),turn.bind(step),Green,offset+step<count)

func turn(delta:int):
	offset+=delta
	online.more=""
	render()

func portrait(f:Dictionary,x:int,y:int):
	panel(Rect2(x,y,216,91),"69d6ee","774824",13)
	panel(Rect2(x+3,y+61,210,27),"96cf41","96cf41",10,0)
	var flowers:=AtlasTexture.new()
	flowers.atlas=preload("res://assets/decorations/garden.png")
	flowers.region=Rect2(96,0,48,48)
	flowers.filter_clip=true
	for side in [4,154]:
		picture(flowers,Rect2(x+side,y+33,58,58))
	if net.look_ok(f.get("look")):
		var face:=preload("res://portrait.gd").new()
		face.look=f.look.duplicate()
		face.mood="risa" if f.online else "felicidad"
		face.position=Vector2(x+60,y+4)
		var clip:=Control.new()
		clip.clip_contents=true
		place(clip,Rect2(x+4,y+4,208,83))
		face.position-=clip.position
		clip.add_child(face)
		if not farm.host.state.reduced:
			face.position.y+=8
			face.create_tween().tween_property(face,"position:y",face.position.y-8,0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else: picture(Art.sprite(12,true),Rect2(x+64,y+2,88,86))
	if f.state=="friend":
		panel(Rect2(x+182,y+7,26,26),"68ec27" if f.online else "8c8471",Ink,13)

func answer(id:String,accept:bool):
	online.act(online.call_friend.bind("friend_answer",{"p_id":id,"p_accept":accept}))

func card(f:Dictionary,x:int):
	panel(Rect2(x,173,245,224),"ffe4a9","985320")
	portrait(f,x+14,182)
	label(f.name if f.name!="" else "Granjero",Rect2(x+6,273,233,34),23)
	panel(Rect2(x+54,307,137,29),"2173a2",Ink,13,2)
	label("Nv. %d"%f.level,Rect2(x+54,305,137,32),19,"ffffff")
	if f.state=="sent":
		label("Solicitud enviada",Rect2(x,339,245,49),19)
	elif f.state=="received":
		button("Aceptar",Rect2(x+9,342,112,46),answer.bind(f.id,true),Green,true,19).tooltip_text="Aceptar a "+f.name
		button("Rechazar",Rect2(x+125,342,111,46),answer.bind(f.id,false),"b44423",true,18)
	elif online.more==f.id:
		button("×",Rect2(x+12,182,46,45),func(): online.more=""; render(),Paper)
		button("Quitar",Rect2(x+9,342,99,46),answer.bind(f.id,false),Paper,true,18)
		button("Bloquear",Rect2(x+111,342,124,46),func(): online.act(online.call_friend.bind("friend_block",{"p_id":f.id})),"b44423",true,18).tooltip_text="Bloquear a "+f.name
	else:
		button("Visitar",Rect2(x+12,342,157,46),func(): online.act(online.visit.bind(f)),Green,true,22).tooltip_text="Visitar a "+f.name
		button("···",Rect2(x+175,342,57,46),func(): online.more=f.id; render(),Paper).tooltip_text="Más opciones de "+f.name

func ranking()->Array:
	var rows:Array=[{"name":farm.game.s.name,"level":farm.game.s.level,"mine":true}]
	if net.on() and net.cloud.is_empty():
		for f in net.social.get("friends",[]):
			if f.state=="friend": rows.append(f.duplicate())
	rows.sort_custom(func(a,b): return a.level>b.level if a.level!=b.level else a.name<b.name)
	for i in rows.size():
		rows[i].rank=rows[i-1].rank if i>0 and rows[i].level==rows[i-1].level else i+1
	return rows

func standings():
	var rows:=ranking()
	label("Clasificación por nivel",Rect2(87,130,786,44),29,"215631")
	panel(Rect2(91,182,228,201),"27533a","ca832c")
	picture(Art.sprite(15,true),Rect2(133,189,144,126))
	var me:Dictionary=rows.filter(func(f): return f.get("mine",false))[0]
	label("Tu puesto · %d"%me.rank if rows.size()>1 else "Tu liga",Rect2(95,324,220,43),24,Paper)
	pager(rows.size(),4)
	for i in range(offset,mini(offset+4,rows.size())):
		var f:Dictionary=rows[i]
		var y:=182+(i-offset)*52
		var mine:bool=f.get("mine",false)
		panel(Rect2(337,y,524,48),"ffda78" if mine else "ffedbc","ba7738",10,2)
		label("#%d"%f.rank,Rect2(343,y,65,48),22)
		var display:String=f.name
		if display=="": display="Tú" if mine else "Granjero"
		elif mine: display+=" · Tú"
		var look=farm.actor.look if mine else f.get("look")
		if net.look_ok(look):
			# En una fila de 48 cabe la cabeza del propio granjero a su tamaño.
			var face:=preload("res://avatar.gd").new()
			face.look=look.duplicate()
			face.position=Vector2(24,65)
			var clip:=Control.new()
			clip.clip_contents=true
			place(clip,Rect2(405,y+2,48,44))
			clip.add_child(face)
		label(display,Rect2(453,y,260,48),21)
		label("Nv. %d"%f.level,Rect2(721,y,130,48),22,"245737")
	if rows.size()==2:
		label("El mismo nivel comparte puesto." if rows[0].level==rows[1].level else "Sube de nivel para avanzar en la liga.",Rect2(337,305,524,47),20)
	if rows.size()==1:
		label("Añade amigos para comparar niveles.",Rect2(336,260,531,62),22)
	button("Ver amigos",Rect2(357,395,245,55),farm.show_page.bind("Amigos"))
