shader_type spatial;
// Grietas y socavón pintados sobre la pista donde golpea un gigante (ronda 12).
// grow (0–1) descubre la grieta desde el punto del golpe: en círculo (modo 0) o a lo largo de
// la grieta, desde el borde de abajo de la textura (modo 1). El modo 2 sale entero.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform int mode = 0;
instance uniform float grow = 1.0;
instance uniform float fade = 1.0;

void fragment() {
	vec4 c = texture(tex, UV);
	float d = mode == 0 ? length(UV - vec2(0.5)) * 2.0 : (mode == 1 ? 1.0 - UV.y : 0.0);
	float vis = 1.0 - smoothstep(grow - 0.05, grow, d);
	ALBEDO = c.rgb * tint.rgb;
	ROUGHNESS = 0.95;
	ALPHA = c.a * vis * fade;
}
