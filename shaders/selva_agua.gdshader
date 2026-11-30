// Igarapé: água escura e esverdeada com reflexo do céu nas bordas e ondinhas.
shader_type spatial;
render_mode specular_schlick_ggx, cull_back;
#include "res://shaders/toon_common.gdshaderinc"

uniform vec3 fundo : source_color = vec3(0.05, 0.12, 0.09);
uniform vec3 raso : source_color = vec3(0.18, 0.32, 0.22);
uniform vec3 ceu : source_color = vec3(0.6, 0.75, 0.7);

varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float a = vnoise(p * 1.6 + vec2(TIME * 0.35, TIME * 0.12));
	float b = vnoise(p * 3.1 - vec2(TIME * 0.2, -TIME * 0.4));
	vec3 n = normalize(vec3((a - 0.5) * 0.35, 1.0, (b - 0.5) * 0.35));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(fundo, raso, fbm(p * 0.3) * 0.6);
	EMISSION = ceu * fres * 0.35;
	ROUGHNESS = 0.08;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
