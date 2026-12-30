extends RefCounted
## Página «Hoy» del cuaderno de Misiones: tres tareas del día y la racha. Dibuja sobre ui/journal.gd.

const Art=preload("res://catalogs/art.gd")
const Ink="522915"

static func title(id:String,names:Dictionary)->String:
	if id.begins_with("sold_"): return names[id.replace("sold_","harvest_")].replace("Cosechar","Vender")
	return names[id]

static func picture(book,id:String,rect:Rect2):
	if id=="water" or id=="orders": book.picture(Art.sprite(1 if id=="water" else 14,true),rect)
	else: book.icon(id.get_slice("_",1),rect)

static func render(book):
	var game=book.farm.game
	var s:Dictionary=game.s
	book.label("Tareas de hoy",Rect2(110,116,330,40),30,"285a32")
	if s.today.get("tasks",[]).is_empty():
		book.label("Empiezan en el nivel %d"%book.farm.Cat.TASK_LEVEL,Rect2(100,250,360,40),23)
	else:
		tasks(book,game,s)
	streak(book,s)

static func tasks(book,game,s:Dictionary):
	var prize:Dictionary=game.task_prize()
	book.label("Cada una · +%d XP · +%d oro"%[prize.xp,prize.coins],Rect2(96,152,366,28),18)
	for i in s.today.tasks.size():
		var t:Dictionary=s.today.tasks[i]
		var have:int=t.need if t.claimed else game.task_have(i)
		var y:int=186+i*76
		picture(book,t.id,Rect2(97,y+2,58,58))
		book.label(title(t.id,book.farm.Names),Rect2(156,y-2,212,32),19)
		book.meter(Rect2(166,y+36,136,15),have,t.need)
		book.label("%d/%d"%[have,t.need],Rect2(303,y+28,66,30),19,"357631" if have>=t.need else Ink)
		var spot:=Rect2(366,y+8,90,46)
		if t.claimed: book.label("Cobrada",spot,19,"357631")
		elif have>=t.need: book.button("Cobrar",spot,act.bind(book,{"op":"claim_task","index":i,"day":s.today.day}),book.Green,true,20)
		elif not s.today.swapped: book.button("Cambiar",spot,act.bind(book,{"op":"swap_task","index":i,"day":s.today.day}),book.Paper,true,18)
	var done:bool=s.today.tasks.all(func(t): return t.claimed)
	book.label("¡Cofre del día conseguido!" if done else "Cofre por las tres · +%d oro"%game.tasks_chest(),Rect2(96,416,366,32),20,"357631" if done else Ink)

static func streak(book,s:Dictionary):
	var k:Dictionary=s.streak
	var marked:bool=k.last==s.today.get("day",-1) and k.count>0
	book.label("Racha · %d %s"%[k.count,"día" if k.count==1 else "días"],Rect2(505,116,344,40),30,"285a32")
	var week:int=k.count%7
	if week==0 and marked: week=7
	for i in 7:
		var full:bool=i<week
		book.panel(Rect2(526+i*44,170,36,36),"ffb52e" if full else "ead3a4","94531f" if full else "b98f58",18,3)
		book.label(str(k.count-week+i+1),Rect2(520+i*44,170,48,34),16,Ink if full else "9b7a4c")
	book.label("Comodines · %d de %d"%[k.jokers,book.farm.Cat.JOKERS_MAX],Rect2(506,213,342,30),20)
	book.panel(Rect2(520,250,320,82),"ffdf94","cc883e")
	var chest:="¡Ya tienes todos los cofres!"
	var gift:=""
	for day in book.farm.Cat.STREAK_CHESTS:
		if day>k.count and not k.chests.has(day):
			chest="Próximo cofre · día %d"%day
			for id in book.farm.Cat.STREAK_CHESTS[day]: gift="%s ×%d"%[book.farm.Names[id],book.farm.Cat.STREAK_CHESTS[day][id]]
			break
	book.label(chest,Rect2(524,256,312,34),21)
	book.label(gift,Rect2(524,290,312,34),21)
	var note:="Cobra una tarea para seguir la racha"
	if marked: note="Hoy ya cuenta. ¡Hasta mañana!"
	elif s.today.get("lost",0)>0: note="¡Qué bueno verte! Sigues desde el día %d"%k.count
	elif s.today.get("used",0)>0: note="Tus comodines cuidaron la racha"
	book.label(note,Rect2(500,340,354,34),18)
	book.button("Volver a la granja",Rect2(548,382,263,53),book.hide)

static func act(book,op:Dictionary):
	if not book.visible: return
	book.farm.send(op)
	if book.farm.frozen: book.hide()
	else: book.render()
