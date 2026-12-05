// Experimento modelo por IA (5 dic): la textura de TRELLIS trae la luz de la foto ya pintada y
// con la luz del juego encima salía apagada. Se sube color y brillo, se deja una parte sin
// sombrear (emisión) para que se vea luminoso como en la referencia, y el aviso de los
// impactos va aquí mismo (una sola pasada).
shader_type spatial;
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float saturacion = 1.1;
uniform float brillo = 1.12;
uniform float propia = 0.3;   // parte de luz propia (no depende del sol ni de la sombra)
instance uniform float flash = 0.0;

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = clamp(mix(vec3(l), c, saturacion) * brillo, 0.0, 1.0);
	ALBEDO = c;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	// impactos: solo un toque rojizo muy leve (Pablo: el destello blanco lo lavaba entero)
	EMISSION = c * propia + vec3(0.5, 0.08, 0.04) * clamp(flash, 0.0, 0.1);
}
