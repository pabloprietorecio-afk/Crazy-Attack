// Cambio de uniforme: el verde del soldadito de plástico pasa a otro color conservando
// su sombreado (tono desplazado, saturación y brillo multiplicados). Lo demás (bazuca,
// fusil, contorno) no es verde y no cambia.
uniform bool recolor = false;
uniform vec3 tint_hsv = vec3(0.0, 1.0, 1.0);

vec3 rc_rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 rc_hsv2rgb(vec3 c) {
	vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
	return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y);
}

vec3 rc_apply(vec3 c) {
	if (!recolor) {
		return c;
	}
	vec3 h = rc_rgb2hsv(c);
	float green = smoothstep(0.17, 0.21, h.x) * (1.0 - smoothstep(0.45, 0.5, h.x)) * smoothstep(0.12, 0.25, h.y);
	vec3 n = rc_hsv2rgb(vec3(fract(h.x + tint_hsv.x), clamp(h.y * tint_hsv.y, 0.0, 1.0), clamp(h.z * tint_hsv.z, 0.0, 1.0)));
	return mix(c, n, green);
}
