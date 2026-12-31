extends "res://avatar.gd"
# Busto de 96 × 96 con el mismo aspecto del granjero.
const BUST = preload("res://assets/characters/v2/bust.png")
const FACES = preload("res://assets/characters/v2/faces.png")
const MOODS := ["tranquila","felicidad","risa","sorpresa","concentracion","cansancio","orgullo","sueno"]
# Recorte para los huecos pequeños: se ve la cara de cerca en vez de encoger los píxeles.
const CLOSE := Rect2(16,6,64,70)
var mood := "tranquila"
var crop := Rect2(0,0,96,96)

func _ready():
	dress(look)

func feel(name: String):
	if mood != name:
		mood = name
		queue_redraw()

func piece(sheet: Texture2D, column: int, row := 0):
	draw_texture_rect_region(sheet,Rect2(Vector2.ZERO,crop.size),Rect2(Vector2(column,row)*96+crop.position,crop.size))

func _draw():
	piece(BUST,35)
	piece(FACES,1,2)
	# Con la cara habitual mandan los ojos y la boca que eligió el jugador.
	var base := mood=="tranquila"
	piece(FACES,2 if base and look[9]==1 else MOODS.find(mood))
	piece(FACES,[0,6,1][look[8]] if base else MOODS.find(mood),1)
	if look[9]==2:
		piece(FACES,0,2)
	for part in head():
		piece(BUST,part)
