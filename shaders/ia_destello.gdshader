// Experimento modelo por IA (5 dic): destello al recibir disparos, como el de toon.gdshader,
// en una pasada aditiva encima de la textura del modelo
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;
instance uniform float flash = 0.0;

void fragment() {
	ALBEDO = vec3(1.0, 0.92, 0.85) * clamp(flash, 0.0, 1.0) * 6.0;
}
