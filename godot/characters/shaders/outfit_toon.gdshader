// Anime look: the same fighter body as outfit.gdshader, lit in hard cel bands (cel_light.gdshaderinc). An ink outline
// is drawn by outline.gdshader as the next pass.
shader_type spatial;
render_mode specular_disabled;

#define TOON
#include "res://characters/shaders/cel_light.gdshaderinc"
#include "res://characters/shaders/outfit_body.gdshaderinc"
// body include rev 7
