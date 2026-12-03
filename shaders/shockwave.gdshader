shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

// Onda expansiva del rugido del oso grande: un anillo de polvo y aire en el suelo (wall = false,
// sobre un plano) y una pared baja de aire que avanza con él (wall = true, sobre un cilindro).
uniform bool wall = false;
instance uniform float fade = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.45);

void fragment() {
	float a;
	if (wall) {
		// más intensa abajo, se desvanece hacia arriba; con vetas que dan sensación de aire
		float v = 1.0 - UV.y;
		float streak = 0.75 + 0.25 * sin(UV.x * 90.0 + v * 6.0);
		a = pow(1.0 - v, 1.6) * streak * 0.55;
	} else {
		float r = length(UV - 0.5) * 2.0;
		float ring = smoothstep(0.72, 0.92, r) * (1.0 - smoothstep(0.93, 1.0, r));
		float inner = smoothstep(0.2, 0.92, r) * (1.0 - smoothstep(0.92, 1.0, r)) * 0.22;
		a = ring + inner;
	}
	a *= fade;
	ALBEDO = tint * 1.6;
	ALPHA = clamp(a, 0.0, 1.0);
}
