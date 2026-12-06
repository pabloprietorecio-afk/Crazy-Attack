// Chorro de la pistola de agua (cuartel, entrega 2). Tubo de radio 1 y alto 1 (CylinderMesh sin
// tapas) estirado de la boquilla (arriba, +Y) al punto donde da el agua: agua azul translúcida con
// vetas blancas que corren hacia delante, borde más claro, una pequeña parábola y la punta que se
// deshace en gotas.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D fx_noise : filter_linear_mipmap, repeat_enable;
uniform float len_m = 10.0;     // largo del chorro en metros (para que las vetas no se estiren)
uniform float arc = 0.0;        // flecha de la parábola, en unidades del radio (eje local -Z = arriba)
uniform float fade = 1.0;

varying float along;
varying float around;

void vertex() {
	along = clamp(0.5 - VERTEX.y, 0.0, 1.0);   // 0 en la boquilla, 1 donde da
	around = atan(VERTEX.z, VERTEX.x) / 6.2832 + 0.5;
	float n = texture(fx_noise, vec2(around * 0.5, along * len_m * 0.08 - TIME * 1.6)).r;
	VERTEX.xz *= 0.78 + n * 0.5;
	VERTEX.z -= arc * 4.0 * along * (1.0 - along);
}

void fragment() {
	float n1 = texture(fx_noise, vec2(around, along * len_m * 0.12 - TIME * 2.6)).r;
	float n2 = texture(fx_noise, vec2(around * 2.0 + 0.37, along * len_m * 0.3 - TIME * 5.0)).r;
	float fres = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 1.5);
	float streak = smoothstep(0.55, 0.72, n2);
	vec3 deep = vec3(0.06, 0.42, 0.95);
	vec3 light = vec3(0.8, 0.95, 1.0);
	ALBEDO = mix(deep, light, clamp(fres * 0.55 + streak * 0.6 + n1 * 0.1, 0.0, 1.0));
	float a = 0.62 + 0.3 * fres + 0.2 * streak;
	float tail = 1.0 - smoothstep(0.72, 1.0, along + (n1 - 0.5) * 0.35);
	float head = smoothstep(0.0, 0.04, along);
	ALPHA = clamp(a * tail * head * fade, 0.0, 1.0);
}
