// Vista previa de un uniforme en la tienda (icono del soldado con el color cambiado).
shader_type canvas_item;
#include "res://shaders/recolor.gdshaderinc"

void fragment() {
	// COLOR ya trae el color de la textura por el modulate
	COLOR.rgb = rc_apply(COLOR.rgb, UV);
}
