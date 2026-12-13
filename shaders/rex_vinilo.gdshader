shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform float flash = 0.0;
instance uniform float damage = 0.0;
instance uniform float sweep = 0.0;
instance uniform bool fine_detail = true;
varying vec3 mold_position;

void vertex() {
	mold_position = VERTEX;
	// La cola comparte la malla del torso con sus placas.
	float tip = smoothstep(0.35,1.02,-VERTEX.z)*smoothstep(0.08,0.76,VERTEX.x);
	VERTEX.xz += vec2(0.12,0.21)*sweep*tip;
}

void fragment() {
	float kind = round(COLOR.a * 10.0);
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = pow(paint, vec3(2.2));
	}
	// Grano del molde. Desaparece antes de que su frecuencia alcance un píxel.
	vec3 q = mold_position * 260.0;
	float grain = fine_detail ? sin(q.x + sin(q.z)) * sin(q.y + q.z * 0.73) : 0.0;
	grain *= 1.0 - smoothstep(0.7, 2.4, length(fwidth(q)));
	bool wet = paint.g > paint.r * 1.25 && paint.g > paint.b * 1.6;
	ROUGHNESS = wet ? 0.17 : (kind == 4.0 ? 0.78 : 0.38 + grain * 0.07);
	SPECULAR = wet ? 0.62 : 0.42;
	ALBEDO = paint * (1.0 + grain * 0.035);
	if (damage>0.5 && !wet) {
		vec2 d = mold_position.xy - vec2(0.12,0.14);
		float crease = abs(d.x + 0.52*d.y + sin(d.y*58.0)*0.023);
		float tear = (1.0-smoothstep(0.002,0.008+0.004*damage,crease))*(1.0-smoothstep(0.04,damage*0.12,length(d)));
		ALBEDO = mix(ALBEDO,vec3(0.052,0.021,0.023),tear);
		ROUGHNESS += 0.28*tear;
	}
	EMISSION = paint * (kind == 3.0 ? 2.4 : 0.08) + vec3(flash);
}
