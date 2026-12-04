shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Onda del grito de la muñeca (ronda 13): sale en cuña hacia delante, no en círculo. Como la
// del rugido (shockwave.gdshader) pero opaca a medias y rosada, para que se vea bien también
// sobre suelos claros: banda en el suelo (wall = false) y pared baja de aire (wall = true).
uniform bool wall = false;
instance uniform float fade = 1.0;
uniform vec3 tint : source_color = vec3(1.0, 0.42, 0.68);

void fragment() {
	float a;
	if (wall) {
		float v = 1.0 - UV.y;
		float streak = 0.7 + 0.3 * sin(UV.x * 140.0 + v * 6.0);
		a = pow(1.0 - v, 1.4) * streak * 0.75;
	} else {
		float r = length(UV - 0.5) * 2.0;
		float ring = smoothstep(0.7, 0.9, r) * (1.0 - smoothstep(0.92, 1.0, r));
		float inner = smoothstep(0.15, 0.9, r) * (1.0 - smoothstep(0.9, 1.0, r)) * 0.25;
		a = ring * 0.85 + inner;
	}
	a *= fade;
	ALBEDO = mix(tint, vec3(1.0), 0.3);
	ALPHA = clamp(a, 0.0, 1.0);
}
