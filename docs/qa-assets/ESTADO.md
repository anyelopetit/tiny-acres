# Taller de arte · Entrega local 1

Abrir **Taller de arte** en el menú. La muestra es independiente de la economía. Guardar aspecto actualiza la selección del perfil local. Salir descarta los cambios. El resto de la escena se reinicia al entrar.

| Paquete | Disponible en esta entrega | Pendiente para cerrar |
|---|---|---|
| P01 | [Menú](menu.png), logo transparente basado en la identidad, Jersey 10 y Pixelify Sans con licencias OFL incluidas | Iconos de plataforma, variantes de marca, carga y acabado de madera |
| P02 | [Paseo](phase0.png), 9 atlas × 8 orientaciones, 432 celdas y colisión básica | Revisar cada contacto y reflejo, corregir poses similares y separar extremidades |
| P03 | [Vestuario](phase1.png), 12 selectores, tintes y capas de cabeza, guardar y cancelar | Retrato, aleatorización, mejorar siluetas y reemplazar índices por IDs con migración |
| P04–P05 | Claro 9 × 9, río, vegetación y cabaña de prueba | Mundo persistente 64 × 64, TileSet, puertas y módulos reales C0–C5 |
| P06–P07 | [Iconos](phase3.png), herramientas y atlas de cinco cultivos, riego de muestra junto al origen | HUD, mercado, misiones, inventario y temporizadores conectados a la simulación |
| P08–P09 | [Granja](phase2.png), edificios ilustrativos, gallina y 16 conexiones de cerca | Huellas, recetas, animaciones de producción, decoración y reubicación |
| P10 | Selección de iconos por función | Paneles completos y conexión a servicios |
| P11 | Tres efectos sonoros sintetizados y gotas | Ambientes, música original, buses, partículas y validación auditiva |

La vista de granja alterna escala y cantidad de construcciones como prueba de composición. Los niveles y costes del plan no se simulan aquí. Los recursos procedurales son bocetos técnicos pendientes de revisión artística.

## Reproducción

Desde la raíz con Node 24 y el ejecutable G del README. El generador vuelve a escribir sus propias hojas y sonidos. Editar las recetas en tools/art.mjs para conservar cambios. El logo y las fuentes son independientes.

~~~sh
node tools/art.mjs
python3 tools/granjero.py
"$G" --headless --import
"$G" --headless --script tests.gd --quit-after 60
"$G" --script tests/assets.gd --quit-after 120
"$G" --resolution 1200x540 --script tests/assets.gd --quit-after 120
~~~

Revisar PASS y ausencia de errores. Las capturas se actualizan en esta carpeta. Verificar el catálogo en catalogs/art.gd y el esquema de animaciones en avatar.gd. Las fuentes provienen de Google Fonts, con licencias bajo assets/licenses. El logo se generó con la lámina de identidad de Tiny Acres como referencia.

En macOS con Godot 4.5.1 se probaron guardado y recuperación, rechazo de duplicados, dimensiones de atlas, selección de poses, colisión de la cabaña, riego, vestuario y cancelación. Se exportaron y arrancaron localmente ambos PCK. No se ha certificado la calidad de cada fotograma, la interacción táctil real, las instalaciones móviles ni su rendimiento.

## Entrega local 2 · Arte y tutorial 0–2

[Antes](before/phase0.png) · [Taller actualizado](phase0.png) · [Finca](dia1.png) · [Mercado](tienda.png) · [Misiones](misiones.png) · [Vista panorámica](panoramica.png)

Dos láminas transparentes de 16 regiones cada una, generadas a partir de las referencias de Tiny Acres, alimentan el taller y la finca. Conservar assets/terrain/valley.png y assets/ui/inventory.png como maestros independientes del generador de animaciones. Los cortes se definen en catalogs/art.gd. El sombrero, el rostro y la ropa se producen con tools/art.mjs.

Se probaron guardado anterior, reanudación, acciones repetidas, crecimiento sin conexión con reloj simulado, comercio, recompensas y entrada en pantalla con Godot 4.5.1 en macOS. Se arrancaron los PCK Android e iOS localmente. Pendientes los dispositivos. El tutorial usa un claro fijo con vegetación por semilla. Las acciones se registran al tocar, el recorrido del avatar es visual. Quedan el mapa ampliable, la navegación alrededor de obstáculos, las obras y el multijugador. La primera tabla corresponde a la entrega anterior.

## Entrega 3 · Personaje, terreno y progresión hasta el nivel 4

[Antes](level2/dia1.png) · [Día 1](dia1.png) · [Casa C2 y 24 cultivos](cosecha4.png) · [Pedidos](pedidos.png) · [Mapa](terrenos.png) · [Editor](sector.png)

El paisaje exterior de meadow.png deriva del concepto aprobado de la finca. El fondo es fijo. Las parcelas, obstáculos aprovechables, edificios, personaje y controles se dibujan por separado. El retrato usa las capas de la partida. Se conservaron los controles de velocidad de depuración.

El mapa representa 64 × 64 casillas en 64 sectores. Cuatro centrales son propios al inicio. La zona periférica queda reservada. El editor permite elegir una parcela adyacente, talar, picar, colocar, guardar y reutilizar objetos. La cámara principal representa los sectores cercanos de forma resumida. La edición completa se hace en el mapa. Pendientes la navegación continua con búsqueda de rutas, la rotación de bancos y las pruebas físicas de Android e iOS.

La suite tests/level4.gd usa un reloj simulado y un guardado de prueba independiente. Recorre una partida anterior, comprueba 155 XP al reclamar nivel 4, costes de obra, tiempo pendiente, rechazos de compra, pedidos, construcción, hacha II, almacenamiento y recuperación, persistencia de C2 y plantación de 24 cultivos. Revisar el registro completo en busca de ERROR además del mensaje PASS.

## Entrega 4 · Mundo continuo y nivel 6

[Día 1](dia1.png) · [Río](rio.png) · [Nivel 6](nivel6.png) · [Pantalla ancha](nivel6-wide.png) · [Gallinero](gallinero.png)

world.gd genera el paisaje usando la semilla del guardado. La zona inicial, los solares y los recursos de cada sector mantienen posiciones compatibles con el editor. La imagen meadow.png se conserva como fuente local y se excluye de las exportaciones. La cámara navega el mundo de 64 × 64 y el personaje usa AStarGrid2D dentro de los sectores propios. Las operaciones se registran al seleccionar el objetivo accesible, antes de finalizar la animación del recorrido.

Pruebas en macOS con Godot 4.5.1. Entrada táctil simulada para arrastrar y ampliar, ida y vuelta de 4.096 coordenadas, límites de cámara, semillas reproducibles, desvíos y actualización de cercas. La prueba 4–6 parte de una partida de nivel 4 con el esquema anterior y usa reloj simulado para construir, alimentar, recoger y vender. Valida reinicios, duplicados y pedidos posteriores al nivel 5. Las capturas de la cosecha usan plazos vencidos de prueba. Se comprobaron PCK de Android e iOS en el motor local. Quedan las pruebas de tacto, suspensión y rendimiento en dispositivos móviles.

## Campaña local hasta el nivel 8

[Inicio](dia1.png) · [Nivel 6](nivel6.png) · [Nivel 8](nivel8.png) · [Molino](molino.png) · [Horno](horno8.png) · [Feria local](feria8.png)

La generación usa la semilla guardada. El afluente es visual. El atlas de edificios distingue las seis etapas de vivienda y la panadería. Las pruebas de campaña usan reloj simulado y partidas locales de prueba. Quedan pendientes la clasificación en línea y la validación en dispositivos.

## Construcciones y producción hasta el nivel 10

[Atlas de construcciones](../../assets/buildings/farm.png) · [Indicadores](../../assets/buildings/production.png) · [Producción lista](produccion10.png) · [Pedido especial](entrega9.png) · [Cesta](cesta10.png) · [Puesto](puesto10.png) · [Finca con trofeo](nivel10.png)

Las construcciones usan diez celdas de 160 × 160 y los indicadores doce de 32 × 32. Ambos atlas usan píxel vecino más cercano, compresión sin pérdida y sin mipmaps. El orden de los indicadores es barrera, reloj, huevos, harina, pan, trofeo, maíz, aspas, fuego, tomates, confirmación y entrega. La capa de cultivos consulta las fechas guardadas y dibuja los indicadores sin regenerar el mapa.

La prueba de nivel 10 parte de los tres rábanos, simula esperas y restaura partidas en cada hito. Comprueba el cobro único, la venta adicional y las rutas a los 80 cultivos. Las capturas usan el reloj del equipo para visualizar lotes vencidos.

## Granjero B · 30 de diciembre de 2026

[Movimiento](../arte/granjero/movimiento.gif) · [Ficha](../arte/granjero/ficha.png) · [Rostros](rostros.png) · [Finca](nivel10.png)

El personaje aprobado sustituye al anterior en las 9 acciones y 8 direcciones, con seis peinados, sombrero y gorra. Pasaron tests.gd y las nueve pruebas de tests/, y assets y farm también a 1200 × 540, en macOS con Godot 4.5.1. Sin probar en teléfonos. El [retrato](retratos.png) tiene ocho expresiones y usa el mismo aspecto. En la finca cambia al subir de nivel, terminar obras, entregar, vender, talar o quedarse sin energía. La expresión de sueño está dibujada y sin uso, porque el juego no tiene final del día. Pendientes las piezas nuevas de vestuario.
