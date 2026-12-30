# Revisión del arte actual

29 de diciembre de 2026. Se revisaron los archivos de `assets/` y las capturas de `docs/qa-assets/`. No se cambió ninguno.
Los tamaños son del archivo completo; entre paréntesis, la celda o el dibujo visible.

| Grupo | Archivo | Tamaño en píxeles | Qué cumple | Qué no cumple | Decisión |
|---|---|---|---|---|---|
| Personaje: cuerpo y acciones | `assets/characters/` `idle`, `walk`, `chop`, `mine`, `dig`, `sow`, `pick`, `water`, `wave` (`.png`) | De 256 × 512 a 512 × 512 (celda 64 × 64; figura en reposo, sin sombrero, 45 de alto) | Bordes nítidos, sin negro ni semitransparencias, pies en (32,54), 8 direcciones | Hecho con óvalos: contorno rígido, oreja circular pegada encima, cabeza plana y brazos tiesos. Los tonos salen de un tinte por código | Se redibuja sobre el concepto elegido. Se conservan celda, anclaje y direcciones |
| Personaje: cabello y sombreros | `assets/characters/head.png` | 576 × 512 (celda 64 × 64) | Capas separadas, útiles para personalizar | Peinados como manchas sin mechones; de espaldas, el cabello se lee como un bloque oscuro | Se redibuja, manteniendo las capas |
| Personaje: cara y retrato | Sin archivo: la cara se dibuja en `avatar.gd` y el retrato amplía el mismo personaje | No aplica | Ojos y mejillas amables, legibles en la muestra ampliada | Cara por rectángulos, difícil de afinar; el retrato no tiene más detalle que el mapa | Se redibuja |
| Casa C0 a C5 y edificios | `assets/houses.png` | 1120 × 448 (celda 224 × 224; C0 mide 96 × 75 y C5, 200 × 153) | Buen volumen, luz de arriba a la izquierda, contorno chocolate y seis etapas distinguibles | Escala de miniatura: la puerta de C0 mide unos 21 px, menos de la mitad del granjero. Detalle más fino que el del personaje | Se corrige: escala de puertas y detalle |
| Edificios, versión anterior | `assets/buildings/farm.png`, `assets/buildings/modules.png` | 800 × 320 (celda 160 × 160) y 768 × 96 | Sirven de fuente y para el taller | `farm.png` tiene semitransparencias y contornos casi negros; `modules.png` es esquemático | Se conserva como referencia, fuera del mapa |
| Árboles, rocas, troncos y arbustos | `assets/wild.png` | 768 × 288 (celda 96 × 96; árboles de 52 a 75 de alto) | Cuatro especies y tres tallas; copas con volumen, contorno verde oscuro, sin negro | El árbol más alto mide 75 y el objetivo es 76–100 (pino alto, 96–120). En el mapa se repiten y se amontonan | Se corrige: más altura y más variantes |
| Árboles, versión anterior | `assets/vegetation/trees.png` | 512 × 96 (celda 64 × 96) | Bordes nítidos | Tres círculos y un tronco rectangular; no encaja con el resto | Se redibuja si el taller lo sigue usando |
| Cultivos en la finca | `assets/plants.png` | 192 × 160 (celda 32 × 32) | Cinco especies y seis estados; el fruto maduro se distingue por color | Formas geométricas; la semilla y el brote son iguales en las cinco especies, y la semilla parece más crecida que el brote | Se redibuja |
| Cultivos, versión anterior | `assets/crops/stages.png` | 192 × 160 (celda 32 × 32) | Misma celda y orden | Más esquemático que `plants.png` | Se conserva hasta sustituir ambos |
| Interfaz: iconos principales | `assets/ui/inventory.png` | 1254 × 1254 (16 iconos en rejilla de 4 × 4) | Cercanos a la identidad, se reconocen bien | Contorno casi negro, bordes semitransparentes con restos de color y píxel de otro tamaño que el mundo | Se corrige |
| Interfaz: iconos pequeños e indicadores | `assets/ui/items.png`, `assets/buildings/production.png` | 512 × 32 y 192 × 64 (celda 32 × 32) | Bordes nítidos, tamaño único | Más simples que los iconos principales: conviven dos estilos | Se redibuja con el estilo de los principales |
| Interfaz: paneles, botones y letra | Estilo por código en `farm.gd` y `main.gd`; `assets/fonts/title.ttf` y `text.ttf` | No aplica | Colores cálidos y botones grandes | Color plano, sin la madera ni el pergamino de la identidad. En `docs/qa-assets/misiones.png`, el 5 de «15 monedas» se lee como una S. El texto de ayuda se pierde sobre el mapa | Se corrige; la letra de texto, primero |

## Conclusión

Las casas y la vegetación son la mejor base. El personaje y los cultivos son los que más se alejan de las referencias, porque se construyen con formas geométricas.

## Diferencia de medidas por decidir

El plan y `docs/GUIA_VISUAL.md` fijan 48 px de altura para el granjero. El encargo del concepto pide que se entienda a 65 px. Las propuestas se comprueban a 65 px; la medida final hay que fijarla antes de dibujar el sprite.
