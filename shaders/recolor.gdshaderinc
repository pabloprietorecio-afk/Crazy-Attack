// Cambio de uniforme: el verde del soldadito de plástico pasa a otro color conservando
// su sombreado (tono desplazado, saturación y brillo multiplicados). Lo demás (bazuca,
// fusil, contorno) no es verde y no cambia.
uniform int fabric = 0;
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

vec3 rc_apply(vec3 c, vec2 uv) {
	if (!recolor) {
		return c;
	}
	vec3 h = rc_rgb2hsv(c);
	float green = smoothstep(0.17, 0.21, h.x) * (1.0 - smoothstep(0.45, 0.5, h.x)) * smoothstep(0.12, 0.25, h.y);
	vec3 n = rc_hsv2rgb(vec3(fract(h.x + tint_hsv.x), clamp(h.y * tint_hsv.y, 0.0, 1.0), clamp(h.z * tint_hsv.z, 0.0, 1.0)));
	// Las marcas siguen las coordenadas del fotograma al animarse la tropa.
	float trim = 0.0;
	if (fabric == 1) {
		float patches = sin(uv.x * 47.0 + 2.4 * sin(uv.y * 29.0)) + sin(uv.y * 53.0 + uv.x * 14.0);
		n *= mix(vec3(0.57, 0.65, 0.42), vec3(1.2, 1.04, 0.79), smoothstep(-0.2, 0.3, patches));
	} else if (fabric == 2) {
		trim = step(0.74, fract((uv.x + uv.y) * 8.0));
	} else if (fabric == 3) {
		trim = max(1.0 - smoothstep(0.018, 0.03, abs(uv.y - 0.32)), 1.0 - smoothstep(0.025, 0.035, abs(uv.y - 0.65)));
	} else if (fabric == 4) {
		n = mix(vec3(0.96, 0.66, 0.40) * h.z, n, smoothstep(0.57, 0.61, uv.y));
		trim = step(0.60, uv.y) * step(0.7, fract(uv.x * 12.0));
	} else if (fabric == 5) {
		trim = step(0.48, fract(uv.y * 13.0));
	}
	n = mix(n, vec3(1.0, 0.97, 0.87) * clamp(h.z * 1.45, 0.0, 1.0), trim);
	return mix(c, n, green);
}
