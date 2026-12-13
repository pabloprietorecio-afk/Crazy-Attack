shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tears : source_color, filter_linear_mipmap, repeat_disable;
uniform float saturacion;
uniform float brillo;
uniform float propia;
uniform bool duck;
uniform bool colossal;
instance uniform float flash = 0.0;
instance uniform float damage = 0.0;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec2 p = UV2;
	// Un solo acceso al atlas. Cada zona ocupa una banda distinta del peluche.
	if (damage > 0.5) {
		bool head = p.y > 0.08;
		bool arm = abs(p.x) > (duck ? 0.185 : 0.205);
		vec2 center = duck ? vec2(-0.114,0.365) : vec2(-0.133,0.36);
		vec2 scale = vec2(0.34,0.29);
		vec2 bounds = vec2(0.165,0.13);
		float stage = 1.0;
		if (!head && !arm) {
			center = duck ? vec2(0.0,-0.183) : vec2(-0.025,-0.105);
			scale = vec2(0.32,0.24);
			bounds = vec2(0.49,0.30);
			stage = 2.0;
		} else if (!head) {
			center = duck ? vec2(0.25,-0.162) : vec2(-0.29,-0.094);
			scale = vec2(0.19,0.24);
			bounds = vec2(0.836,0.15);
			stage = 3.0;
		}
		vec2 q = (p-center)/scale;
		vec4 patch = texture(tears,vec2(bounds.x+q.x/3.0,0.5-q.y));
		float edge = max(abs(q.x)/(3.0*bounds.y),abs(q.y)*2.0);
		c = mix(c,patch.rgb,patch.a*COLOR.r*step(stage,damage)*(1.0-smoothstep(0.87,1.0,edge)));
	}
	float l = dot(c,vec3(0.299,0.587,0.114));
	c = clamp(mix(vec3(l),c,saturacion)*brillo,0.0,1.0);
	float rim = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	float fuzz = rim*rim;
	float enamel = duck ? COLOR.r * smoothstep(0.09,0.15,p.y)*(1.0-smoothstep(0.29,0.34,p.y)) : 0.0;
	ALBEDO = c;
	ROUGHNESS = mix(0.84,0.36,enamel);
	SPECULAR = mix(0.17,0.52,enamel);
	vec3 light = colossal ? vec3(0.45,0.81,0.99) : vec3(1.0,0.71,0.42);
	EMISSION = c*propia + light*fuzz*(0.075+0.36*c)*(1.0-enamel)
		+ vec3(0.85,0.24,0.055)*clamp(flash,0.0,0.1)*(0.4+fuzz);
}
