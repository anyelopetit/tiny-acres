extends "res://ui/kit.gd"
## Celebración de nivel. El premio ya está guardado al abrirse: cerrarla no quita ni repite nada.

const Goals=preload("res://ui/goals.gd")
var farm

func open(view):
	farm=view
	var level:int=farm.game.s.level
	var cat=farm.Cat
	clear()
	wood(Rect2(150,82,660,392))
	panel(Rect2(170,116,620,338),Paper,"8e4924",18)
	wood(Rect2(320,38,320,75))
	panel(Rect2(334,45,292,59),"205834","723410")
	label("¡Nivel %d!"%level,Rect2(334,43,292,60),37,Paper)
	if not farm.host.state.reduced: Finish.sparkle(stage.get_child(-1))
	var news:=Goals.unlocks(level)
	label("Toca una novedad para probarla" if news else "Tienes objetivos nuevos en Misiones",Rect2(180,126,600,32),22,"285a32")
	if news.is_empty(): picture(Art.sprite(15,true),Rect2(415,175,130,130))
	for i in news.size():
		var columns:=mini(4,news.size()-i/4*4)
		var r:=Rect2(480-columns*73+i%4*146+4,(164 if news.size()>4 else 210)+i/4*100,138,94)
		button("",r,visit.bind(news[i]),"ffdb84")
		Goals.thumbnail(self,news[i],Rect2(r.position+Vector2(39,2),Vector2(60,60)),Goals.house_stage(level))
		label(Goals.title(farm,news[i]),Rect2(r.position+Vector2(2,60),Vector2(134,26)),16)
	label("Energía máxima %d · Hasta %d cultivos a la vez"%[farm.game.energy_max(),cat.CROP_LIMIT[level]],Rect2(180,364,600,28),19)
	button("Seguir jugando",Rect2(355,396,250,50),hide)
	present(farm.host.state.reduced)

func visit(id:String):
	hide()
	Goals.open(farm,id)
