# Tiny Acres · Plan de desarrollo del MVP, niveles 0–10

**Documento de diseño y producción · Versión 0.1**  
Android e iOS en horizontal · Godot 4 y GDScript propuestos · Pixel art isométrico 2:1

## 1. Qué debe demostrar la primera versión

El jugador crea un avatar reconocible, hereda una cabaña en un claro de 5 × 5 y elige hacia dónde crecer. Al llegar al nivel 10 puede enseñar a un amigo una finca que diseñó personalmente, transformar parte de la cosecha en pan y participar en una feria semanal. La primera decisión económica importante será invertir en más tierra o ahorrar para mejorar la casa.

**Entradas.** Conceptos aprobables de Tiny Acres, combinación de arte A y B, cámara alejada, comparación de cuatro épocas y menús horizontales. Las imágenes son referencias de composición. Cada pieza jugable se producirá por separado. El día 365 representa una dirección artística a largo plazo. El calendario y el nivel son independientes.

**Alcance propuesto.** Una partida local completa 0–10 y una beta conectada con amigos por código, visitas asincrónicas, ayuda y competición. La granja funciona sin conexión. La clasificación requiere conexión. Sin compras reales, anuncios ni obligación de invitar a nadie.

**Responsables por función.** Diseño mantiene las tablas y acepta el ritmo. Arte entrega capas, paletas y animaciones. Cliente implementa controles, simulación y guardado. Backend mantiene las operaciones compartidas. QA comprueba partidas y dispositivos. Una persona puede cubrir varios roles.

**Prueba de éxito.** Completar dos partidas con la misma semilla y distribuciones distintas, sin compras, regalos ni intervención manual sobre los datos. Mostrar una visita desde otra cuenta y una feria que cierre una sola vez. Conservar ambos guardados después de actualizar la aplicación.

## 2. Primer entregable · Personaje procedural

### 2.1 Escala y dirección artística

- Dibujar a resolución nativa, sin suavizado ni filtros borrosos. Base de suelo de 64 × 32 px en rombo. Personaje de unos 32 × 48 px dentro de un lienzo transparente de 64 × 64 con pivote en los pies (32, 54). Herramientas largas en capa independiente.
- Usar siluetas simples, bordes oscuros coloreados, tres tonos por material y luz desde arriba a la izquierda. Mantener legibles el sombrero y la ropa al alejar la cámara.
- Empezar con una escena de prueba de 9 × 9, una puerta, una cerca y un árbol. Validar altura, oclusión, sombra y velocidad antes de dibujar el resto del catálogo.

### 2.2 Ocho direcciones respecto a la pantalla

En pantalla, X crece hacia la derecha e Y hacia abajo. Convertir el vector de desplazamiento proyectado en ángulo con atan2(y,x), redondear al múltiplo de 45° más cercano y conservar la última orientación al detenerse. Aplicar 5° de histéresis para evitar parpadeos en los límites.

| Índice | Dirección | Ángulo | Vista y tratamiento |
|---|---|---|---|
| 0 | E → | 0° | Perfil derecho |
| 1 | SE ↘ | 45° | Tres cuartos frontal derecho |
| 2 | S ↓ | 90° | Frente |
| 3 | SO ↙ | 135° | Reflejo de SE con correcciones |
| 4 | O ← | 180° | Reflejo de E con correcciones |
| 5 | NO ↖ | 225° | Reflejo de NE con correcciones |
| 6 | N ↑ | 270° | Espalda |
| 7 | NE ↗ | 315° | Tres cuartos posterior derecho |

Crear cinco vistas maestras. Generar tres por reflexión de las piezas simétricas. Corregir a mano la mano dominante, el flequillo, las insignias, la luz y el asa de la regadera. El texto y las sombras nunca se reflejan en bloque.

### 2.3 Generador de movimiento

1. Dibujar piezas de cabeza, torso, brazos, manos, piernas y botas. Definir anclajes enteros en cuello, hombros, cadera, muñecas, pies y agarre por vista.
2. Guardar poses clave como desplazamientos en píxeles y variantes de sprite. Generar poses intermedias en una herramienta de editor. Redondear al píxel final y evitar rotar el bitmap completo.
3. Para caminar, usar ocho cuadros por ciclo. Cuadros 0 y 4 de contacto con pie opuesto, 1 y 5 de apoyo bajo, 2 y 6 de paso central, 3 y 7 de impulso. Cabeza y torso oscilan como máximo 1–2 px. Brazo y pierna contraria avanzan juntos.
4. Calcular fase como distancia recorrida en el suelo dividida por longitud de zancada, módulo 1. Probar 1,6 casillas por ciclo a 2 casillas/s, equivalente a 10 cuadros/s. Normalizar el movimiento en el plano del suelo. Al chocar, la fase se detiene. Al girar, se conserva.
5. Generar un atlas por pieza, con filas por dirección y columnas por cuadro. Compartir atlas y datos de pose entre avatares. Componer solo las capas visibles. Evitar generar una textura por combinación de ropa.
6. Renderizar una hoja de revisión con las ocho filas y un bucle sobre suelo cuadriculado. Corregir pies que patinen, píxeles sueltos, recortes y saltos del pivote.

| Estado | Cuadros por dirección | Disparador o evento |
|---|---:|---|
| Reposo | 4 | Respiración, parpadeo ocasional |
| Caminar | 8 | Distancia real |
| Talar / picar / cavar | 6 por acción | Impacto en cuadro 3 |
| Sembrar / recoger | 5 por acción | Contacto en cuadro 2 |
| Regar | 8 | Agua en cuadros 3–5, un único gasto |
| Saludar | 6 | Visita o gesto manual |

Son 54 poses por dirección, 432 salidas por conjunto completo. Reutilizar piernas y cuerpo cuando coincidan. Los cuadros se numeran desde cero. Cada acción valida alcance, herramienta, saldo y objetivo al impactar. Una interrupción previa no cobra. Reanudar después del impacto no duplica el resultado.

**Aceptación.** Recorrer un octágono, girar mientras se camina, pasar detrás de la casa y usar cada herramienta en las ocho vistas. Verificar ambas manos y que la acción coincide con la casilla resaltada.

## 3. Personalización modular

| Capa | Catálogo inicial propuesto | Regla |
|---|---|---|
| Piel | 6 tonos | Misma rampa para cara, cuello y manos |
| Rostro | 3 ojos, 3 bocas, 4 colores de iris | Ocultar rasgos al mirar hacia atrás |
| Cabello | 6 cortes y 8 colores | Separar nuca, volumen y flequillo |
| Camisa | 4 modelos, 6 colores | Mangas siguen los brazos |
| Parte inferior | 3 modelos, 5 colores | Ajustar al paso de cada pierna |
| Calzado | 2 modelos, 4 colores | Mantener contacto con suelo |
| Accesorios | Sin accesorio, sombrero de paja, gorra | Variante de cabello bajo sombrero |

**Orden base.** Sombra → pelo posterior → brazo lejano → piernas y botas → torso y ropa → cabeza y cara → flequillo → gorro → brazo cercano y herramienta. Una tabla por orientación intercambia el orden de manos, herramienta y torso cuando se mira al norte.

Usar máscaras de color indexadas con sombra, base y brillo. Al cambiar el tono, sustituir la rampa entera. Probar contraste de todas las pieles con pelo claro y oscuro. Sin restricciones por género. El retrato del HUD utiliza la misma selección.

**Flujo.** Nombre → aspecto → giro de 45° y vista caminando → confirmar → primera parcela. Permitir aleatorizar con semilla, bloquear rasgos elegidos, cancelar y editar gratis desde la casa. Guardar identificadores estables y versión, por ejemplo `hair_bob_02`, `hair_amber`, `skin_04`. Si falta una pieza, mostrar una alternativa y conservar la selección original.

**Prueba.** Generar automáticamente muestras por pares de prendas, ocho vistas por muestra y casos extremos de sombrero, pelo largo, herramienta y piel. Comparar retrato, partida, visita y recarga. Aprobar el sistema antes de ampliar el catálogo.

## 4. Casa principal incremental

Reservar desde el inicio un solar central de 9 × 9. El anclaje de la puerta permanece en (31,32) y su salida en (31,33). Para ancho impar w y fondo h, ocupar desde x = 31 − (w−1)/2 hasta 31 + (w−1)/2, y desde 33−h hasta 32. El techo puede sobresalir visualmente sin bloquear casillas adicionales.

| Etapa | Nivel mínimo | Huella | Cambio visible | Monedas / madera / piedra | Obra | Desbloquea |
|---|---:|---|---|---|---|---|
| C0 | 0 | 3×3 | Cabaña, puerta, ventana | Inicial | — | Baúl y vestuario |
| C1 | 2 | 3×3 | Tejas, chimenea, pintura | 80 / 8 / 4 | 1 min | Cercas y banco de trabajo |
| C2 | 4 | 5×4 | Ala lateral, porche | 250 / 20 / 10 | 5 min | Gallinero |
| C3 | 6 | 5×5 | Despensa, dos ventanas | 600 / 35 / 20 | 15 min | Molino |
| C4 | 8 | 7×5 | Segundo piso, balcón | 1.200 / 55 / 35 | 45 min | Horno y feria |
| C5 | 10 | 7×6 | Tejado doble y galería | 2.400 / 80 / 50 | 90 min | Puesto propio y trofeo |

### Generación por módulos

- Preparar esquinas, paños repetibles de pared, puerta, ventanas, tejado, cumbrera, escalones y complementos. Cada módulo declara anclaje, plano de profundidad, variante y máscara de color.
- La receta de etapa fija dimensiones, huecos y conectores. Una semilla de casa elige variaciones compatibles de tablas, macetas y tejas. Preservar fachada y paleta elegidas al mejorar. Cambiar una ventana nunca altera la colisión.
- Antes de confirmar, mostrar silueta futura, coste y duración. Reservar huella, despejar obstáculos del solar con herramientas iniciales y devolver cultivos desplazados como semillas y decoraciones al baúl previa confirmación. Prohibir otros edificios permanentes en el solar. Mantener libre la salida.
- Un constructor inicial. Descontar y registrar obra en una sola operación. Mostrar andamios y mantener acceso a baúl y vestuario. Al vencer el plazo, sustituir módulos, actualizar navegación y guardar. No cobrar dos veces al reabrir.
- Garantizar acceso al solar central desde el inicio. Para futuras etapas mayores usar pisos o edificios anexos. Interior caminable y habitaciones adicionales quedan para después de la beta.

**Prueba.** Superponer las seis huellas al mismo mapa. Visitar cada etapa con la cámara al máximo y mínimo. Reiniciar durante la obra y al completarse. Verificar puerta, inventario, posición del jugador y continuidad de color.

## 5. Terreno procedural y capacidad

### 5.1 Coordenadas y parcelas

Mapa lógico de 64 × 64 = 4.096 casillas. Índices 0–63. Proyectar con `px = (x−y)×32` y `py = (x+y)×16`, más el origen de cámara. Para seleccionar, invertir primero cámara y zoom, luego la proyección y comprobar el rombo tocado. Ordenar sprites por la base visible, con desempate estable. Atenuar copas y tejados si ocultan al personaje.

Dividir en 8 × 8 sectores de 8 × 8. Como el centro cruza cuatro sectores, conceder inicialmente los cuatro centrales (x e y 24–39). Solo está limpio el cuadrado x e y 29–33. La casa ocupa 9 de sus 25 casillas. Colocar tres brotes en (30,33), (32,33) y (33,33). Aparición en (31,33). Dejar una salida hacia el oeste. El resto de la propiedad comienza cubierto de obstáculos.

**Tres estados independientes.** Propiedad del sector, suelo despejado y ocupación. Comprar concede derechos sobre un sector contiguo por lado. Despejar libera casillas y entrega materiales. Construir exige suelo válido, espacio, acceso y recursos. El río y los acantilados no se venden como tierra útil.

### 5.2 Plano de capacidad a largo plazo

Los rangos incluyen ambos extremos. Son reservas de diseño para probar que todo cabe, no distritos obligatorios. Salvo el solar y elementos geográficos, permitir diseños libres.

| Zona | X | Y | Área | Uso previsto |
|---|---|---|---:|---|
| Norte | 0–63 | 0–7 | 512 | Colinas, mina, bosque y sendero |
| Oeste | 0–7 | 8–55 | 384 | Bosque, cantera y leñador |
| Este | 56–63 | 8–55 | 384 | Río, pesca, dos accesos a puente |
| Sur | 0–63 | 56–63 | 512 | Estación, puerto y expansión futura |
| Noroeste | 8–23 | 8–23 | 256 | Molino, horno, talleres |
| Norte interior | 24–39 | 8–23 | 256 | Establo, silo y pastos |
| Noreste | 40–55 | 8–23 | 256 | Gallineros, ganado adicional |
| Oeste interior | 8–23 | 24–39 | 256 | Cultivos principales |
| Centro | 24–39 | 24–39 | 256 | Casa, plaza, jardín y pozo |
| Este interior | 40–55 | 24–39 | 256 | Invernaderos, frutales |
| Suroeste | 8–23 | 40–55 | 256 | Cultivos estacionales |
| Sur interior | 24–39 | 40–55 | 256 | Mercado, feria y visitantes |
| Sureste | 40–55 | 40–55 | 256 | Reserva sin asignar |

El interior garantiza 48 × 48 = 2.304 casillas sin agua ni desniveles permanentes. La periferia suma 1.792. Reservar el solar x 27–35, y 27–35 dentro del centro. Para cada zona interior de 16 × 16, reservar en el plano de prueba dos filas y dos columnas de borde para senderos, dejando 14 × 14 útiles. Son 540 casillas de circulación y 1.764 útiles. Mantener la zona sureste libre deja 1.568 útiles para el catálogo conocido.

| Presupuesto de módulos, con holgura local | Cálculo | Casillas |
|---|---|---:|
| Centro | Solar 9×9, plaza 6×4, pozo 2×2, baúl 2×2 | 113 |
| Producción | Molino 5×5, horno 4×4, cuatro talleres 4×4 | 105 |
| Ganadería | Establo 6×5, silo 3×3, pasto 8×8 | 103 |
| Aves y ganado | Dos gallineros 4×4, dos corrales 6×6 | 104 |
| Dos zonas de siembra | Ocho bancales 6×6 | 288 |
| Horticultura | Dos invernaderos 5×6, doce frutales 2×2 | 108 |
| Comercio | Cuatro puestos 3×3, feria 7×7, punto de visita 3×3 | 94 |

Total 915. Quedan 653 casillas en las ocho zonas para accesos internos, separación y decoración, además de 196 útiles de reserva. El presupuesto cubre el catálogo listado. Cada edificio nuevo requiere actualizar el plano y comprobar rutas. Para crecer más, añadir regiones conectadas mediante puente o estación con coordenadas propias.

### 5.3 Generador reproducible

1. Guardar semilla y versión de generación. Usar secuencias separadas para relieve, vegetación, recursos y detalles. Cambiar flores no debe desplazar árboles.
2. Trazar río sinuoso solo al este, colinas al norte y dos puntos de cruce. Bloquear el claro, la salida y las rutas de acceso iniciales antes de colocar obstáculos.
3. Repartir grupos de pinos, árboles redondos, abedules, flores, rocas y troncos. En el centro garantizar como mínimo 12 árboles y 8 rocas pequeñas, incluyendo al menos 4 árboles y 2 rocas alcanzables al despejar maleza. Sin troncos avanzados en la ruta obligatoria.
4. En cada sector interior adicional garantizar 4 árboles y 3 rocas, con un acceso despejable. Previsualizar superficie útil, recursos y precio antes de comprar. Ningún terreno imprescindible requiere herramientas que se desbloqueen dentro de él.
5. Validar por búsqueda de caminos desde la puerta, primero sobre terreno libre y luego considerando obstáculos retirables. Corregir localmente o usar plantilla de respaldo si falla. Guardar cambios del jugador por sector y conservar versiones anteriores del generador.
6. Cargar por sectores visibles y un margen. Evitar un proceso por árbol. Tras cada colocación validar acceso a la puerta y a las entradas de los edificios activos.

**Prueba espacial.** Ejecutar 1.000 semillas y una finca de máxima ocupación. Construir sobre una cuadrícula real, medir rutas y probar mover cada edificio. El cálculo de superficie por sí solo no garantiza transitabilidad.

## 6. Economía y bucle de juego

**Inicio.** 100 monedas, 30/30 de energía, cinco semillas de rábano, tres brotes ya pagados, hacha, pico, azada y regadera. La regadera se recarga gratis en la casa. Capacidad inicial de diez usos. Riego único por ciclo. El crecimiento empieza al regar y continúa al cerrar. No hay marchitamiento. Cada semilla produce una unidad. Las plantas maduras esperan al jugador.

| Cultivo | Nivel | Tiempo | Coste | Venta | Margen | XP al cosechar |
|---|---:|---|---:|---:|---:|---:|
| Rábano | 0 | 1 min | 2 | 5 | 3 | 1 |
| Zanahoria | 1 | 5 min | 5 | 14 | 9 | 2 |
| Trigo | 2 | 15 min | 8 | 22 | 14 | 3 |
| Maíz | 4 | 1 h | 18 | 58 | 40 | 5 |
| Tomate | 6 | 4 h | 35 | 135 | 100 | 8 |

- El margen rápido recompensa actividad, el largo reduce toques por moneda. Probar si los rábanos dominan también la XP. Ofrecer siembra y riego por arrastre desde nivel 3, con confirmación de coste y límite por saldo.
- Energía máxima = 30 + 3 × nivel. Regenerar 1 cada 3 min hasta el máximo. Caminar, cultivar, vender, construir y visitar cuestan cero. Despejar maleza cuesta 1 y da 2 fibras, árbol de 4 a 7 y de 15 a 30 segundos según la especie (abedul 4 y 15 s, pino 5 y 20 s, cerezo 6 y 25 s, roble 7 y 30 s) y da 4 maderas, roca 3 y da 3 piedras, tronco grande 6 y da 10 maderas. Animación y descuento por obstáculo completo.
- Banco de trabajo incluido con C1. Hacha II en nivel 3 cuesta 40 monedas y 4 piedras. Pico II en nivel 5 cuesta 80 y 8 maderas. Reducen en 1 la energía del recurso correspondiente. Hacha III en nivel 7 cuesta 160 y 10 piedras y permite retirar troncos.
- En el mercado NPC siempre se puede vender, comprar semillas desbloqueadas y adquirir madera o piedra por 5 monedas la unidad. Si faltan semillas, cultivos y saldo para sembrar, ofrecer tres semillas de rescate no revendibles. Mantener una casilla cultivable recuperable moviendo objetos gratis.
- Inventario por pilas sin límite de peso en la beta. Nunca perder objetos por falta de espacio. Confirmar ventas de materiales necesarios para una obra marcada. Mostrar saldo antes y después.
- Precio del sector adicional número n, desde 1, igual a 100 × n monedas. Primeros cuatro cuestan 1.000 en total. Las cuatro parcelas de origen son gratuitas. El jugador elige la dirección. Mostrar candado y condición exacta en sectores no disponibles.
- XP solo por cosechas, productos recogidos y objetivos. Sin XP por comprar, mover o revender. El exceso se conserva. Si falta un hito, la barra muestra el requisito pendiente. Tope 10 durante la beta.

### Producción y construcción

| Edificio | Requisito | Huella | Monedas / madera / piedra | Tiempo |
|---|---|---|---|---|
| Gallinero con una gallina | C2 | 4×4 | 120 / 12 / 4 | 3 min |
| Molino | C3 | 5×5 | 350 / 20 / 12 | 10 min |
| Horno | C4 | 4×4 | 650 / 25 / 15 | 20 min |
| Puesto propio | C5 | 3×3 | 900 / 30 / 20 | 30 min |

- 1 maíz → 2 huevos en 30 min. Venta 36 por huevo, 14 más que vender el maíz. 4 XP por lote.
- 3 trigos → 1 harina en 10 min. Venta 80, margen adicional 14. 5 XP.
- 1 harina + 1 huevo → 1 pan en 20 min. Venta 155, margen adicional 39. 8 XP.
- Cada estación procesa un lote por vez. Reservar ingredientes al iniciar. Mostrar tiempo y producto listo. Cobrar una vez al retirar. Animales sin alimento quedan en pausa sin penalización.
- Pedidos NPC desde nivel 2. Tres ofertas, una a tres variedades desbloqueadas, recompensa de venta base × 1,2 redondeada hacia arriba y 10 XP por entrega. Reemplazo gratuito cada 15 min. El puesto permite elegir una oferta extra y exponer productos de forma visual.
- Decoración desde C1. Caminos 1×1 por 1 moneda, cercas 1×1 por 2, flores 1×1 por 3, bancos 2×1 por 10 y fuente 3×3 por 60. Caminos transitables. Cercas conectan por vecinos. Girar y guardar en baúl gratis. Fuente disponible al completar C5.

## 7. Curva de dificultad y objetivos

Cada fila indica XP acumulada mínima **para entrar** y el hito a completar **para salir**. Ambos requisitos se evalúan por separado. Las acciones previas cuentan cuando corresponda. La recompensa del hito se entrega una sola vez antes de comprobar la XP del siguiente nivel. Los límites de cultivo indican casillas plantadas simultáneamente.

| Nivel | XP entrada | XP del tramo | Cultivos máx. | Objetivo de salida | Premio XP / monedas |
|---:|---:|---:|---:|---|---|
| 0 | 0 | 10 | 5 | Regar, cosechar y vender los tres rábanos iniciales | 7 / 15 |
| 1 | 10 | 25 | 8 | Retirar 2 árboles y 2 rocas, cosechar 5 zanahorias | 15 / 25 |
| 2 | 35 | 45 | 12 | Completar C1 y entregar 1 pedido | 20 / 35 |
| 3 | 80 | 75 | 16 | Comprar 1 sector, fabricar hacha II y colocar 3 cercas | 25 / 50 |
| 4 | 155 | 115 | 24 | Completar C2, construir gallinero y recoger 2 huevos | 35 / 75 |
| 5 | 270 | 170 | 32 | Fabricar pico II, poseer 2 sectores adicionales y entregar 3 pedidos nuevos | 45 / 100 |
| 6 | 440 | 240 | 40 | Completar C3, construir molino y producir 3 harinas | 60 / 140 |
| 7 | 680 | 330 | 48 | Hacha III, despejar 2 troncos y comprar el tercer sector | 75 / 180 |
| 8 | 1.010 | 440 | 56 | Completar C4, construir horno y elaborar 4 panes | 95 / 240 |
| 9 | 1.450 | 600 | 64 | Cuarto sector y 3 entregas especiales de 2 panes, 2 tomates y 2 huevos cada una | 120 / 300 |
| 10 | 2.050 | — | 80 | Completar C5, abrir el puesto y entregar una cesta de 5 panes, 5 tomates y 5 maíces | Trofeo / 500 |

Las entregas especiales aparecen siempre en su nivel, pagan como pedidos normales y no dependen de ofertas aleatorias. El tutorial de visita aparece en nivel 3 y la feria en nivel 8. Ambas son opcionales. Al nivel 10 se sigue jugando, decorando y compitiendo sin perder inventario.

**Protección contra bloqueos.** Garantizar dos troncos accesibles en los sectores iniciales fuera del solar, sin cerrar caminos. La casa ocupa hasta 42 casillas. Limitar construcciones al espacio real. Si el jugador agotó la madera, puede comprarla con cosechas. Si rechaza una expansión, explicar qué nivel la necesita.

**Balance de control.** Mejoras de casa 4.530 monedas, edificios 2.020, herramientas 280, terrenos 1.000 y tres cercas 6. Inversión fija mínima 7.836 antes de premios, semillas o compra de materiales. Madera necesaria 293 y piedra 184 incluyendo herramientas. Registrar los recursos faltantes en cada partida. Los premios y precios son hipótesis para pruebas, no tiempos de progreso garantizados.

**Primeros minutos.** Regar los tres brotes, explorar mientras crecen, cosechar y vender. Saldo esperado 130 y 10 XP. Sembrar cinco zanahorias por 25, talar y picar, vender por 70 y cobrar 25. Saldo 200, 35 XP, 8 maderas y 6 piedras. Iniciar C1 deja 120 monedas y 2 piedras. Al terminar, enseñar el primer pedido. Objetivo de prueba de primera sesión de 8–15 minutos.

**Ritmo a validar.** Niveles 0–2 en una sesión, 3–5 en varias sesiones cortas, 6–8 en varios días y 9–10 como proyecto de una a dos semanas de juego casual. Medir por separado tiempo activo y espera. Simular sesiones de 5, 15 y 30 minutos con estrategias rápida, mixta y de dos conexiones diarias. Ajustar un parámetro por iteración si una sola estrategia domina o se exige repetir la misma tarea sin decisiones.

## 8. Interfaz, cámara y vida social

- Horizontal. Probar 16:9 y pantallas alargadas con zonas seguras. Cámara inicial igual a la referencia del día 1. Arrastrar para desplazar, pellizcar para acercar, tocar retrato para centrar. Mantener el punto bajo los dedos. Tres escalas de referencia para planificar, trabajar y personalizar.
- Toque en suelo para caminar. Toque en objeto para previsualizar acción y coste. Si está lejos, caminar a una casilla vecina válida. Distinguir arrastre de toque y cancelar selección al hacer zoom. En vista lejana ampliar selección de objetos pequeños sin activar dos casillas.
- Arriba, retrato, nivel, XP, día de partida, oro, energía y ajustes. Abajo, mochila, herramientas, semillas, cercas y construir. Laterales plegables con Amigos, Mercado, Misiones y Competiciones. Mantener controles táctiles de al menos 48 unidades lógicas en el prototipo y comprobar comodidad en ambos sistemas.
- Construcción con fantasma de huella, puerta, giro, coste, plazo, confirmar y cancelar. Marcar conflictos con icono y texto además del color. Mostrar el motivo al tocar una zona bloqueada. No mover la casa en el MVP.
- Mercado con comprar y vender, cantidades, precio total y confirmación. Misiones con progreso, recompensa y estado reclamado. Ajustes de música, efectos, vibración, movimiento reducido y guardado. Sonidos originales breves para pasos, riego, monedas, obra y subida de nivel.
- Amigos por código y aceptación mutua. Mostrar nombre, retrato, nivel y visita. Publicar una copia de la finca al sincronizar. El avatar desconectado pasea y saluda con etiqueta de ausencia. No modifica recursos. Cinco riegos por pareja y día, nunca cosechar ni mover objetos ajenos. Añadir bloqueo y reporte. Sin chat libre ni acceso a contactos.
- Feria semanal de hasta 20 participantes por tramo de nivel. Diez encargos puntuables de dificultad equivalente por persona, máximo 100 puntos cada uno. Empates comparten puesto. Mostrar tiempo del servidor, posición y premio cosmético. Sin puntos por dinero gastado, visitas o decoración comprada.
- Para pruebas sin conexión, vecino NPC y feria de práctica claramente identificados. No publicar puntuaciones locales. Dejar para después comercio entre usuarios, empleados, cooperativas, interiores sociales, estaciones, ganadería avanzada, minas y monetización.

## 9. Arquitectura y persistencia

| Componente | Responsabilidad |
|---|---|
| Catálogos versionados | Piezas de avatar, recetas de casas, edificios, niveles, precios y misiones |
| Simulación | Validar acciones, inventario, XP, energía, tiempos y resultados sin depender del dibujo |
| Mundo | Generación, sectores, ocupación, navegación y capas isométricas |
| Presentación | Animación, cámara, HUD, paneles, sonido y entrada táctil |
| Persistencia local | Instantáneas, registro de operaciones, migraciones y recuperación |
| Servicio conectado | Cuentas, amistades, visitas, ayudas, validación de feria y clasificación |

**Datos mínimos del guardado.** Versión, identificador de partida, semilla y versión de generador, última hora observada, aspecto, posición, XP, nivel, saldo, energía, herramientas, pilas, sectores, obstáculos retirados, cultivos y tiempos, casa, edificios y sus entradas, trabajos activos, decoraciones, misiones, premios y operaciones pendientes.

**Integridad.** Guardar tras cada operación económica y al pasar a segundo plano. Escribir una nueva instantánea, verificar y conservar la anterior para recuperación. Usar identificadores únicos en compras, cosechas, obras y premios. Persistir hora de finalización en UTC. Al volver, calcular tiempos vencidos sin simular cada segundo. Si el reloj retrocede, impedir tiempos negativos y solicitar sincronización para competir.

**Conexión.** Empezar con un solo dispositivo escritor por partida. La beta puede usar PostgreSQL y un servicio de autenticación administrado. Separar datos públicos de inventario y cuenta. Verificar permisos y propiedad en servidor. Guardar revisión base y operaciones pendientes. Ante conflicto conservar ambas copias y ofrecer recuperación. Nunca sumar saldos de dos copias. Para feria, validar inicio, existencias elegibles y entrega en servidor. La producción local no verificada queda fuera de puntuación. Registrar y probar cierres de semana, reintentos y pérdida de conexión.

**Rendimiento objetivo.** 30 FPS sostenidos en el dispositivo mínimo elegido de cada plataforma, presupuesto de 33 ms por cuadro. Medir memoria, temperatura, carga y tamaño instalado con la finca máxima. Probar atlas compartidos, descarte fuera de cámara y reducción de partículas antes de reducir legibilidad. Objetivos iniciales de descarga inferior a 100 MB y memoria inferior a 250 MB, pendientes de medición.

## 10. Orden de producción y criterios de salida

| Fase | Trabajo | Evidencia necesaria para pasar |
|---|---|---|
| 1 · Avatar | Pivote, cinco vistas base, generador y ocho orientaciones | Vídeo de octágono y hoja de 432 poses |
| 2 · Vestuario | Capas, tintes, creador y retrato | Matriz de combinaciones y recarga idéntica |
| 3 · Casa | Seis recetas, obra y acceso estable | Comparación C0–C5 desde una cámara fija |
| 4 · Terreno | Sectores, recursos, compra, cámara y construcción | Informe de semillas y plano máximo transitable |
| 5 · Primera sesión | Cultivos, tienda, energía, persistencia y niveles 0–2 | Partida en ambos móviles con cierre y reapertura |
| 6 · Producción | Niveles 3–7, herramientas, gallinas, molino y pedidos | Dos rutas económicas viables y sin bloqueos |
| 7 · Cierre local | Niveles 8–10, horno, feria de práctica y puesto | Partida nueva a trofeo sin red y sin trucos |
| 8 · Beta social | Cuentas, visitas, ayudas y competición | Dos cuentas reales de prueba, visitas y premios sin duplicados |
| 9 · Distribución | Accesibilidad, perfilado y compilaciones de prueba | Instalación, actualización y recuperación en Android e iOS |

### Lista de verificación antes de abrir la beta

- [ ] Fijar versión de Godot y plantillas de exportación. Crear proyecto independiente, control de versiones y comandos reales de pruebas antes de automatizar compilaciones.
- [ ] Validar catálogos, IDs, costes, dependencias, anclajes, reflejos y poses. Rechazar ciclos de desbloqueo y recetas sin ingredientes disponibles.
- [ ] Probar límites de nivel, energía cero, saldo exacto, doble toque, inventario insuficiente y múltiples trabajos vencidos. Comprobar interrupción durante una transacción.
- [ ] Verificar carga de partida anterior, suspensión, modo avión, reloj alterado y reintentos. Revisar registros y tráfico de red sin exponer datos personales.
- [ ] Capturar el mismo terreno en niveles 0, 3, 6 y 10 con zoom fijo. Revisar solapamientos, contraste, tamaño de texto y controles con ambas manos.
- [ ] Medir tiempo a primera cosecha, primera expansión, atasco por recurso, diversidad de cultivos, visitas repetidas y abandono por nivel. Recoger comentarios de jugadores antes de ajustar la curva.
- [ ] Preparar icono, capturas, textos, permisos mínimos, privacidad, recuperación de cuenta y distribución de prueba. Verificar requisitos vigentes de cada tienda al publicar.

**Definición de terminado.** Entregar compilaciones instalables, guardados de referencia, catálogo editable, informe de balance, capturas y resultados separados de pruebas locales y conectadas. Este documento es el plan. No acredita implementación, mediciones en dispositivos ni balance validado.
