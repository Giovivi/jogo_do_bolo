// Superfícies da selva (casca, pedra, ferro, madeira cortada): foto do
// ambientCG pela UV da malha (ou projetada pelo mundo), musgo por cima
// nas faces viradas para cima, luz em faixas igual ao resto do jogo.
shader_type spatial;
render_mode specular_disabled;
#include "res://shaders/toon_common.gdshaderinc"

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 uv_scale = vec2(1.0);
// true: projeta a foto pelo mundo (pedras e caixas sem UV própria).
uniform bool triplanar = false;
uniform float tri_size = 2.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float normal_strength = 1.0;
uniform sampler2D moss_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float moss_amount = 0.0;
uniform float moss_size = 1.5;
uniform vec3 moss_tint : source_color = vec3(1.0);
// Musgo também na base (até esta altura em metros acima do chão local).
uniform float moss_base = 0.0;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;
// Brasa do corte do Feixe: brilho na borda do disco (UV radial 0,5).
uniform float calor = 0.0;
// Ferrugem escorrida (caixa de ferro): mistura uma 2ª foto por ruído.
uniform sampler2D rust_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic, hint_default_white;
uniform float rust_amount = 0.0;

varying vec3 wpos;
varying vec3 wnorm;
varying vec3 lpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	lpos = VERTEX;
}

vec3 tri_sample(sampler2D t, vec3 p, vec3 n, float size) {
	vec3 w = pow(abs(n), vec3(6.0));
	w /= (w.x + w.y + w.z);
	return texture(t, p.zy / size).rgb * w.x + texture(t, p.xz / size).rgb * w.y + texture(t, p.xy / size).rgb * w.z;
}

void fragment() {
	vec3 col;
	if (triplanar) {
		col = tri_sample(albedo_tex, wpos, wnorm, tri_size);
		vec2 tuv = box_uv(wpos, wnorm) / tri_size;
		vec3 nw = box_normal(texture(normal_tex, tuv).rgb, wnorm, normal_strength);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	} else {
		col = texture(albedo_tex, UV * uv_scale).rgb;
		NORMAL_MAP = texture(normal_tex, UV * uv_scale).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}
	col *= tint;
	if (rust_amount > 0.0) {
		float r = smoothstep(0.45, 0.7, fbm(wpos.xz * 0.7 + wpos.y * vec2(0.3, 1.6)));
		vec3 rc = tri_sample(rust_tex, wpos, wnorm, 1.5);
		col = mix(col, rc, clamp(r * rust_amount, 0.0, 1.0));
	}
	if (moss_amount > 0.0) {
		float up = smoothstep(0.15, 0.75, wnorm.y);
		float base = moss_base > 0.0 ? smoothstep(moss_base, moss_base * 0.3, lpos.y) * 0.8 : 0.0;
		float n = fbm(wpos.xz * 0.9 + wpos.y * 0.6);
		float m = clamp((max(up, base) * 1.25 - 0.25 + (n - 0.5) * 0.9) * moss_amount, 0.0, 1.0);
		m = smoothstep(0.3, 0.6, m);
		vec3 mc = tri_sample(moss_tex, wpos, wnorm, moss_size) * moss_tint;
		col = mix(col, mc, m);
	}
	ALBEDO = col;
	vec3 em = emission_color * emission_energy;
	if (calor > 0.0) {
		float rr = length(UV - vec2(0.5)) * 2.0;
		float rim = smoothstep(0.55, 0.95, rr);
		float flick = 0.8 + 0.2 * sin(TIME * 9.0 + rr * 20.0);
		em += mix(vec3(1.0, 0.35, 0.1), vec3(1.0, 0.85, 0.6), rim) * (0.25 + rim * 2.2) * calor * flick;
	}
	EMISSION = em;
}

void light() {
	toon_light(NORMAL, LIGHT, LIGHT_COLOR, ATTENUATION, LIGHT_IS_DIRECTIONAL, DIFFUSE_LIGHT);
}
