// Bandera del abanderado (6 dic): tela que ondea al viento. Sujeta al mástil por el borde
// izquierdo (UV.x = 0); las ondas crecen hacia el batiente y viajan con el viento.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D flag_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float flag_w = 0.8;     // ancho de la tela en metros (para la normal)
uniform float wind = 1.0;       // 1 corriendo, ~0,4 parados
uniform float phase = 0.0;      // fase acumulada en main (la velocidad cambia sin saltos)

varying float shade;

void vertex() {
	float u = UV.x;
	float k = 6.2831 * 1.6;
	float a = (0.05 + 0.07 * wind) * u;
	float ph = phase - u * k + UV.y * 0.9;
	float ph2 = phase * 1.63 - u * k * 1.9 + UV.y * 2.3;
	float z = sin(ph) * a + sin(ph2) * a * 0.32;
	VERTEX.z += z;
	// parados, la punta cae un poco
	VERTEX.y -= u * u * 0.10 * (1.0 - wind);
	VERTEX.x -= abs(z) * 0.25;
	float dz = (-cos(ph) * k * a - cos(ph2) * k * 1.9 * a * 0.32 + sin(ph) * (0.05 + 0.07 * wind)) / flag_w;
	NORMAL = normalize(vec3(-dz, 0.0, 1.0));
	shade = clamp(0.5 + 0.5 * sin(ph - 0.6), 0.0, 1.0);
}

void fragment() {
	vec4 c = texture(flag_tex, UV);
	// pliegues: los valles algo más oscuros, las crestas con brillo de tela
	ALBEDO = c.rgb * (0.82 + 0.26 * shade);
	ROUGHNESS = 0.75;
	EMISSION = c.rgb * 0.18;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(flag_tex, 0));
}
