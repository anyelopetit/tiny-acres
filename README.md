# Tiny Acres

[Guía de arte y dimensiones](docs/GUIA_VISUAL.md) · [Prueba de escala](docs/qa-assets/escala.png)

Prototipo horizontal en Godot 4.5.1 estable, GDScript, renderizador Compatibility. Usar las plantillas estándar 4.5.1.stable de la misma versión. [Plan](PLAN_MVP.md) · [Referencias](docs/referencias) · [Issue de arranque](https://github.com/anyelopetit/tiny-acres/issues/1).

## Entrada y primera cosecha

El juego arranca en `boot.tscn`. La bienvenida permite omitir las tres tarjetas y entrar como invitado. En una finca nueva, el tutorial utiliza la campaña real y se reanuda desde el guardado. Se puede saltar sin perder lo conseguido. Las campañas anteriores siguen disponibles desde el menú.

[Capturas en Godot](docs/qa-assets/inicio) · [Configurar Google y Facebook y prompt para Claude](docs/ACTIVAR_OAUTH.md) · [Jugar en línea y avisos de cosecha](docs/JUGAR_EN_LINEA.md)

## Ejecutar en macOS

Desde la raíz, con el editor instalado en la caché local de desarrollo, ejecutar en zsh

```sh
G="$HOME/Library/Caches/tiny-acres/Godot.app/Contents/MacOS/Godot"
"$G" --version
"$G" --path .
```

En otras instalaciones ajustar G al ejecutable. También se puede importar project.godot desde el gestor de proyectos.

El menú crea una única finca. Nueva partida se deshabilita al crearla para proteger el progreso. Los ajustes se guardan al confirmar o suspender. El control de volumen actúa sobre el bus principal. La partida abre el tutorial de niveles 0 a 2. El taller permite probar el personaje y los sonidos.

## Archivos y pruebas

- La campaña de Nueva partida y Continuar usa `campaign.gd`. Todo el estado de juego, las órdenes, las consultas, el mapa y los precios proceden de `core/`. El archivo `user://farm.json` tiene respaldo `.bak`. Nueva partida pide confirmación antes de archivar la anterior como `.old`.
- Toca un brote para regar, una cosecha madura para recoger o el suelo libre para labrar. En Acciones puedes caminar, recargar en casa y elegir una herramienta de arrastre. Toca una parcela exterior para consultar su compra. Para construir, elige la pieza y toca la esquina del terreno. Revisa el giro antes de confirmar.
- La versión 0.2 conserva su propia partida y las reglas anteriores en `farm.gd` y `farming.gd`. Si existe, el menú muestra Partida de la versión 0.2, donde se puede abrir o pasar a la campaña con `convert.gd`. La conversión pide confirmación, archiva la campaña actual si la hay y no modifica la partida 0.2. Edificios y cultivos se recolocan en el mapa nuevo y los adornos quedan guardados. La feria local y las ofertas del puesto de la 0.2 no pasan.
- `terrain.gd` dibuja el terreno por sectores, también el bosque y el río que siguen fuera del mapa. `campaign.gd` detiene la cámara en lo comprable. No añadas dibujos casilla a casilla en `campaign.gd`: la prueba de campaña falla si se superan 400 llamadas de dibujo.
- Las secciones de progresión y velocidad de desarrollo más abajo describen la versión 0.2.
- game.gd aplica operaciones sobre el catálogo inicial catalog.json v1.
- store.gd alterna user://farm0 y user://farm1 con revisión y SHA-256 para detectar daños accidentales. Ante dos copias ilegibles se bloquea la escritura.
- `ui/goals.gd` decide la ayuda, el destino de cada objetivo y las novedades de cada nivel; `ui/signs.gd` dibuja los contadores del mapa. [Plan](PLAN_INTUITIVO.md) y prueba en `tests/guide.gd`.
- docs queda fuera de la importación del motor.

```sh
"$G" --headless --script core_tests/run.gd
"$G" --script tests/campaign.gd --quit-after 360
"$G" --script tests/production.gd --quit-after 360
"$G" --headless --script tests/convert.gd
"$G" --headless --script tests.gd --quit-after 60
"$G" --script tests.gd --quit-after 60
mkdir -p build/ios
"$G" --headless --export-pack Android build/test.pck
"$G" --headless --main-pack build/test.pck --quit
```

Exigir PASS y ausencia de errores de script. Las pruebas usan ranuras separadas y simulan la pausa. La prueba gráfica guarda una captura temporal en /tmp/tiny-acres-home.png.

## Exportación móvil

Configurar SDK de Android, JDK y firma de depuración en Godot. Para iOS usar macOS con Xcode y configurar el equipo de desarrollo en una copia local del preset si se requiere. No versionar credenciales. El identificador com.anyelopetit.tinyacres es provisional.

```sh
mkdir -p build/ios
GODOT="$G" tools/android.sh build/tiny.apk
GODOT="$G" tools/ios.sh
```

El paquete PCK acredita la carga de recursos. Para cerrar el issue probar cada plataforma sin red, crear partida, ajustar volumen y vibración, suspender, terminar el proceso, reabrir y verificar semilla y ajustes. Comprobar recortes de pantalla y orientación en ambos sentidos, además de recuperación en una partida desechable. Registrar dispositivo, sistema y versión.

## Velocidad de desarrollo

En el editor y en exportaciones de depuración, el botón morado de la barra superior alterna 1x, 10x y 100x. Acelera cultivos y energía mientras la finca está abierta, no las animaciones. No aparece en exportaciones release. El avance se guarda con la siguiente acción. Todo sistema nuevo con espera debe sumarse a skip() en farming.gd.

| Espera | 1x | 10x | 100x |
|---|---:|---:|---:|
| Rábano | 60 s | 6 s | 0,6 s |
| Zanahoria | 5 min | 30 s | 3 s |
| Trigo | 15 min | 90 s | 9 s |
| 1 de energía | 3 min | 18 s | 1,8 s |

## Taller de arte

Desde el menú abre **Taller de arte** para probar el paseo, el vestuario, la granja y los iconos. [Estado por paquete y pruebas](docs/qa-assets/ESTADO.md).

## Primera cosecha

En Nueva partida o Continuar, toca cada brote. Espera un minuto, recoge los tres rábanos y vende el lote en Mercado. Abre Misiones y reclama el nivel 1. Compra cinco semillas de zanahoria, selecciona la zanahoria en el botón de semillas y toca cinco parcelas vacías para sembrar. Vuelve a tocarlas para regar. Durante los cinco minutos de crecimiento toca los dos árboles y las dos rocas del claro izquierdo. Recoge las zanahorias, véndelas y reclama el nivel 2. La casa y la regadera recargan el agua gratis.

La prueba adicional usa un reloj simulado para los plazos y una escena real para el riego y la recarga de la partida.

~~~sh
"$G" --script tests/farm.gd --quit-after 120
"$G" --resolution 1200x540 --script tests/farm.gd --quit-after 120
~~~

## Niveles 2 a 4

En Construir mejora la casa y abre Pedidos. Entrega productos sin venderlos antes. Al completar C1 y un pedido, alcanza 60 XP y reclama el premio de Misiones para llegar al nivel 3 con 80 XP. En Construir → Terrenos y decoración elige un sector dorado y confirma la compra. Dentro del sector toca una casilla libre y confirma la colocación de cada cerca. Fabrica el hacha II y mantén tres cercas colocadas. Al llegar a 130 XP reclama el nivel 4. Se habilitan maíz, 24 espacios de cultivo y la obra de C2.

Desde la raíz, con G definido como arriba, ejecuta la prueba de campaña con gráficos.

~~~sh
"$G" --script tests/level4.gd --quit-after 180
~~~

## Mapa y niveles 5–6

Arrastra para desplazar la cámara. Usa dos dedos para ampliar o reducir, o la rueda del ratón sobre el mapa. Toca el retrato para volver al personaje y acercar la cámara a escala 1×. Toca suelo propio para caminar. Las rutas evitan edificios, árboles, rocas y cercas. Puedes inspeccionar todo el mundo y caminar dentro de los sectores adquiridos. Toca un sector colindante para consultar su precio desde el nivel 3.

En Construir, completa C2 y abre Gallinero. La construcción ocupa un solar reservado de 4 × 4, tarda tres minutos e incluye una gallina. Cada maíz recogido permite iniciar un lote de dos huevos. Vuelve tras 30 minutos para recogerlo. Los huevos se venden en el panel del gallinero. Con 235 XP y el primer lote, reclama 35 XP y 75 monedas en Misiones.

Al entrar al nivel 5, fabrica el pico II, posee dos sectores adicionales y completa tres pedidos nuevos. Los pedidos anteriores quedan en el historial. A partir de 395 XP reclama 45 XP y 100 monedas. El nivel 6 permite 40 cultivos, tomate y ampliar la casa a C3.

~~~sh
"$G" --script tests/world.gd --quit-after 190
"$G" --script tests/level6.gd --quit-after 190
~~~

## Niveles 6 a 8

En Construir, completa C3 y abre el molino al este. Cada tanda consume tres trigos y tarda diez minutos. Recoger la harina da 5 XP. Venderla por 80 monedas conserva el progreso. Con tres tandas y 620 XP, reclama el nivel 7.

Fabrica el hacha III por 160 monedas y diez piedras. Corta los dos troncos detrás de la casa por seis de energía cada uno y compra el tercer sector adicional. Con 935 XP, reclama el nivel 8.

C4 habilita el horno y la feria de práctica. El horno consume una harina y un huevo por pan en veinte minutos. Recogerlo da 8 XP y venderlo da 155 monedas. El contador de cuatro panes queda guardado. Con cuatro panes y 1.355 XP puedes reclamar el nivel 9. La feria local acepta diez entregas de un tomate por semana y se reinicia el lunes UTC según el reloj local. No se publican puntos.

Las partidas anteriores conservan el contenido de cada cultivo por índice. Cambia su posición para dejar espacio a los edificios. Si hay decoración previa en el solar del molino o del horno, guárdala en el baúl desde Terrenos antes de construir.

~~~sh
"$G" --script tests/level8.gd --quit-after 240
~~~

## Cierre local de la campaña

En el nivel 9, compra el cuarto sector adicional y entrega tres pedidos especiales en Misiones. Cada pedido consume dos panes, dos tomates y dos huevos y concede 795 monedas y 10 XP. Con 1.930 XP reclama 300 monedas y 120 XP para llegar al nivel 10.

En el nivel 10, mejora a C5 y construye el puesto. Puedes vender dos maíces o dos tomates cada 15 minutos. Entrega en Misiones cinco panes, cinco tomates y cinco maíces para obtener el trofeo y 500 monedas una sola vez. Puedes seguir jugando con 80 cultivos. La actualización guarda en el baúl las decoraciones que coincidan con nuevas reservas del terreno.

Para regenerar los atlas y ejecutar el recorrido completo con reloj simulado desde la raíz del proyecto, usa Node 24 y Godot 4.5.1.

~~~sh
"$G" --headless --script tools/buildings.gd
node tools/production.mjs
"$G" --headless --import
"$G" --script tests/level10.gd --quit-after 240
~~~
