// Folhas da selva: recorte pelo alfa, duas faces, balanço do vento e luz
// atravessando a folha (contra o sol ela acende em verde-amarelo).
shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://shaders/toon_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec3 tint : source_color = vec3(1.0);
uniform float variacao = 0.18;
uniform float vento = 0.06;
uniform float vento_vel = 1.3;
uniform float translucidez = 0.45;
uniform vec3 cor_contraluz : source_color = vec3(0.75, 0.95, 0.35);
uniform float corte = 0.45;

varying vec3 wpos;
varying float var_k;

void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// UV.y = 0 na ponta da folha, 1 no pecíolo: a ponta balança mais.
	float w = clamp(1.0 - UV.y, 0.0, 1.0);
	float ph = dot(o.xz, vec2(0.37, 0.53)) + wpos.y * 0.2;
	float s = sin(TIME * vento_vel + ph) + 0.4 * sin(TIME * vento_vel * 2.3 + ph * 1.7);
	VERTEX += (inverse(mat3(MODEL_MATRIX)) * vec3(s, 0.3 * sin(TIME * 1.7 + ph), s * 0.6)) * vento * w * w;
	var_k = fract(sin(dot(o.xz, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec4 t = texture(albedo_tex, UV);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = corte;
	vec3 c = t.rgb * tint * (1.0 - variacao + 2.0 * variacao * var_k);
	ALBEDO = c;
	BACKLIGHT = cor_contraluz * translucidez;
}

void light() {
	toon_light(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT);
	// contraluz em faixa
	float back = dot(-NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL && back > 0.1) {
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * BACKLIGHT * (back > 0.5 ? 1.0 : 0.5) * smoothstep(0.45, 0.55, ATTENUATION);
	}
}
