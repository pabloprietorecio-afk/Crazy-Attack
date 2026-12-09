shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform float flash = 0.0;
varying vec3 mold_position;

void vertex() {
	mold_position = VERTEX;
}

void fragment() {
	float kind = round(COLOR.a * 10.0);
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = pow(paint, vec3(2.2));
	}
	// Grano del molde. Desaparece antes de que su frecuencia alcance un píxel.
	vec3 q = mold_position * 260.0;
	float grain = sin(q.x + sin(q.z)) * sin(q.y + q.z * 0.73);
	grain *= 1.0 - smoothstep(0.7, 2.4, length(fwidth(q)));
	bool wet = paint.g > paint.r * 1.25 && paint.g > paint.b * 1.6;
	ROUGHNESS = wet ? 0.17 : (kind == 4.0 ? 0.78 : 0.38 + grain * 0.07);
	SPECULAR = wet ? 0.62 : 0.42;
	ALBEDO = paint * (1.0 + grain * 0.035);
	EMISSION = paint * (kind == 3.0 ? 2.4 : 0.08) + vec3(flash);
}
