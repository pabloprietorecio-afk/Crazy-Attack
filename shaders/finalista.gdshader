shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

instance uniform float flash = 0.0;
instance uniform float damage = 0.0;
instance uniform bool fine_detail = true;
instance uniform float variation = 0.0;
varying vec3 local_point;
varying vec3 local_normal;

void vertex() {
	local_point = VERTEX;
	local_normal = NORMAL;
}

float hash_cell(vec3 p) {
	p = fract(p * vec3(0.1031, 0.11369, 0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float mottling(vec3 p) {
	vec3 i = floor(p);
	vec3 w = smoothstep(vec3(0.0), vec3(1.0), fract(p));
	return mix(mix(mix(hash_cell(i), hash_cell(i + vec3(1,0,0)), w.x),
		mix(hash_cell(i + vec3(0,1,0)), hash_cell(i + vec3(1,1,0)), w.x), w.y),
		mix(mix(hash_cell(i + vec3(0,0,1)), hash_cell(i + vec3(1,0,1)), w.x),
		mix(hash_cell(i + vec3(0,1,1)), hash_cell(i + vec3(1,1,1)), w.x), w.y), w.z);
}

void fragment() {
	float kind = round(COLOR.a * 10.0);
	vec3 paint = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb, vec3(2.2));
	// Choose the plane most nearly parallel to the shell. No UVs in the merged rigs.
	vec3 axis = abs(normalize(local_normal));
	vec2 uv = axis.x > max(axis.y, axis.z) ? local_point.zy :
		(axis.y > axis.z ? local_point.xz : local_point.xy);
	vec2 yarn = uv * 540.0;
	float visible = 1.0 - smoothstep(0.55, 2.4, max(fwidth(yarn.x), fwidth(yarn.y)));
	float warp = sin(yarn.x + 0.65 * sin(yarn.y));
	float weft = sin(yarn.y - 0.45 * sin(yarn.x));
	float weave = warp * weft * visible;
	bool fabric = kind < 0.5 || kind == 5.0;
	float grain = sin(dot(local_point, vec3(137.0, 211.0, 83.0)) + warp) * visible;
	float stain = fine_detail ? mottling(local_point * 11.0) * 0.68 + mottling(local_point * 33.0) * 0.32 : 0.55;
	float rubbed = smoothstep(0.53, 0.81, stain);
	float occlusion = smoothstep(-0.88, 0.72, dot(normalize(local_normal), normalize(vec3(-0.25, 0.92, 0.36))));
	float wear = fabric ? 0.20 : 0.11;
	vec3 pigment = paint * (1.0 - wear * (1.0 - smoothstep(0.18, 0.72, stain)));
	pigment = mix(pigment, mix(paint, vec3(0.83,0.73,0.57), 0.06), rubbed);
	ALBEDO = pigment * mix(0.62, 0.95, occlusion) * (1.0 + (fabric ? 0.25 * weave : 0.045 * grain));
	ROUGHNESS = fabric ? 0.91 : (kind == 1.0 ? 0.29 : (kind == 6.0 ? 0.48 : 0.72));
	SPECULAR = fabric ? 0.19 : 0.49;
	if (damage>0.5) {
		vec2 d = uv - vec2(variation, -0.035);
		float cut = abs(d.x-0.48*d.y + sin(d.y*81.0)*0.012 + (stain-.5)*.032);
		float mask = (1.0-smoothstep(0.03,0.052*damage+0.035,length(d)));
		float chip = mask*(1.0-smoothstep(.003,.008*damage,cut));
		ALBEDO = mix(ALBEDO, fabric ? vec3(.87,.75,.59) : vec3(.085,.04,.031), chip);
		ROUGHNESS = mix(ROUGHNESS,0.86,chip);
	}
	float nap = fabric ? pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 2.0) : 0.0;
	EMISSION = pigment * (0.05 + nap * 0.16 + (kind == 3.0 ? 1.4 : 0.0)) + vec3(flash);
}
