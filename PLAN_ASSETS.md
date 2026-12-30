# Tiny Acres · Plan de creación e importación de assets

**MVP 0–10 · Godot 4.5.1 estable · GDScript · Android e iOS en horizontal**

[Plan de juego](PLAN_MVP.md) · [Ejecución y exportaciones](README.md) · [Issues](https://github.com/anyelopetit/tiny-acres/issues)

[Contrato visual vigente](docs/GUIA_VISUAL.md) · [Escala a 1×](docs/qa-assets/escala.png) · [Paleta](docs/Tiny-Acres.gpl)

## 1. Resultado y primer corte jugable

El objetivo es producir una biblioteca modular que permita cambiar un peinado, ampliar una casa o incorporar un cultivo sin redibujar el resto de la granja. La unidad de entrega es una pieza que se puede probar en el juego. Los fotogramas, tintes y combinaciones derivados se contabilizan aparte de los originales.

**Primer corte visual.** Abrir el menú con el logo elegido, crear un personaje, caminar junto a la cabaña, regar una planta y reconocer su cambio de estado. Probar esta secuencia antes de multiplicar las variantes.

- [ ] Crear el logo de la opción 5 con transparencia, un fondo sin controles, una fuente legible y el botón de madera en sus cuatro estados.
- [ ] Integrarlos en [la escena principal](main.tscn). Conservar Nueva partida, Continuar, Ajustes y el guardado actual. Sustituir gradualmente el dibujo provisional de [main.gd](main.gd).
- [ ] Probar un avatar con ropa, sombrero y regadera sobre una escena de 9 × 9 con una cabaña, un árbol y un rábano.
- [ ] Comparar el resultado con [el día 1](docs/referencias/dia-1.png) y [su interfaz](docs/referencias/interfaz-dia-1.png) a escala de juego. Corregir tamaño, perspectiva y contraste antes de ampliar el catálogo.

**Estado inicial.** El repositorio contiene seis referencias bajo docs/referencias, aisladas mediante docs/.gdignore. Incorporar allí la lámina de logos y la identidad visual v1.0 antes de producir la marca. Las rutas y recursos nuevos de este plan son propuestas de trabajo.

## 2. Contrato visual

La marca elegida es la **opción 5**. Conservar la parcela de tierra en rombo, las tres zanahorias, las cercas, las flores y el nombre en crema y dorado. El icono simplifica la parcela sin texto. La zanahoria funciona como símbolo pequeño.

| Color | HEX | Aplicación |
|---|---|---|
| Chocolate | #542D1B | Bordes y texto oscuro |
| Tierra | #99552D | Madera y suelo |
| Zanahoria | #F68A18 | Acentos y productos |
| Oro | #FFC445 | Premios y monedas |
| Verde | #73AD32 | Cultivos y acciones |
| Crema | #FFF2D5 | Fondos y texto claro |

Usar seis tonos fijos por material según el contrato visual. Mantener la iluminación arriba a la izquierda al reflejar sprites. Acompañar los colores de estado con forma, texto o icono.

| Familia | Medida de trabajo | Regla de alineación |
|---|---|---|
| Terreno | Rombo 64 × 32 px | Centro en (32,16), proporción 2:1 |
| Personaje | Silueta aproximada 32 × 48 en cuadro 64 × 64 | Pies en (32,54) en todas las capas |
| Herramienta | Cuadro independiente si sobresale | Anclaje en muñeca y punto de impacto |
| Edificio | Huella lógica en casillas | Puerta y base separadas del techo |
| Iconos | 16, 32 y 64 px | Revisar cada silueta al tamaño final |
| Retrato | 96 × 96 px | Misma selección de aspecto que el avatar |
| Icono de app | Maestro cuadrado de 1.024 × 1.024 px | Probar recortes adaptativos y versión opaca para iOS |
| Interfaz | Base 960 × 540 con expansión | Áreas seguras y objetivos táctiles de al menos 48 unidades |

Usar bordes nítidos, coordenadas enteras y transparencia limpia. Separar sombras del cuerpo cuando cambie la pose. Evitar texto horneado en botones y paneles. Validar tildes, ñ, signos de apertura y números en ambas fuentes. El logotipo es una excepción al texto dinámico.

## 3. Organización y trazabilidad

~~~text
docs/
  .gdignore
  referencias/              conceptos y comparaciones
  art-source/               editables, paletas, pistas originales y recetas
  licencias/                autoría, permisos y atribuciones
  qa-assets/                capturas e informes por paquete
assets/
  branding/  fonts/  ui/    recursos finales de marca e interfaz
  characters/               cuerpo, pelo, rostro, ropa, herramientas y poses
  terrain/  vegetation/     atlas, TileSet y obstáculos
  buildings/  decorations/  módulos, recetas y objetos
  crops/  animals/  items/   estados e iconos
  effects/  audio/          partículas, ambientes, música y efectos
catalogs/                   recursos .tres por familia
~~~

Conservar [catalog.json](catalog.json) para la simulación inicial. Los catálogos de arte propuestos resuelven identificadores de juego a recursos visuales. Al guardar, persistir IDs estables, nunca coordenadas de atlas. Si se sustituye una pieza, conservar el ID y subir su revisión. Prever una alternativa visual para partidas antiguas sin borrar su selección.

**Convención.** Nombres en inglés, minúsculas ASCII y guiones bajos. Ejemplos: `hair_bob_02`, `house_c2_roof`, `crop_carrot_ripe`. Usar rutas relativas al proyecto y respetar mayúsculas. Registrar por entrada el issue, responsable, origen, licencia, fuente editable, recurso final, dimensiones, pivote, dependencias, versión y estado.

Ejemplo de ficha de producción para una capa de caminata. El JSON ilustra los campos de documentación. En Godot la referencia final puede vivir en un Resource tipado con su archivo .tres.

~~~json
{
  "id": "body_base_walk",
  "revision": 1,
  "issue": 2,
  "status": "planned",
  "source": "docs/art-source/characters/body_base_walk.aseprite",
  "runtime": "res://assets/characters/body_base_walk.png",
  "frame_px": [64, 64],
  "pivot_px": [32, 54],
  "columns": 8,
  "rows": ["e", "se", "s", "sw", "w", "nw", "n", "ne"],
  "atlas_px": [512, 512],
  "rights": "pending"
}
~~~

**Estados.** Planificado → boceto → aprobado visualmente → exportado → importado → integrado → validado. Una licencia pendiente bloquea la distribución de la pieza. Conservar editables y atribuciones. Mantener los avisos exigidos también en la app cuando corresponda.

## 4. Paquetes de producción

Los paquetes siguen dependencias artísticas. Un issue puede consumir varios. Cada fila describe el mínimo que debe poder demostrarse antes de pasar al siguiente lote.

| Paquete | Issues | Producción | Prueba de salida |
|---|---|---|---|
| P01 · Marca y menú | #1 | Logo principal, horizontal y monocromo, icono, zanahoria, fondo, carga, fuentes de títulos y texto, botón base | Abrir el menú y cambiar ajustes en dos proporciones de pantalla |
| P02 · Cuerpo y movimiento | #2 | Piezas anatómicas, sombra, anclajes, cinco vistas maestras y tres derivadas | Recorrer un octágono, girar y parar sin saltos |
| P03 · Personalización | #3 | 6 pieles, 6 cortes × 8 colores, 3 ojos × 4 iris, 3 bocas, 4 camisas × 6, 3 partes inferiores × 5, 2 zapatos × 4, dos sombreros opcionales | Editar, cancelar, confirmar y reabrir con retrato coherente |
| P04 · Mundo | #4, #10 | Césped, tierra, suelo labrado y húmedo, caminos, río, orillas, desniveles, pinos, robles, abedules, árboles rosados, maleza, rocas, tocones y troncos | Probar bordes, selección, recursos retirables y oclusión en el mapa 64 × 64 |
| P05 · Vivienda | #4, #9 | C0 primero, después módulos y recetas C1–C5, andamios, sombra y mejoras | Superponer seis etapas en la misma posición y comprobar la puerta |
| P06 · Interfaz y economía | #5, #7, #8 | HUD, mochila, XP, monedas, energía, tienda, misiones, cantidades, avisos, estados vacíos y bloqueo | Completar el tutorial hasta nivel 2 sin ambigüedad entre precio, saldo y recompensa |
| P07 · Agricultura | #6–#8, #10–#13 | Hachas I–III, picos I–II, azada, regadera, semillas, cinco cultivos, fibra, madera, piedra, huevos, harina y pan | Cultivar, cosechar, transformar y vender sin confundir inventario con suelo |
| P08 · Producción y animales | #9–#13 | Banco, gallinero, gallina, molino, horno y puesto de mercado | Distinguir obra, reposo, trabajo y lote listo tras reabrir |
| P09 · Construcción y decoración | #10, #13 | Caminos, cercas conectables, flores, banco, fuente, huella, giro y puerta | Colocar, rechazar una salida bloqueada, reubicar y guardar |
| P10 · Social | #14–#17 | Sincronización, solicitudes, amigos, anfitrión ausente, riego, insignias, trofeo y clasificación | Dos cuentas distinguen visita, ayuda usada y premio recibido |
| P11 · Sonido y efectos | #1–#18 | Interacciones, acciones agrícolas, partículas, ambiente y música original según la escena | Comprobar silencio, volumen, movimiento reducido y rendimiento en finca completa |

**Secuencia recomendada.** P01 → muestra de P02–P05 → P06 y P07 para el tutorial → ampliar P05 y P07 por nivel junto con P08 y P09 → P10. Integrar P11 en cada entrega. Reservar el cierre del #18 para la verificación integral.

El alcance sigue [PLAN_MVP.md](PLAN_MVP.md). Establo, vacas, invernadero, puente, interiores sociales y estaciones quedan como referencias de expansión. [La evolución](docs/referencias/evolucion.png) y [el día 365](docs/referencias/interfaz-dia-365.png) orientan la composición futura.

## 5. Creación por familia

### Personaje y accesorios

1. Diseñar frente, espalda, perfil derecho y tres cuartos frontal y posterior derechos. Marcar cuello, hombros, muñecas, cadera y botas. Mantener idéntico lienzo en todas las capas.
2. Generar reflejos y corregir luz, flequillo, herramienta y mano dominante. Orden de filas E, SE, S, SO, O, NO, N, NE. Cada columna avanza un cuadro. Exportar una hoja por acción y capa sin recortar transparencias.
3. Producir reposo de 4 cuadros, caminar 8, talar, picar y cavar 6 cada una, sembrar y recoger 5 cada una, regar 8 y saludar 6. Resultado de 54 poses × 8 direcciones = 432 salidas por conjunto completo. Reutilizar partes estáticas.
4. Sincronizar todas las capas con una fase común. En la caminata avanzar por distancia. En herramientas marcar contacto desde cuadro cero con índice 3 para impactos, 2 para semillas y recogida, y 3–5 para agua. La simulación valida una sola operación.
5. Separar pelo posterior, flequillo y variante de sombrero. Usar máscaras de índices sin pérdidas y paletas de tres tonos. Validar el mismo color en manos y rostro. Probar pelo largo, sombrero y herramienta en cada vista.

### Mundo y arquitectura

- Dibujar primero un rombo de prueba. Crear superficies planas, variantes y transiciones en un atlas. Configurar TileSet isométrico y capas independientes de suelo, caminos y detalles. Usar escenas para obstáculos interactivos y edificios.
- Separar base, copa y sombra para evitar que el personaje desaparezca. Variar vegetación mediante la semilla del mundo. Mantener la colisión y los rendimientos en datos de juego.
- Construir fachadas por piezas repetibles de pared, esquina, puerta, ventana, techo y cumbrera. Añadir chimenea, porche, balcón y galería por etapa. Fijar puerta (31,32), salida (31,33) y solar de 9 × 9.
- Probar C0 y C1 de 3 × 3, C2 de 5 × 4, C3 de 5 × 5, C4 de 7 × 5 y C5 de 7 × 6. El tejado puede sobresalir sin agrandar la colisión. Mostrar andamios durante la obra.
- Construir variantes de cerca por máscara de cuatro vecinos, hasta 16 combinaciones. Reutilizar contorno y sombreado para previsualizar. Acompañar el color de error con un símbolo y el motivo del bloqueo.

### Cultivos, edificios y animales

Separar semilla, brote, crecimiento inicial, crecimiento avanzado y madurez del producto de inventario. Para rábano, zanahoria, trigo, maíz y tomate son 25 estados de suelo y 5 productos, más los paquetes de semillas. Obtener el estado visual a partir del tiempo de simulación. El suelo húmedo y el aviso de riego son capas compartidas.

Animar aspas, humo y banderas por separado. Usar un indicador común de producto listo. Probar una gallina con cuatro orientaciones visuales y ciclos de reposo, paseo, comida, sueño, puesta y aleteo. La puesta visual no genera huevos adicionales.

### Interfaz y sonido

Crear un Theme común, paneles NinePatchRect y estilos de botón normal, pulsado, enfocado y deshabilitado. Definir márgenes de corte sin estirar bordes. Verde para acción, oro para recompensa, azul para social, rojo para cierre, gris para bloqueo. Revisar [los cuatro menús](docs/referencias/menus.png) con nombres largos y cifras de miles.

Preparar sonidos breves originales en WAV para botones, pasos, herramientas, monedas y recompensas. Usar OGG Vorbis para ambiente y música original en bucle. Separar buses de música, ambiente y efectos bajo Master. Evitar duplicaciones al reanudar. Compartir partículas de polvo, hojas, agua y destellos. Reducir movimiento sin ocultar avisos de éxito o error.

## 6. Importación reproducible en Godot

1. **Revisar el original.** Confirmar autoría, paleta, escala, transparencia y pivote. Una lámina conceptual sirve de guía. Redibujar el sprite limpio cuando incluya fondo, interfaz o perspectiva incompatible.
2. **Exportar.** Guardar el editable en docs/art-source y el recurso final en assets. PNG RGBA a tamaño nativo, sin interpolación. En hojas regulares desactivar el recorte automático de celdas. Para atlas empaquetados documentar margen y separación y replicar bordes si aparece contaminación entre regiones.
3. **Importar una muestra.** Abrir el proyecto en Godot 4.5.1 y seleccionar el recurso en FileSystem. Revisar Import, aplicar el perfil de la tabla y pulsar Reimport. Comparar el original y el nodo renderizado sobre fondo claro y oscuro.
4. **Conectar.** Crear el recurso de Godot, asignarlo a su escena y registrar su ID. Para colecciones usar referencias explícitas a recursos importados. Si se añaden catálogos JSON, actualizar y verificar los filtros de ambos perfiles en [export_presets.cfg](export_presets.cfg), que hoy incluyen explícitamente catalog.json.
5. **Repetir.** Reimportar la misma fuente y comprobar que conserva regiones, pivotes y enlaces. Versionar los archivos .import y .uid correspondientes junto al recurso. Excluir la caché .godot y los builds. Mover recursos referenciados desde el editor y revisar dependencias.
6. **Exportar y medir.** Validar que ambas plataformas encuentran el contenido en el paquete y que los originales editables, referencias y pruebas quedan fuera. Probar el resultado instalado por separado.

| Tipo | Perfil de partida | Integración y prueba |
|---|---|---|
| Pixel art y UI | Texture2D, compresión sin pérdida, mipmaps desactivados | Filtrado Nearest en proyecto o CanvasItem. Comprobar bordes al desplazar y alejar |
| Máscaras de paleta | Datos sin pérdidas, sin mipmaps ni interpolación | Comparar índices exactos en shader y aislar tonos de piel |
| Animación | Cuadros uniformes, mismo origen | SpriteFrames o regiones de atlas sincronizadas por una fase compartida |
| Terreno | Atlas 64 × 32 por celda de suelo | TileSet y TileMapLayer. Probar uniones, esquinas y límites |
| Fuentes | Bitmap o fuente pixel con permiso de redistribución | Theme a tamaños enteros. Verificar caracteres españoles |
| Audio | WAV corto sin bucle, OGG largo con bucle cuando aplique | AudioStreamPlayer, rutas de bus y vuelta del bucle sin clic |
| Iconos de plataforma | Variantes derivadas del maestro | Asignar en configuración y presets. Verificar recortes en lanzadores reales |

El proyecto usa Compatibility y filtro predeterminado 0. Comprobar las excepciones por nodo. Para zoom lejano comparar una variante simplificada si aparece parpadeo. Empezar con atlas por familia de hasta 2.048 × 2.048 y medir antes de ampliarlos. Una textura RGBA8 de ese tamaño ocupa 16 MiB sin mipmaps aunque el PNG sea pequeño.

## 7. Pruebas, responsables y cierre

**Arte** entrega editable, exportación, licencia y comparación. **Cliente** implementa importación, catálogo, escenas y perfiles. **Diseño** revisa legibilidad y coherencia con los niveles. **QA** registra versión, dispositivo, evidencia y defectos. Una persona puede cubrir los cuatro roles.

Comandos desde la raíz del repositorio en macOS, con el ejecutable local del README. Ejecutarlos al integrar cada paquete. Usar un directorio temporal distinto para conservar resultados anteriores.

~~~sh
G="$HOME/Library/Caches/tiny-acres/Godot.app/Contents/MacOS/Godot"
OUT="$(mktemp -d)"
"$G" --version
"$G" --headless --path . --import
"$G" --headless --script tests.gd --quit-after 60
"$G" --path .
for preset in Android iOS; do
  "$G" --headless --export-pack "$preset" "$OUT/$preset.pck" || break
  "$G" --headless --main-pack "$OUT/$preset.pck" --quit || break
done
~~~

Cerrar la ventana después de la revisión interactiva para continuar. Exigir PASS en la suite actual y revisar errores de importación, referencias y carga. La suite actual cubre menú y persistencia. Añadir comprobaciones de arte al integrar las piezas. Los PCK prueban recursos, no instalación móvil.

### Lista de aceptación por paquete

- [ ] Todos los IDs son únicos y las rutas respetan mayúsculas. Cada licencia está registrada. Ninguna escena depende de docs o de una ruta local absoluta.
- [ ] Verificar por código dimensiones, divisibilidad del atlas, filas, columnas, pivotes, fotogramas y recursos ausentes. Probar una ficha inválida y el recurso alternativo.
- [ ] Abrir una partida previa y una nueva. Confirmar que el aspecto y la finca sobreviven a guardar, salir, reabrir y reimportar.
- [ ] Adjuntar capturas de las tres escalas con cámara fija, formato 16:9 y pantalla alargada. Para movimiento incluir un ciclo completo y comprobar que no hay saltos ni recortes.
- [ ] Verificar en Android e iOS áreas seguras, controles, sonido, pausa y reanudación. Registrar los dispositivos no probados.
- [ ] En la finca de máxima ocupación medir 30 FPS sostenidos, memoria objetivo inferior a 250 MB y descarga objetivo inferior a 100 MB. Registrar la diferencia frente al paquete anterior.
- [ ] Guardar evidencias en docs/qa-assets por paquete y registrar por separado pruebas superadas, fallidas y pendientes. Repetir con niveles 0, 3, 6 y 10 para el cierre del MVP.
