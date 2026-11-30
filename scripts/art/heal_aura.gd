class_name HealAura
extends Node3D
## Aura de cura da Forma Fênix: o chão inteiro em volta do Fênix pega fogo
## com chamas baixas azuis e douradas (sem anel desenhado na borda).
## pulse() solta uma onda dourada do centro a cada tique de cura.

const GROUND_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return vnoise(p) * 0.5 + vnoise(p * 2.1 + 3.1) * 0.3 + vnoise(p * 4.3 + 7.7) * 0.2; }
uniform float fade = 1.0;
uniform float pulse = 0.0;
uniform float radius = 6.0;
uniform vec4 col_a : source_color = vec4(0.15, 0.45, 1.0, 1.0);
uniform vec4 col_b : source_color = vec4(1.0, 0.8, 0.4, 1.0);
// Chão em brasa: manchas de fogo azul com veios dourados que se mexem.
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec2 w = p * radius;
	float n = fbm(w * 0.7 + vec2(TIME * 0.35, -TIME * 0.5));
	float n2 = fbm(w * 1.6 - vec2(TIME * 0.9, TIME * 0.3));
	// Borda irregular e suave: o fogo vai rareando, sem linha.
	float body = smoothstep(1.0, 0.72, r + (n - 0.5) * 0.25);
	float veins = smoothstep(0.04, 0.0, abs(n2 - 0.55)) * body;
	float a = body * (0.018 + 0.035 * n) + veins * 0.055;
	vec3 c = mix(col_a.rgb, col_b.rgb, clamp(veins + 0.2 * n, 0.0, 1.0));
	float wave = smoothstep(0.07, 0.0, abs(r - pulse)) * (1.0 - pulse) * step(0.01, pulse);
	a += wave * 0.6;
	c = mix(c, col_b.rgb, wave);
	ALBEDO = c * 2.5;
	ALPHA = clamp(a * fade, 0.0, 1.0);
}
"""

const FLAME_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
uniform float fade = 1.0;
uniform vec4 col_a : source_color = vec4(0.15, 0.45, 1.0, 1.0);
uniform vec4 col_b : source_color = vec4(1.0, 0.8, 0.4, 1.0);
varying float seed;
// Cada chama é um quadro virado para a câmera só no eixo Y (fica em pé).
void vertex() {
	seed = INSTANCE_CUSTOM.x;
	vec3 cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	vec3 fwd = normalize(vec3(cam.x, 0.0, cam.z));
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	VERTEX = right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
}
void fragment() {
	float t = TIME * (1.4 + seed) + seed * 20.0;
	float h = 1.0 - UV.y;
	float x = UV.x - 0.5;
	float n = vnoise(vec2(UV.x * 4.0 + seed * 9.0, h * 3.0 - t * 1.8));
	float sway = (vnoise(vec2(seed * 5.0, t * 0.7)) - 0.5) * 0.25 * h;
	float n2 = vnoise(vec2(UV.x * 9.0 - seed * 4.0, h * 6.0 - t * 3.0));
	float width = mix(0.36, 0.08, h) * (0.6 + 0.8 * n);
	float tongue = smoothstep(width, 0.0, abs(x - sway));
	tongue *= smoothstep(0.95, 0.35 + 0.35 * n2, h);
	tongue *= 0.55 + 0.6 * n2;
	vec3 c = mix(col_b.rgb, col_a.rgb, smoothstep(0.0, 0.45, h));
	ALBEDO = c * 1.6;
	ALPHA = clamp(tongue * 0.4 * fade, 0.0, 1.0);
}
"""

static var _shaders: Dictionary = {}

var radius: float = 6.0
var flame_count: int = 170
var flame_height: float = 0.55
var fade: float = 1.0
var _ground_mat: ShaderMaterial
var _flame_mat: ShaderMaterial
var _pulse_t: float = 1.0


static func _shader(code: String) -> Shader:
	if not _shaders.has(code):
		var s := Shader.new()
		s.code = code
		_shaders[code] = s
	return _shaders[code]


func _ready() -> void:
	top_level = true
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.0, radius * 2.0)
	ground.mesh = plane
	ground.position.y = 0.04
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = _shader(GROUND_SHADER)
	_ground_mat.set_shader_parameter("radius", radius)
	ground.material_override = _ground_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	_build_flames()
	_build_embers()


## Chamas baixas espalhadas pelo círculo inteiro, mais ralas na borda.
func _build_flames() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(0.65, flame_height)
	q.center_offset = Vector3(0, flame_height * 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = flame_count
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in flame_count:
		# Distribuição uniforme no disco (raiz quadrada no raio).
		var d := sqrt(rng.randf()) * radius * 0.95
		var a := rng.randf() * TAU
		var edge := d / radius
		var s := rng.randf_range(0.7, 1.3) * lerpf(1.0, 0.55, edge * edge)
		var b := Basis.IDENTITY.scaled(Vector3(s, s * rng.randf_range(0.8, 1.25), s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(cos(a) * d, 0.02, sin(a) * d)))
		mm.set_instance_custom_data(i, Color(rng.randf(), 0, 0, 0))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	_flame_mat = ShaderMaterial.new()
	_flame_mat.shader = _shader(FLAME_SHADER)
	mmi.material_override = _flame_mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-radius, -0.5, -radius), Vector3(radius * 2.0, 2.0, radius * 2.0))
	add_child(mmi)


## Brasas subindo de todo o chão em chamas.
func _build_embers() -> void:
	var p := CPUParticles3D.new()
	p.amount = 28
	p.lifetime = 1.4
	p.preprocess = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = radius * 0.9
	p.emission_ring_inner_radius = 0.0
	p.emission_ring_height = 0.1
	p.position.y = 0.15
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.8
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.8, 0.4))
	grad.set_color(1, Color(0.3, 0.6, 1.0, 0.0))
	p.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Game._flare_texture()
	q.material = m
	p.mesh = q
	add_child(p)


## Onda dourada que sai do centro a cada tique de cura.
func pulse() -> void:
	_pulse_t = 0.0


func _process(delta: float) -> void:
	var parent := get_parent() as Node3D
	if parent != null:
		global_position = parent.global_position
	if _pulse_t < 1.0:
		_pulse_t = minf(1.0, _pulse_t + delta / 0.7)
	_ground_mat.set_shader_parameter("pulse", _pulse_t if _pulse_t < 1.0 else 0.0)
	_ground_mat.set_shader_parameter("fade", fade)
	_flame_mat.set_shader_parameter("fade", fade)
