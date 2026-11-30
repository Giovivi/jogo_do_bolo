// Chão da selva: musgo e folhas secas misturados por ruído, trilha de terra
// batida (cor do vértice, canal R) e poças escuras perto da água (canal G).
shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/toon_common.gdshaderinc"

uniform sampler2D musgo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D musgo_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D folhas_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D folhas_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D trilha_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D trilha_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float size_musgo = 3.0;
uniform float size_folhas = 2.5;
uniform float size_trilha = 2.5;
uniform vec3 tint_musgo : source_color = vec3(1.0);
uniform vec3 tint_folhas : source_color = vec3(1.0);
uniform vec3 tint_trilha : source_color = vec3(1.0);

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 vcol;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vcol = COLOR;
}

void fragment() {
	vec2 p = wpos.xz;
	float n = fbm(p * 0.12) ;
	float n2 = vnoise(p * 0.9);
	float w_f = smoothstep(0.42, 0.62, n + (n2 - 0.5) * 0.15);
	vec3 cm = texture(musgo_tex, p / size_musgo).rgb * tint_musgo;
	vec3 cf = texture(folhas_tex, p / size_folhas).rgb * tint_folhas;
	vec3 nm = texture(musgo_nrm, p / size_musgo).rgb;
	vec3 nf = texture(folhas_nrm, p / size_folhas).rgb;
	vec3 col = mix(cm, cf, w_f);
	vec3 nmap = mix(nm, nf, w_f);
	// trilha: borda irregular
	float tr = smoothstep(0.35, 0.65, vcol.r + (n2 - 0.5) * 0.35);
	vec3 ct = texture(trilha_tex, p / size_trilha).rgb * tint_trilha;
	col = mix(col, ct, tr);
	nmap = mix(nmap, texture(trilha_nrm, p / size_trilha).rgb, tr);
	// lama úmida
	col *= 1.0 - 0.45 * vcol.g;
	ALBEDO = col;
	vec3 nw = box_normal(nmap, wnorm, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
}

void light() {
	toon_light(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT);
}
