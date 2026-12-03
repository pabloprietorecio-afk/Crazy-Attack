shader_type spatial;
render_mode unshaded, cull_back;

// Personajes de dibujos animados: luz en bandas duras (luz, sombra violácea y brillo),
// borde iluminado en el contorno y destello al recibir disparos. La luz es fija (la del sol
// de la escena) para que se vean igual en cualquier móvil. Color y tipo en el color del
// vértice: COLOR.a * 10 = 0 tela/pelo, 1 plástico duro (brillo), 3 brilla (ojo), 4 mate oscuro.

uniform vec3 light_dir = vec3(-0.29, 0.79, 0.54);
uniform vec3 shade_col : source_color = vec3(0.42, 0.33, 0.6);
uniform float rim_amt = 0.6;
uniform float glow = 3.0;
instance uniform float flash = 0.0;

varying vec3 wn;
varying vec3 lp;

void vertex() {
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	lp = VERTEX;
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x),
			mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x),
			mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void fragment() {
	int kind = int(COLOR.a * 10.0 + 0.5);
	// algo más oscuro y saturado: el tonemap y el ajuste de color de la escena lo aclaran
	vec3 base = pow(COLOR.rgb, vec3(2.45));
	vec3 n = normalize(wn);
	float ndl = dot(n, normalize(light_dir));
	float lit = smoothstep(0.3, 0.36, ndl);
	float hi = smoothstep(0.84, 0.88, ndl);
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 c;
	if (kind == 3) {
		float pulse = 0.85 + 0.15 * sin(TIME * 7.0 + lp.x * 40.0);
		c = base * glow * pulse;
	} else {
		if (kind == 0) {
			// tela: manchas suaves de pelo, sin ruido fino (que no parezca sucio al alejarse)
			base *= 0.93 + 0.14 * vnoise(lp * 14.0);
		}
		c = base * mix(shade_col, vec3(1.0), lit) + base * hi * 0.22;
		float rim = smoothstep(0.58, 0.68, 1.0 - ndv) * (0.3 + 0.7 * lit);
		c = mix(c, base * 1.45 + vec3(0.05, 0.04, 0.02), rim * rim_amt);
		if (kind == 1) {
			// plástico: brillo blanco pequeño y duro
			vec3 h = normalize(normalize((VIEW_MATRIX * vec4(light_dir, 0.0)).xyz) + VIEW);
			float s = smoothstep(0.95, 0.965, dot(NORMAL, h));
			c += vec3(s * 0.55);
		}
	}
	ALBEDO = mix(c, vec3(1.0), flash);
}
