shader_type spatial;
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

// Contorno "perfilado": la malla se hincha a lo largo de la normal y se dibuja por dentro.
uniform vec4 color : source_color = vec4(0.1, 0.16, 0.29, 1.0);
uniform float width = 0.02;

void vertex() {
	VERTEX += normalize(NORMAL) * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
