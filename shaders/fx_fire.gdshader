// Llamas y humo de los peluches que arden (adaptado de fx_puff de A-Tank-Story-II).
// Cuadrado que mira a la cámara; el ruido lo convierte en una bocanada con volumen.
// INSTANCE_CUSTOM = (semilla, edad 0..1, calor [>0 fuego, 0 humo], -)
// COLOR = color del humo y opacidad.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, skip_vertex_transform, shadows_disabled, fog_disabled;

uniform sampler2D fx_noise : filter_linear_mipmap, repeat_enable;
uniform vec3 sun_dir = vec3(0.5, 0.8, 0.3);

varying vec4 pdata;
varying vec3 tint;
varying vec2 quad;
varying vec3 sun_local;

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float age = INSTANCE_CUSTOM.y;
	float k = clamp(age, 0.0, 1.0);
	float heat = INSTANCE_CUSTOM.z;
	// el fuego se estrecha al subir; el humo crece
	float grow = heat > 0.0 ? 0.35 : 1.0;
	float size = length(MODEL_MATRIX[0].xyz) * (1.0 + grow * (1.0 - pow(1.0 - k, 2.0)));
	float angle = seed * 43.0 + (fract(seed * 7.31) - 0.5) * 1.2 * k * 6.2832;
	float c = cos(angle);
	float s = sin(angle);
	quad = VERTEX.xy * 2.0;
	vec2 offset = vec2(quad.x * c - quad.y * s, quad.x * s + quad.y * c) * size * 0.5;
	vec3 center = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	VERTEX = center + vec3(offset, 0.0);
	NORMAL = vec3(0.0, 0.0, 1.0);
	vec3 sv = (VIEW_MATRIX * vec4(normalize(sun_dir), 0.0)).xyz;
	sun_local = vec3(sv.x * c + sv.y * s, -sv.x * s + sv.y * c, sv.z);
	pdata = vec4(seed, age, heat, COLOR.a);
	tint = COLOR.rgb;
}

vec3 fire_ramp(float t) {
	vec3 c = vec3(0.5, 0.035, 0.0) * smoothstep(0.0, 0.22, t);
	c = mix(c, vec3(1.0, 0.26, 0.02), smoothstep(0.18, 0.48, t));
	c = mix(c, vec3(1.0, 0.6, 0.11), smoothstep(0.45, 0.8, t));
	c = mix(c, vec3(1.0, 0.9, 0.56), smoothstep(0.8, 1.3, t));
	return c * (0.55 + t) * 2.2;
}

void fragment() {
	float seed = pdata.x;
	float age = clamp(pdata.y, 0.0, 1.0);
	float r2 = dot(quad, quad);
	vec2 nuv = quad * 0.4 + vec2(seed * 3.17, seed * 5.71);
	vec4 na = texture(fx_noise, nuv + vec2(0.0, age * 0.9));
	vec4 nb = texture(fx_noise, nuv * 2.3 + vec2(0.37 - age * 0.6, 0.11));
	float billow = na.g * 0.62 + nb.g * 0.38;
	float wisp = na.r * 0.6 + nb.r * 0.4;
	float shape = 1.0 - sqrt(r2);
	float body = shape + (billow - 0.5) * 0.9;
	float late = smoothstep(0.45, 1.0, age);
	float threshold = mix(0.05, 0.6, late);
	float a = smoothstep(threshold, threshold + 0.3 * mix(1.0, 0.65, late), body + (wisp - 0.5) * 0.55 * late);
	a *= smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.8, 1.0, age));
	a *= pdata.w;
	vec3 n = normalize(vec3(quad + (vec2(na.r, nb.g) - 0.5) * 1.2, sqrt(max(1.0 - r2, 0.0)) + 0.35));
	float wrap = clamp(dot(n, normalize(sun_local)) * 0.55 + 0.45, 0.0, 1.0);
	vec3 light = vec3(0.45, 0.5, 0.6) + vec3(1.0, 0.95, 0.85) * wrap * wrap;
	vec3 smoke = tint * light * (0.78 + billow * 0.44);
	float heat = max(pdata.z, 0.0);
	float cooling = 1.0 - smoothstep(0.0, 0.85, age);
	float temp = heat * cooling * cooling * (0.3 + 1.3 * smoothstep(0.3, 0.95, billow * 0.75 + shape * 0.6));
	float glow = smoothstep(0.1, 0.48, temp);
	vec3 rgb = mix(smoke, fire_ramp(temp), glow);
	// color ya multiplicado por la opacidad (sin PREMUL_ALPHA_FACTOR, que el
	// renderizador de compatibilidad no tiene: allí el fuego no se compilaba)
	ALBEDO = rgb * a;
	ALPHA = a * mix(1.0, 0.75, glow);
}
