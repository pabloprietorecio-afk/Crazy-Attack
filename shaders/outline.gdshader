shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

// Contorno "perfilado": la malla se hincha a lo largo de la normal y se dibuja por dentro.
uniform vec4 color : source_color = vec4(0.1, 0.16, 0.29, 1.0);
uniform float width = 0.02;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

void vertex() {
	float w = width;
	// tela de peluche (tipo 0): el contorno sale a mechones para que la silueta parezca de pelo
	int k = int(COLOR.a * 10.0 + 0.5);
	if (k == 0 || k == 5) {
		w *= 0.55 + 1.1 * hash(floor(VERTEX * 61.0));
	}
	VERTEX += normalize(NORMAL) * w;
}

void fragment() {
	ALBEDO = color.rgb;
}
