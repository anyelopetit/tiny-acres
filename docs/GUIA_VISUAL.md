# Tiny Acres · Escala y dirección de arte

[Identidad de marca](referencias/identidad.png) · [Evolución aprobada](referencias/evolucion.png) · [Lámina renderizada](qa-assets/escala.png) · [Paleta GPL](Tiny-Acres.gpl)

La lámina de identidad fija la escala del granjero y el rombo. Las demás medidas son decisiones de esta versión y se revisan junto a esas dos referencias. El código de medidas y color está en [visual.gd](../catalogs/visual.gd).

## 1. Cómo medir una pieza

1. Dibujar a tamaño final con el zoom del mundo en 1×. Un píxel del dibujo ocupa una unidad del mundo. El zoom afecta al conjunto. A 0,66× algunos píxeles se pierden por muestreo y a 2× cada píxel ocupa dos unidades por eje. No prometer equivalencia con un píxel físico del teléfono.
2. Usar el rombo 64 × 32 con centro (32,16). Para desplazamientos de casilla u,v desde el origen, X = 32(u − v) e Y = 16(u + v). El eje oblicuo sube o baja un píxel por cada dos horizontales. Mantener verticales rectas y paralelas. Sin perspectiva ni punto de fuga.
3. Separar lienzo, silueta visible, ancla de suelo y huella lógica. La caja que encierra una huella de a × b mide 32(a+b) por 16(a+b) en el suelo. El dibujo puede sobresalir verticalmente. Nunca deducir la colisión del rectángulo transparente.
4. Usar como regla humana H = 48 px de altura nominal. Un sombrero puede sobresalir del cuerpo. Para una pieza nueva, dibujar primero la puerta, el mango o el asiento al lado del granjero. Puerta de paso propuesta de 24–32 × 44–52 px, cerca de 16–22 px de alto y banco con asiento a 13–16 px del suelo. Estos objetivos quedan para el siguiente redibujo de detalle. Las casas actuales son miniaturas y sus puertas son simbólicas.
5. Comprobar a 1× y en el encuadre inicial 0,66×. En móvil ampliar el área de selección o acercar la cámara cuando dos objetos estén próximos. Evitar agrandar el dibujo aislado para facilitar el toque.

## 2. Contrato por familia

| Pieza | Lienzo por cuadro | Ancla local | Huella y tamaño |
|---|---|---|---|
| Granjero | 64 × 64 | 32,54 | 1 casilla. Cuerpo objetivo 32 × 48. Los accesorios comparten el pivote |
| Cultivo | 32 × 32 | 16,28 | 1 casilla. Cinco especies y seis estados |
| Árbol | 96 × 96 | 48,88 | 1 casilla de tronco. Tres tallas dibujadas. Copas de 38 a 70 px antes del borde |
| Roca, tronco, tocón, arbusto | 96 × 96 | 48,88 | 1 casilla. La silueta depende de la variante |
| Gallina | 32 × 32 | Base del corral | Cuatro vistas de seis cuadros de picoteo. En movimiento reducido mantiene la primera pose |
| Edificios | 224 × 224 | 112,200 | Ver tabla. El ancla indica el apoyo visual, separado de la puerta interactiva |
| Indicadores | 32 × 32 | Centro | Capa informativa sin colisión |

| Modelo | Huella | Ancho sin el borde exterior | Señal visual |
|---|---|---:|---|
| C0 | 3 × 3 | 94 | Cabaña |
| C1 | 3 × 3 | 110 | Porche |
| C2 | 5 × 4 | 136 | Ala lateral |
| C3 | 5 × 5 | 148 | Ventanas de buhardilla |
| C4 | 7 × 5 | 166 | Segundo piso y balcón |
| C5 | 7 × 6 | 198 | Dos tejados y galería |
| Gallinero | 4 × 4 | 104 | Rampa y gallina |
| Molino | 5 × 5 | 128 | Aspas |
| Panadería | 4 × 4 | 98 | Horno y chimenea. Dos casillas de acceso en el borde este |
| Puesto | 3 × 3 | 94 | Toldo y cajas |

La casa se dibuja 50 px sobre el origen del jugador. La posición de los pies determina la navegación. Mantener libre la zona entre la puerta y el sombrero. En la revisión de C5 comprobar el paso desde la entrada del horno hacia el huerto norte.

## 3. Color y luz

- Luz superior izquierda. Iluminar techos, hombro izquierdo y cara superior de las hojas. Proyectar la sombra hacia abajo y a la derecha. Al invertir la orientación, redibujar los brillos.
- Borde exterior de un píxel con vecindad ortogonal. Chocolate #542D1B para arquitectura y piedra, verde #204539 para vegetación. Sin negro ni suavizado. Evitar doblar las líneas en uniones interiores.
- Seis tonos disponibles por material, de oscuro a claro. Reservar el primero para profundidad y el último para brillo. Un objeto pequeño puede usar un subconjunto. La paleta conserva chocolate, tierra, zanahoria, oro, verde y crema de la marca.
- La paleta y la transparencia binaria se exigen en los tres atlas nuevos. La conversión usa el color más cercano de la paleta completa. La revisión manual debe detectar cruces entre materiales. Los tintes del avatar, los iconos de interfaz, los efectos de agua y los assets del taller aún requieren una pasada separada. Los colores clave en las capas del personaje alimentan el shader de vestuario.
- Árboles y construcciones parten del arte existente. El generador uniforma el tamaño y el color. No corrige automáticamente la perspectiva, líneas interiores gruesas ni brillos mal orientados.

## 4. Flujo de trabajo y validación

Conservar los originales. Editar los generadores y regenerar solo la familia afectada. Desde la raíz, con Godot 4.5.1 en G, y Python 3 con Pillow disponible, ejecutar los pasos necesarios.

~~~sh
python3 tools/granjero.py
"$G" --headless --import
"$G" --headless --script tools/buildings.gd --quit-after 3
"$G" --headless --import
"$G" --headless --script tools/pradera.gd
"$G" --headless --script tools/visual.gd --quit-after 3
"$G" --headless --import
"$G" --script tests/maqueta.gd --quit-after 60
"$G" --script tests/visual.gd --quit-after 30
"$G" --script tests/world.gd --quit-after 140
"$G" --script tests/level10.gd --quit-after 240
~~~

La [maqueta de 12 × 12](arte/granjero/maqueta.png) combina los sprites del juego a 1×. La pradera usa una textura repetible de 512 × 512 en coordenadas del mundo. Los surcos ocupan dos rombos de 64 × 32, seco arriba y regado abajo. Comprobar la diferencia de luminosidad a 0,66× y a 1×.

La prueba visual inspecciona 88 celdas, márgenes, dimensiones y anclas de edificios y vegetación, borde exterior, colores y transparencia. También verifica el apoyo vertical del calzado en 432 fotogramas. Comprobar los registros completos, ya que una aserción fallida de Godot puede coexistir con un mensaje de éxito.

Revisar [inicio](qa-assets/dia1.png), [nivel 10](qa-assets/nivel10.png) y [escala](qa-assets/escala.png). Esta última es determinista. Usarla para detectar cambios de proporción, sin aprobar automáticamente una referencia nueva. Para el mapa, fijar semilla, cámara, reloj y versión del motor antes de comparar píxeles. La vista del tutorial usa una semilla nueva. Verificar manualmente el reconocimiento de las ocho vistas, lectura al soltar el zoom, ausencia de parpadeo, profundidad y contraste de estados.

### Granjero

Diseño aprobado: propuesta B, en [conceptos/granjero](arte/conceptos/granjero/README.md). Los maestros ilustrados están en [maestros/granjero](arte/maestros/granjero): el cuerpo calvo en cinco vistas y una lámina por peinado o sombrero, dibujada encima de ese cuerpo. tools/granjero.py los reduce a la rejilla de 64 × 64, compone las 432 celdas, refleja tres vistas y recalcula la luz después de reflejar.

- Con sombrero mide 48 px de alto y 32 de ancho. La coronilla del cráneo está en y = 11 y los pies acaban en la fila 53.
- head.png tiene 21 columnas: seis peinados, una vacía, paja, gorra, los seis peinados bajo la paja y los seis bajo la gorra. Los doce valores de aspecto no cambian, así que las partidas guardadas siguen valiendo.
- Cada tinte tiene contorno, sombra, base y brillo en assets/characters/dyes.gdshader. La cara se dibuja en avatar.gd.
- El balanceo de la cabeza está en BOB, dentro de avatar.gd, y tiene que coincidir con el generador. Lo comprueba tests/faces.gd.
- Para añadir un peinado: dibujar su lámina sobre base.png con el cabello en verde croma, añadirlo al final de STYLES y ampliar las columnas en avatar.gd, catalogs/art.gd y tests/faces.gd.

### Retrato

El busto usa los mismos doce valores que el granjero. Se dibuja en 64 × 64 y se amplía por enteros a 128 o 256. Los maestros están en [maestros/retrato](arte/maestros/retrato) y tools/granjero.py genera bust.png, con las mismas columnas que head.png, y faces.png, con una columna por expresión. Las expresiones se editan como texto en MOODS. En portrait.gd, feel() cambia la expresión. Ver [retratos](qa-assets/retratos.png).

Revisar [ficha](arte/granjero/ficha.png), [movimiento](arte/granjero/movimiento.gif) y [rostros](qa-assets/rostros.png) después de cada cambio.

## 5. Herramientas evaluadas

| Proyecto | Uso recomendado | Condición de adopción |
|---|---|---|
| [Pixelorama](https://github.com/Orama-Interactive/Pixelorama) | Edición manual con paleta propia y rejilla isométrica | Primera opción para retocar siluetas y puertas en capas. Exportar PNG a 1× y comprobar el atlas |
| [Agent Sprite Forge](https://github.com/0x0funky/agent-sprite-forge) | Variaciones del personaje maestro y ocho orientaciones | Ensayar una sola acción y comprobar pivotes, paleta, derechos de salida y consistencia antes de sustituir dibujos |
| [Pixelmatch](https://github.com/mapbox/pixelmatch) | Comparar capturas PNG y producir una imagen de diferencias | Empezar por la lámina determinista. La cantidad de píxeles distintos debe revisarse junto con la imagen |
| [Aseprite Wizard](https://github.com/viniciusgerevini/godot-aseprite-wizard) | Importar animaciones y capas a Godot | Solo si el equipo adopta Aseprite. Preservar tintes, anclas y orden de orientaciones |
| [GUT](https://github.com/bitwes/Gut) | Organizar pruebas GDScript por grupos | Útil al crecer la suite. Hoy bastan los scripts SceneTree del proyecto |

Estas referencias no añaden dependencias al juego. Mantener el arte del proyecto como fuente de identidad. Evaluar cualquier generador externo en una carpeta de pruebas y conservar procedencia, licencias, versión y coste de la generación.

