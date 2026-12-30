shader_type canvas_item;
uniform vec4 dye0 : source_color;
uniform vec4 dye1 : source_color;
uniform vec4 dye2 : source_color;
uniform vec4 dye3 : source_color;
uniform vec4 dye4 : source_color;
uniform vec4 dye5 : source_color;

vec3 shade(vec3 base, float mul, float lift) {
	return mix(base * mul, vec3(1.0), lift);
}

void fragment(){
	vec4 p = COLOR;
	if(distance(p.rgb, vec3(1.00000, 0.74902, 0.51765)) < 0.006) COLOR.rgb = dye0.rgb;
	else if(distance(p.rgb, vec3(0.88627, 0.61176, 0.40784)) < 0.006) COLOR.rgb = shade(dye0.rgb, 0.80, 0.0);
	else if(distance(p.rgb, vec3(1.00000, 0.87843, 0.69804)) < 0.006) COLOR.rgb = shade(dye0.rgb, 1.0, 0.25);

	else if(distance(p.rgb, vec3(0.65882, 0.34902, 0.19608)) < 0.006) COLOR.rgb = dye1.rgb;
	else if(distance(p.rgb, vec3(0.49020, 0.24314, 0.12549)) < 0.006) COLOR.rgb = shade(dye1.rgb, 0.72, 0.0);
	else if(distance(p.rgb, vec3(0.81176, 0.48627, 0.30588)) < 0.006) COLOR.rgb = shade(dye1.rgb, 1.0, 0.24);

	else if(distance(p.rgb, vec3(0.84706, 0.28627, 0.19608)) < 0.006) COLOR.rgb = dye2.rgb;
	else if(distance(p.rgb, vec3(0.63922, 0.18824, 0.12549)) < 0.006) COLOR.rgb = shade(dye2.rgb, 0.75, 0.0);
	else if(distance(p.rgb, vec3(0.94118, 0.43922, 0.34510)) < 0.006) COLOR.rgb = shade(dye2.rgb, 1.0, 0.22);

	else if(distance(p.rgb, vec3(0.22745, 0.56471, 0.82353)) < 0.006) COLOR.rgb = dye3.rgb;
	else if(distance(p.rgb, vec3(0.14902, 0.39216, 0.61176)) < 0.006) COLOR.rgb = shade(dye3.rgb, 0.74, 0.0);
	else if(distance(p.rgb, vec3(0.38824, 0.69804, 0.92549)) < 0.006) COLOR.rgb = shade(dye3.rgb, 1.0, 0.24);

	else if(distance(p.rgb, vec3(0.43137, 0.21961, 0.16078)) < 0.006) COLOR.rgb = dye4.rgb;
	else if(distance(p.rgb, vec3(0.29020, 0.13725, 0.09412)) < 0.006) COLOR.rgb = shade(dye4.rgb, 0.72, 0.0);
	else if(distance(p.rgb, vec3(0.58824, 0.33333, 0.25098)) < 0.006) COLOR.rgb = shade(dye4.rgb, 1.0, 0.22);

	// Contornos: el tono más oscuro de cada tinte.
	else if(distance(p.rgb, vec3(0.47843, 0.25882, 0.14902)) < 0.006) COLOR.rgb = dye0.rgb * vec3(0.50, 0.32, 0.24);
	else if(distance(p.rgb, vec3(0.30980, 0.14902, 0.07843)) < 0.006) COLOR.rgb = dye1.rgb * vec3(0.50, 0.34, 0.28);
	else if(distance(p.rgb, vec3(0.41961, 0.11373, 0.09412)) < 0.006) COLOR.rgb = dye2.rgb * vec3(0.50, 0.42, 0.40);
	else if(distance(p.rgb, vec3(0.09020, 0.22745, 0.36863)) < 0.006) COLOR.rgb = shade(dye3.rgb, 0.42, 0.04);
	else if(distance(p.rgb, vec3(0.20000, 0.09020, 0.05882)) < 0.006) COLOR.rgb = shade(dye4.rgb, 0.45, 0.04);

	else if(distance(p.rgb, vec3(0.16078, 0.12941, 0.22353)) < 0.006) COLOR.rgb = dye5.rgb;
}
