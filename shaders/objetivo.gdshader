shader_type spatial;
render_mode unshaded, blend_mix, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Diana roja en el suelo de dónde va a caer el ojo-granada del oso (ronda 16). Se dibuja por
// encima de todo (sin prueba de profundidad) para que se vea aunque el pelotón la tape entera:
// anillo grueso, otro de rayas que gira, cruz y punto al centro. «fill» (0..1) es lo que le falta
// al ojo para caer: un disco rojo que crece desde el centro hasta el anillo.
instance uniform float fill = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.16, 0.1);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float ang = atan(p.y, p.x);
	float blink = 0.75 + 0.25 * sin(TIME * (14.0 + 16.0 * fill));
	float ring = smoothstep(0.80, 0.84, r) * (1.0 - smoothstep(0.95, 0.99, r));
	float dash = step(0.5, fract((ang + TIME * 2.5) / 6.2831853 * 12.0));
	float ring2 = smoothstep(0.60, 0.63, r) * (1.0 - smoothstep(0.68, 0.71, r)) * dash;
	float cross = (1.0 - smoothstep(0.03, 0.055, abs(p.x))) * step(r, 0.5) + (1.0 - smoothstep(0.03, 0.055, abs(p.y))) * step(r, 0.5);
	float dot_c = 1.0 - smoothstep(0.08, 0.11, r);
	float disc = (1.0 - smoothstep(fill * 0.8 - 0.02, fill * 0.8, r)) * 0.35;
	float a = max(max(ring, ring2 * 0.85), max(min(cross, 1.0) * 0.9, dot_c));
	a = max(a, disc) * blink;
	a = max(a, (1.0 - smoothstep(0.95, 0.99, r)) * 0.12);
	ALBEDO = mix(tint, vec3(1.0, 0.9, 0.8), dot_c * 0.4);
	ALPHA = clamp(a, 0.0, 0.92);
}
