// Sprites animados para MultiMesh (pelotón de soldados sacado de vídeo).
// Cada instancia mira a la cámara conservando su escala; INSTANCE_CUSTOM.r = fotograma / total.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, alpha_to_coverage;
#include "res://shaders/recolor.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap;
uniform vec2 grid = vec2(1.0, 1.0);
uniform float frames = 1.0;
// gráficos ALTOS: algo menos de desenfoque al encoger la hoja (main.gd, _apply_gfx)
global uniform float sprite_lod_bias;

void vertex() {
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * sx, INV_VIEW_MATRIX[1] * sy, INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	float f = mod(floor(INSTANCE_CUSTOM.r * frames + 0.001), frames);
	vec2 cell = vec2(mod(f, grid.x), floor(f / grid.x));
	UV = (UV + cell) / grid;
}

void fragment() {
	vec4 c = texture(atlas, UV, sprite_lod_bias);
	ALBEDO = rc_apply(c.rgb, fract(UV * grid));
	ALPHA = c.a;
	// 0,3 y no 0,5: con mipmaps el contorno negro se comía de lejos (ronda 11)
	ALPHA_SCISSOR_THRESHOLD = 0.3;
	// con antialiasing (MSAA) el contorno del recorte sale suavizado en vez de en escalera
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(atlas, 0));
}
