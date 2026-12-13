shader_type spatial;
render_mode cull_back;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
instance uniform bool fine_detail = true;
instance uniform float damage = 0.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float brass = step(COLOR.b, COLOR.r);
	vec2 p = local_pos.xy;
	float grain_r = fine_detail ? texture(grain, p*1.6).r : 0.55;
	float edge = 1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0);
	float chips = smoothstep(0.88,0.96,grain_r + edge*0.19 + damage*0.038);
	float cut = abs(p.y-0.65*p.x-0.116+0.011*sin(48.0*p.x));
	float crack = (1.0-smoothstep(0.003,0.009,cut))*step(2.0,damage);
	float bevel = (1.0-smoothstep(0.008,0.014,cut))*step(2.0,damage);
	vec3 metal = mix(base,vec3(0.58,0.49,0.36),chips*0.78);
	metal += bevel*vec3(0.22,0.19,0.14);
	ALBEDO = mix(metal,vec3(0.026,0.013,0.009),crack);
	ROUGHNESS = 0.26+chips*0.26;
	METALLIC = 0.18+0.32*brass;
	SPECULAR = 0.52;
	EMISSION = ALBEDO*(0.25+edge*edge*0.6) + vec3(0.05,0.12,0.16)*edge*edge;
}
