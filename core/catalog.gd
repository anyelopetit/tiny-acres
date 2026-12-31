extends RefCounted
## Datos de juego de los issues #4 a #13. Única fuente de precios, tiempos y niveles.
## Tiempos en segundos. No contiene lógica ni textos de interfaz.

const VERSION := 1
const MAX_LEVEL := 15
## Nivel cuya misión entrega el trofeo de la cosecha.
const TROPHY_LEVEL := 10

const START_COINS := 100
const START_SEEDS := {"radish": 5}

const ENERGY_BASE := 30
const ENERGY_PER_LEVEL := 3
const ENERGY_SECONDS := 180
const WATER_MAX := 10

## XP acumulada para salir de cada nivel (0 a 14).
const XP_TO_LEAVE := [10, 35, 80, 155, 270, 440, 680, 1010, 1450, 2050, 2950, 3950, 5050, 6300, 7700]
## Cultivos simultáneos por nivel (0 a 15).
const CROP_LIMIT := [5, 8, 12, 16, 24, 32, 40, 48, 56, 64, 80, 80, 82, 82, 84, 84]

const CROPS := {
	"radish": {"level": 0, "time": 60, "cost": 2, "xp": 1},
	"carrot": {"level": 1, "time": 300, "cost": 5, "xp": 2},
	"wheat": {"level": 2, "time": 900, "cost": 8, "xp": 3},
	"corn": {"level": 4, "time": 3600, "cost": 18, "xp": 5},
	"tomato": {"level": 6, "time": 14400, "cost": 35, "xp": 8},
}

## Lo que compra el mercado. Madera, piedra y fibra no se venden.
const SELL := {
	"radish": 5, "carrot": 14, "wheat": 22, "corn": 58, "tomato": 135,
	"egg": 36, "flour": 80, "bread": 155,
}
const MATERIAL_COST := {"wood": 5, "stone": 5}

const OBSTACLES := {
	"weed": {"energy": 1, "gives": {"fiber": 2}, "blocks": false},
	"tree": {"energy": 0, "gives": {"wood": 4}, "blocks": true},
	"rock": {"energy": 3, "gives": {"stone": 3}, "blocks": true},
	"log": {"energy": 6, "gives": {"wood": 10}, "blocks": true},
}

## Cada árbol cuesta lo suyo. El orden es el de las columnas de vegetation y lo decide Map.species.
## `time` son los segundos de tala con el jugador delante; la energía se paga al caer el árbol.
const TREES := [
	{"name": "Roble", "energy": 7, "time": 30},
	{"name": "Pino", "energy": 5, "time": 20},
	{"name": "Abedul", "energy": 4, "time": 15},
	{"name": "Cerezo", "energy": 6, "time": 25},
]

## Clave: herramienta + nivel. Se fabrican en el banco de trabajo (casa C1).
const TOOLS := {
	"axe2": {"tool": "axe", "to": 2, "level": 3, "coins": 40, "wood": 0, "stone": 4},
	"pick2": {"tool": "pick", "to": 2, "level": 5, "coins": 80, "wood": 8, "stone": 0},
	"axe3": {"tool": "axe", "to": 3, "level": 7, "coins": 160, "wood": 0, "stone": 10},
}

## Etapas de la casa. El índice es la etapa.
const HOUSE := [
	{"level": 0, "size": Vector2i(3, 3), "coins": 0, "wood": 0, "stone": 0, "time": 0},
	{"level": 2, "size": Vector2i(3, 3), "coins": 80, "wood": 8, "stone": 4, "time": 60},
	{"level": 4, "size": Vector2i(5, 4), "coins": 250, "wood": 20, "stone": 10, "time": 300},
	{"level": 6, "size": Vector2i(5, 5), "coins": 600, "wood": 35, "stone": 20, "time": 900},
	{"level": 8, "size": Vector2i(7, 5), "coins": 1200, "wood": 55, "stone": 35, "time": 2700},
	{"level": 10, "size": Vector2i(7, 6), "coins": 2400, "wood": 80, "stone": 50, "time": 5400},
]

## "decor": se puede guardar, y va en el solar. "single": solo uno por finca.
const BUILDINGS := {
	"path": {"level": 2, "house": 1, "size": Vector2i(1, 1), "coins": 1, "decor": true, "blocks": false},
	"fence": {"level": 2, "house": 1, "size": Vector2i(1, 1), "coins": 2, "decor": true, "blocks": true},
	"flowers": {"level": 2, "house": 1, "size": Vector2i(1, 1), "coins": 3, "decor": true, "blocks": false},
	"bench": {"level": 2, "house": 1, "size": Vector2i(2, 1), "coins": 10, "decor": true, "blocks": true},
	"fountain": {"level": 10, "house": 1, "size": Vector2i(3, 3), "coins": 60, "decor": true, "blocks": true},
	"coop": {"level": 4, "house": 2, "size": Vector2i(4, 4), "coins": 120, "wood": 12, "stone": 4, "time": 180, "single": true, "blocks": true},
	"mill": {"level": 6, "house": 3, "size": Vector2i(5, 5), "coins": 350, "wood": 20, "stone": 12, "time": 600, "single": true, "blocks": true},
	"oven": {"level": 8, "house": 4, "size": Vector2i(4, 4), "coins": 650, "wood": 25, "stone": 15, "time": 1200, "single": true, "blocks": true},
	"stand": {"level": 10, "house": 5, "size": Vector2i(3, 3), "coins": 900, "wood": 30, "stone": 20, "time": 1800, "single": true, "blocks": true},
}

const RECIPES := {
	"coop": {"in": {"corn": 1}, "out": {"egg": 2}, "time": 1800, "xp": 4},
	"mill": {"in": {"wheat": 3}, "out": {"flour": 1}, "time": 600, "xp": 5},
	"oven": {"in": {"flour": 1, "egg": 1}, "out": {"bread": 1}, "time": 1200, "xp": 8},
}

const SECTOR_PRICE := 100
const ORDER_LEVEL := 2
const ORDER_SLOTS := 3
const ORDER_SWAP_SECONDS := 900
const ORDER_XP := 10
## Desde el nivel 11: XP = venta / 25, nunca menos de ORDER_XP, y espera entre entregas del mismo hueco.
const ORDER_XP_VALUE := 25
const ORDER_REFILL_SECONDS := 1200
## Desde el nivel 11, los cultivos de hasta SHORT_CROP segundos dan XP en las primeras SHORT_LIMIT cosechas del día.
const SHORT_CROP := 900
const SHORT_LIMIT := 150

## Tareas diarias: parte del tramo de XP del nivel, en tantos por ciento, y monedas.
const TASK_LEVEL := 3
const TASK_XP := 4
const TASK_COINS := 25
const TASKS_CHEST_COINS := 50
const TASK_MAX_SECONDS := 14400

## Racha: decoración que entrega cada cofre, una sola vez.
const STREAK_CHESTS := {3: {"flowers": 5}, 7: {"bench": 1}, 14: {"flowers": 10}, 30: {"bench": 3}, 60: {"flowers": 25}, 100: {"fountain": 1}}
const STREAK_WEEK := 7
const JOKERS_MAX := 2
const DRAG_LEVEL := 3
const SPECIAL := {"bread": 2, "tomato": 2, "egg": 2}
const SPECIAL_COUNT := 3
const BASKET := {"bread": 5, "tomato": 5, "corn": 5}
const RESCUE_SEEDS := 3

## Misión de cada nivel. Cada objetivo es [id, meta]; ver game.gd, goal_value().
## Desde el nivel 11 cuentan solo lo hecho al entrar en el nivel.
const MISSIONS := [
	{"goals": [["water", 3], ["harvest_radish", 3], ["sold_radish", 3]], "xp": 7, "coins": 15},
	{"goals": [["harvest_carrot", 5], ["clear_tree", 2], ["clear_rock", 2]], "xp": 15, "coins": 25},
	{"goals": [["house", 1], ["orders", 1]], "xp": 20, "coins": 35},
	{"goals": [["sectors", 1], ["axe", 2], ["built_fence", 3]], "xp": 25, "coins": 50},
	{"goals": [["house", 2], ["has_coop", 1], ["made_egg", 2]], "xp": 35, "coins": 75},
	{"goals": [["pick", 2], ["sectors", 2], ["orders_since_5", 3]], "xp": 45, "coins": 100},
	{"goals": [["house", 3], ["has_mill", 1], ["made_flour", 3]], "xp": 60, "coins": 140},
	{"goals": [["axe", 3], ["clear_log", 2], ["sectors", 3]], "xp": 75, "coins": 180},
	{"goals": [["house", 4], ["has_oven", 1], ["made_bread", 4]], "xp": 95, "coins": 240},
	{"goals": [["sectors", 4], ["specials", 3]], "xp": 120, "coins": 300},
	{"goals": [["house", 5], ["has_stand", 1], ["basket", 1]], "xp": 0, "coins": 500},
	{"goals": [["made_egg", 4], ["harvest_corn", 60], ["orders", 6]], "xp": 120, "coins": 600},
	{"goals": [["made_bread", 4], ["harvest_tomato", 60], ["daily", 3]], "xp": 130, "coins": 700},
	{"goals": [["made_flour", 4], ["harvest_corn", 60], ["orders", 6]], "xp": 150, "coins": 800},
	{"goals": [["made_egg", 4], ["harvest_tomato", 60], ["daily", 3]], "xp": 170, "coins": 900},
	{"goals": [["made_bread", 4], ["harvest_corn", 60], ["orders", 6]], "xp": 185, "coins": 1000},
]
