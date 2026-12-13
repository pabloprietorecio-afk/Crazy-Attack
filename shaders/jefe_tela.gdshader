shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tears : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D fibers : filter_linear_mipmap, repeat_enable;
uniform float saturacion;
uniform float brillo;
uniform float propia;
uniform int finish = 0;
uniform vec2 scar_offset = vec2(0.0);
uniform bool duck;
uniform bool colossal;
instance uniform float flash = 0.0;
instance uniform bool fine_detail = true;
instance uniform float damage = 0.0;

varying vec4 rip_uv;

void vertex() {
	vec2 p = UV2;
	bool head = p.y > 0.08;
	bool arm = abs(p.x) > (duck ? 0.185 : 0.205);
	vec2 center = duck ? vec2(-0.052,0.389) : vec2(-0.133,0.36);
	vec2 scale = duck ? vec2(0.25,0.21) : vec2(0.34,0.29);
	vec2 bounds = vec2(0.165,0.13);
	float stage = 1.0;
	if (!head && !arm) {
		center = duck ? vec2(0.0,-0.183) : vec2(-0.025,-0.105);
		scale = vec2(0.285,0.235);
		bounds = vec2(0.49,0.30);
		stage = 2.0;
	} else if (!head) {
		center = duck ? vec2(0.23,-0.185) : vec2(-0.315,-0.066);
		scale = vec2(0.19,0.24);
		bounds = vec2(0.836,0.15);
		stage = 3.0;
	}
	center += scar_offset;
	if (stage > 2.5 && scar_offset.x > 0.06) {
		center.x = 0.265;
	}
	vec2 q = (p-center)/scale;
	float edge = max(abs(q.x)/(3.0*bounds.y),abs(q.y)*2.0);
	float mask = COLOR.r*(1.0-smoothstep(0.82,0.98,edge));
	rip_uv = vec4(bounds.x+q.x/3.0,0.5-q.y,mask,stage);
	// Sólo la zona rota cambia de relieve y sigue la normal de la piel animada.
	if (fine_detail && damage >= stage && mask > 0.0 && finish == 0) {
		vec4 stuffing = textureLod(tears,rip_uv.xy,2.0);
		float tuft = smoothstep(0.27,0.74,stuffing.g)*stuffing.a;
		VERTEX += NORMAL*mask*(0.024*tuft-0.004*stuffing.a);
	}
	if (finish == 2 && damage > 0.5) {
		vec2 dent = p-scar_offset-vec2(-0.109,0.29);
		VERTEX -= NORMAL*COLOR.r*(1.0-smoothstep(0.0,0.072,length(dent)))*0.021;
	}
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	vec2 p = UV2;
	if (damage > 0.5 && finish == 0) {
		vec4 patch = texture(tears, rip_uv.xy);
		c = mix(c,patch.rgb*0.83,patch.a*rip_uv.z*step(rip_uv.w,damage+0.01));
	}
	float l = dot(c,vec3(0.299,0.587,0.114));
	c = clamp(mix(vec3(l),c,saturacion)*brillo,0.0,1.0);
	float rim = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	float fuzz = rim*rim;
	float enamel = duck ? COLOR.r * smoothstep(0.09,0.15,p.y)*(1.0-smoothstep(0.29,0.34,p.y)) : 0.0;
	// Contraste de las fibras en reposo. Los mipmaps funden el grano a distancia.
	if (fine_detail && finish == 0) {
		float fiber = texture(fibers, p*(duck ? 1.65 : 0.88)).r;
		float weave = duck ? (fiber-0.63)*1.32 : (fiber-0.85)*2.6;
		float cloth = 1.0-enamel;
		if (duck) {
			cloth *= smoothstep(-0.45,-0.36,p.y);
		}
		c *= 1.0 + clamp(weave,-0.35,0.35)*cloth;
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.84,0.36,enamel);
	SPECULAR = mix(0.17,0.52,enamel);
	vec3 light = colossal ? vec3(0.45,0.81,0.99) : vec3(1.0,0.71,0.42);
	EMISSION = c*propia + light*fuzz*(0.075+0.36*c)*(1.0-enamel)
		+ vec3(0.85,0.24,0.055)*clamp(flash,0.0,0.1)*(0.4+fuzz);
	if (finish != 0) {
		bool tin = finish == 2;
		bool wood = finish == 1;
		vec2 local = p - scar_offset;
		float grain = fine_detail ? texture(fibers,local*vec2(1.7,0.42)).r : 0.85;
		float edge = clamp((grain-0.85)*1.8,-0.28,0.24);
		ALBEDO = c*(1.0+edge*(wood ? 0.54 : 0.14));
		METALLIC = tin ? 0.44 : 0.0;
		ROUGHNESS = (wood ? 0.54 : (tin ? 0.29 : 0.37)) + edge*0.17;
		SPECULAR = wood ? 0.32 : 0.53;
		EMISSION = c*propia + vec3(0.92,0.26,0.07)*flash;
		if (damage > 0.5) {
			vec2 d = local - vec2(-0.109,0.29);
			if (damage >= 2.0 && p.y < 0.07) {
				d = local - vec2(0.032,-0.105);
			}
			if (damage >= 3.0 && abs(p.x)>0.20) {
				d = vec2(abs(p.x)-0.25,local.y+0.094);
			}
			float range_mask = (1.0-smoothstep(0.066,0.15,length(d)))*COLOR.r;
			float line = abs(d.x - abs(d.y)*0.45 + 0.012*sin(d.y*92.0)+edge*0.022);
			float split = (1.0-smoothstep(0.003,0.010,line))*range_mask;
			float scuff = (1.0-smoothstep(0.008,0.028,line))*range_mask;
			vec3 under = wood ? vec3(0.75,0.42,0.18) : vec3(0.56,0.58,0.63);
			ALBEDO = mix(mix(ALBEDO,under,scuff),vec3(0.038,0.022,0.017),split);
			EMISSION *= 1.0-split;
			ROUGHNESS += 0.31*scuff;
		}
	}
	if (colossal) {
		float d = length(p-vec2(0.102,0.261));
		float iris = (1.0-smoothstep(0.015,0.024,d))*COLOR.r;
		float pupil = smoothstep(0.004,0.009,d);
		ALBEDO *= 1.0-iris;
		EMISSION = mix(EMISSION,vec3(0.47,1.0,0.044)*pupil*(1.15+0.21*sin(TIME*4.0)),iris);
	}
}
