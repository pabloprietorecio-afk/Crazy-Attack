shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Material único de los juguetes. Cada vértice trae su color (COLOR.rgb, sRGB) y su tipo de
// superficie en COLOR.a * 10:
//   0 plástico brillante (con rebaba del molde)   1 peluche (pelo, manchas, brillo de pelusa)
//   2 hilo / costura                               3 ojo que brilla (emisivo)
//   4 mate (madera, cartón)                        5 relleno (algodón)
// Las texturas se calculan en el shader a partir de la posición local: no hay imágenes.
// toy_sway (6 dic 2026, fondo marino): la misma, pero la pieza se mece con la corriente (algas,
// medusas, peces): cuanto más alto el vértice, más se mueve; cada copia con su fase.

uniform float dirt = 0.35;        // manchas de suciedad en los peluches
uniform float glow = 4.0;         // intensidad de los ojos
uniform vec3 sick : source_color = vec3(0.55, 0.6, 0.2);
instance uniform float flash = 0.0;   // destello blanco al recibir un impacto

varying vec3 lp;
varying vec3 ln;

uniform float sway_amp = 0.12;    // vaivén lateral por metro de altura (al cuadrado)
uniform float sway_speed = 1.1;
uniform float bob = 0.0;          // sube y baja entero (medusas, peces)

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
	vec3 o = MODEL_MATRIX[3].xyz;
	float ph = o.x * 0.37 + o.z * 0.23;
	float hgt = max(VERTEX.y, 0.0);
	float w = hgt * hgt * sway_amp;
	VERTEX.x += sin(TIME * sway_speed + ph + VERTEX.y * 0.6) * w;
	VERTEX.z += cos(TIME * sway_speed * 0.8 + ph * 1.3 + VERTEX.y * 0.5) * w * 0.6;
	VERTEX.y += sin(TIME * 1.3 + ph * 2.0) * bob;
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
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fade = clamp(1.0 + VERTEX.z / 40.0, 0.0, 1.0);
	if (kind == 1) {
		// peluche: pelo fino, mechones, manchas y brillo de pelusa en el contorno
		float fur = vnoise(lp * 90.0) * 0.6 + vnoise(lp * 25.0) * 0.4;
		float stain = smoothstep(0.55, 0.75, vnoise(lp * 3.2 + 4.0)) * dirt;
		vec3 c = base * mix(1.0, 0.78 + fur * 0.4, fade);
		c = mix(c, c * vec3(0.55, 0.5, 0.42), stain);
		ALBEDO = c;
		ROUGHNESS = 1.0;
		SPECULAR = 0.15;
		float sheen = pow(1.0 - ndv, 3.0);
		EMISSION = base * sheen * 0.35 + sick * sheen * 0.12;
	} else if (kind == 0) {
		// plástico: liso y brillante, con la rebaba del molde y pequeñas rozaduras
		float seam = 1.0 - smoothstep(0.0, 0.006, abs(lp.x));
		float scuff = smoothstep(0.82, 0.95, vnoise(lp * 60.0)) * 0.15;
		ALBEDO = base * (1.0 - seam * 0.25 - scuff);
		ROUGHNESS = 0.22 + scuff;
		SPECULAR = 0.6;
		EMISSION = base * pow(1.0 - ndv, 4.0) * 0.25;
	} else if (kind == 2) {
		ALBEDO = base;
		ROUGHNESS = 0.9;
		SPECULAR = 0.2;
	} else if (kind == 3) {
		float pulse = 0.85 + 0.15 * sin(TIME * 7.0 + lp.x * 40.0);
		ALBEDO = base;
		EMISSION = base * glow * pulse;
	} else if (kind == 5) {
		float puff = vnoise(lp * 60.0);
		ALBEDO = base * (0.85 + puff * 0.25);
		ROUGHNESS = 1.0;
		SPECULAR = 0.05;
	} else {
		ALBEDO = base * (0.9 + vnoise(lp * 8.0) * 0.15);
		ROUGHNESS = 0.8;
		SPECULAR = 0.3;
	}
	ALBEDO = mix(ALBEDO, vec3(1.0), flash);
	EMISSION += vec3(flash * 1.5);
}
