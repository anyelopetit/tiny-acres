extends "res://avatar.gd"
# Busto de 64 × 64 con el mismo aspecto del granjero. Se amplía por enteros: 64, 128 y 256.
const BUST = preload("res://assets/characters/bust.png")
const FACES = preload("res://assets/characters/faces.png")
const MOODS := ["tranquila","felicidad","risa","sorpresa","concentracion","cansancio","orgullo","sueno"]
var mood := "tranquila"

func _ready():
	dress(look)

func feel(name: String):
	if mood != name:
		mood = name
		queue_redraw()

func piece(sheet: Texture2D, column: int, row := 0):
	draw_texture_rect_region(sheet,Rect2(0,0,64,64),Rect2(column*64,row*64,64,64))

func _draw():
	piece(BUST,6)
	if look[10]>0:
		draw_rect(Rect2(23,51,18,look[10]+1),Color("d84932"))
	if look[11]>0:
		draw_rect(Rect2(23,60,18,look[11]+1),Color("3a90d2"))
	var base := mood=="tranquila"
	var blush := Color(["ffac95","f69a80","ec826e","df7566","d46a5d","bf6256"][look[0]])
	for x in [18,41]:
		draw_rect(Rect2(x,41,5,2),blush)
		draw_rect(Rect2(x+1,40,3,4),blush)
	# Con la cara habitual mandan los ojos y la boca que eligió el jugador.
	piece(FACES,2 if base and look[9]==1 else MOODS.find(mood))
	piece(FACES,1 if base and look[8]==2 else MOODS.find(mood),1)
	if base and look[9]==2:
		for x in [20,39]:
			draw_rect(Rect2(x,35,5,1),Color("24120f"))
	piece(BUST,look[6] if look[7]==0 else 3+6*look[7]+look[6])
	if look[7] > 0:
		piece(BUST,6+look[7])
