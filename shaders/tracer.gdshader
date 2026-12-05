shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;

// Trazadora: un cuadrado estirado a lo largo de la bala que siempre mira a la cámara.
// Núcleo blanco muy caliente en la punta y estela de color que se apaga hacia atrás.
// El color va en INSTANCE_CUSTOM (naranja normal, azul con el fusil mejorado, rosa en superdisparo).

varying vec4 tint;
// 5 dic (Pablo: «las balas con ese suelo blanco no se ven nada»): borde oscuro alrededor de la
// estela, que la recorta sobre suelos claros (la lona del cuadrilátero, la nieve, la arena)
const float RIM_K = 1.5;
const vec3 RIM_COL = vec3(0.05, 0.07, 0.16);

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec3 zax = MODEL_MATRIX[2].xyz;
	float len = length(zax);
	vec3 dir = -zax / max(len, 0.0001);
	float wid = length(MODEL_MATRIX[0].xyz);
	vec3 to_cam = normalize(CAMERA_POSITION_WORLD - c);
	vec3 side = normalize(cross(dir, to_cam));
	// el cuadrado es algo más ancho que la bala para que quepa su borde oscuro
	VERTEX = c + side * (UV.x - 0.5) * wid * RIM_K + dir * (0.5 - UV.y) * len;
	tint = INSTANCE_CUSTOM;
}

void fragment() {
	float head = 1.0 - UV.y;                 // 1 en la punta, 0 al final de la estela
	float wr = 1.0 - abs(UV.x - 0.5) * 2.0;  // 1 en el centro del cuadrado, 0 en su borde
	float w = clamp((wr - (1.0 - 1.0 / RIM_K)) * RIM_K, 0.0, 1.0);   // 1 en el centro del rayo
	float trail = pow(head, 1.4) * smoothstep(1.0, 0.94, head);
	// halo de color que tapa el fondo y núcleo blanco que suma
	float a = clamp(pow(w, 1.3) * trail * 0.95, 0.0, 1.0);
	float core = pow(w, 8.0) * smoothstep(0.3, 1.0, head) * smoothstep(1.0, 0.94, head);
	float tip = smoothstep(0.8, 0.95, head) * smoothstep(1.0, 0.95, head) * pow(w, 3.0);
	// borde oscuro: una franja fina por fuera del halo, más marcada cerca de la punta
	float rim = smoothstep(0.0, 0.16, wr) * (1.0 - smoothstep(0.2, 0.42, wr));
	float ra = rim * 0.75 * pow(head, 0.8) * smoothstep(1.0, 0.94, head);
	vec3 col = tint.rgb * a * 1.25 + vec3(1.0, 0.97, 0.88) * (core * 1.6 + tip * 1.2);
	ALBEDO = col + RIM_COL * ra * (1.0 - a);
	ALPHA = clamp(a + ra * (1.0 - a), 0.0, 1.0);
}
