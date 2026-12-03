shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;

// Trazadora: un cuadrado estirado a lo largo de la bala que siempre mira a la cámara.
// Núcleo blanco muy caliente en la punta y estela de color que se apaga hacia atrás.
// El color va en INSTANCE_CUSTOM (naranja normal, azul con el fusil mejorado, rosa en superdisparo).

varying vec4 tint;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 zax = MODEL_MATRIX[2].xyz;
	float len = length(zax);
	vec3 dir = -zax / max(len, 0.0001);
	float wid = length(MODEL_MATRIX[0].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - c);
	vec3 side = normalize(cross(dir, to_cam));
	VERTEX = c + side * (UV.x - 0.5) * wid + dir * (0.5 - UV.y) * len;
	tint = INSTANCE_CUSTOM;
}

void fragment() {
	float head = 1.0 - UV.y;                 // 1 en la punta, 0 al final de la estela
	float w = 1.0 - abs(UV.x - 0.5) * 2.0;   // 1 en el centro del rayo
	float trail = pow(head, 1.4) * smoothstep(1.0, 0.94, head);
	// halo de color que tapa el fondo (se ve igual sobre el suelo claro) y núcleo blanco que suma
	float a = clamp(pow(w, 1.3) * trail * 0.95, 0.0, 1.0);
	float core = pow(w, 8.0) * smoothstep(0.3, 1.0, head) * smoothstep(1.0, 0.94, head);
	float tip = smoothstep(0.8, 0.95, head) * smoothstep(1.0, 0.95, head) * pow(w, 3.0);
	ALBEDO = tint.rgb * a * 1.25 + vec3(1.0, 0.97, 0.88) * (core * 1.6 + tip * 1.2);
	ALPHA = a;
}
