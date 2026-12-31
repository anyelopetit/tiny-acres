shader_type canvas_item;
// Los píxeles teñibles llevan azul pleno: el rojo dice el material y el verde, uno de sus cuatro tonos.
// Los escribe tools/capas_v2.py. El resto del dibujo conserva su color.
uniform vec4 ramps[36] : source_color;

void fragment() {
	if (COLOR.b > 0.999 && COLOR.r < 0.56) {
		int dye = int(COLOR.r * 255.0) / 16 * 4 + int(COLOR.g * 255.0) / 32;
		COLOR.rgb = ramps[clamp(dye, 0, 35)].rgb;
	}
}
