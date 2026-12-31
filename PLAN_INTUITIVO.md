# Tiny Acres · Un juego que se explica solo

30 de diciembre de 2026. Reúne los issues [22](https://github.com/anyelopetit/tiny-acres/issues/22) y [23](https://github.com/anyelopetit/tiny-acres/issues/23) y lo que resultó confuso al jugar en un teléfono.

## 1. Resultado

Al abrir la finca, sin leer instrucciones, se responde a cuatro preguntas:

| Pregunta | Dónde se responde |
|---|---|
| ¿Qué hago ahora? | La línea de ayuda cambia según la finca: cosechar, regar, sembrar o comprar semillas |
| ¿Qué me falta para subir? | Una etiqueta bajo el nivel muestra el objetivo pendiente. Al tocarla, el juego lleva al lugar |
| ¿Cuánto falta para esto? | Contadores sobre cultivos, obras y producción. Lo listo muestra un icono |
| ¿Qué gano al subir? | Misiones enseña los próximos desbloqueos, y al subir de nivel se celebra con las novedades |

Además:

- Con la XP completa, la barra lo dice y nombra lo que falta. La XP de más cuenta para el siguiente nivel.
- Tocar el oro, la energía o el agua explica para qué sirven y cuándo se recuperan.
- «Sin energía» dice cuánto falta para la siguiente.

## 2. Entradas

- Objetivos, niveles y tiempos salen de `core/catalog.gd` y `core/game.gd`. No se copia ninguna cifra.
- `ui/goals.gd`, nuevo: qué hacer, a dónde lleva cada objetivo y qué se desbloquea en cada nivel.
- `ui/signs.gd`, nuevo: contadores e indicador sobre el mapa.
- `ui/levelup.gd`, nuevo: celebración de nivel.
- `ui/hud.gd`, `ui/journal.gd`, `ui/workshop.gd` y `campaign.gd`: conexión con lo anterior.

## 3. Restricciones

- No cambian las reglas, la economía ni el formato guardado.
- El límite de 400 llamadas de dibujo se mantiene.
- Los contadores no se superponen. Al alejar la cámara quedan solo los iconos de listo.
- Con movimiento reducido no hay animaciones.

## 4. Responsable

Un solo hilo para estos archivos. Quedan fuera la guía inicial y el mercado, que tienen cambios propios en curso, y la ficha de construcciones de `PLAN_VISTA.md`.

## 5. Prueba

- `tests/guide.gd`: cada objetivo de los 16 niveles lleva a algún sitio, contadores sin superponer con 5, 40 y 80 cultivos, un solo aviso por nivel y textos de recursos.
- `tests/campaign.gd` mantiene el límite de dibujo.
- Capturas a 960 y 1205 px.
