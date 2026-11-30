class_name MissilChefe
extends Node3D
## Míssil da Chuva de Mísseis do Sentinela: sobe do casulo do ombro, faz uma
## curva e cai no círculo laranja marcado no chão. A Rajada da Mistral
## (E) devolve o míssil contra o chefe enquanto ele ainda está no ar.

const RAIO := 2.2
const DANO := 12.0
const DANO_DEVOLVIDO := 40.0

var boss: Node3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _time := 1.0
var _t := 0.0
var _aviso: AvisoChao
var _back := false
var _back_from := Vector3.ZERO
var _back_t := 0.0
var _by: Node
var _trail: GPUParticles3D


static func lancar(parent: Node, p_boss: Node3D, from: Vector3, to: Vector3, seconds: float) -> MissilChefe:
	var m := MissilChefe.new()
	m.boss = p_boss
	m._from = from
	m._to = to
	m._time = seconds
	parent.add_child(m)
	m.global_position = from
	m._aviso = AvisoChao.disco(parent, to, RAIO, Color(1.0, 0.55, 0.12))
	return m


func _ready() -> void:
	add_to_group("misseis_chefe")
	var body := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.08
	cm.bottom_radius = 0.16
	cm.height = 0.9
	cm.radial_segments = 8
	body.mesh = cm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.35, 0.37, 0.4)
	m.metallic = 0.7
	m.roughness = 0.4
	body.material_override = m
	body.rotation_degrees.x = 90
	add_child(body)
	var tip := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.24
	tip.mesh = sm
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(1.0, 0.6, 0.2) * 3.0
	tip.material_override = gm
	tip.position = Vector3(0, 0, 0.5)
	add_child(tip)
	_trail = GPUParticles3D.new()
	_trail.amount = 40
	_trail.lifetime = 0.5
	_trail.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.vertex_color_use_as_albedo = true
	q.material = qm
	_trail.draw_pass_1 = q
	var pm := ParticleProcessMaterial.new()
	pm.gravity = Vector3(0, 0.5, 0)
	pm.initial_velocity_min = 0.1
	pm.initial_velocity_max = 0.4
	pm.spread = 180.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	g.colors = PackedColorArray([Color(1, 0.8, 0.4, 0.9), Color(0.6, 0.6, 0.6, 0.5), Color(0.3, 0.3, 0.3, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	_trail.process_material = pm
	_trail.position = Vector3(0, 0, 0.5)
	add_child(_trail)


func can_reflect() -> bool:
	return not _back and _t > 0.15


## A Rajada da Mistral pegou o míssil: ele volta para o peito do chefe.
func refletir(by: Node) -> void:
	if _back:
		return
	_back = true
	_by = by
	_back_from = global_position
	_back_t = 0.0
	if is_instance_valid(_aviso):
		_aviso.fade_out(0.1)
	Game.float_mark(global_position + Vector3(0, 0.6, 0), "DEVOLVIDO!", Color(0.6, 0.95, 1.0))


func _physics_process(delta: float) -> void:
	if _back:
		_back_t += delta / 0.6
		if not is_instance_valid(boss) or boss.get("is_dead"):
			queue_free()
			return
		var target: Vector3 = boss.modelo.core_point() if boss.get("modelo") != null else boss.global_position + Vector3(0, 6, 0)
		var p := _back_from.lerp(target, clampf(_back_t, 0.0, 1.0)) + Vector3(0, sin(_back_t * PI) * 2.0, 0)
		_face(p)
		global_position = p
		if _back_t >= 1.0:
			_explode_fx(global_position, 1.8)
			(boss as Actor).take_damage(DANO_DEVOLVIDO, _by, {"strength": Impact.STRONG, "ability": true})
			queue_free()
		return
	_t += delta
	var k := clampf(_t / _time, 0.0, 1.0)
	if is_instance_valid(_aviso):
		_aviso.set_progress(k)
	# Sobe alto e cai quase reto no alvo.
	var peak := maxf(_from.y, _to.y) + 9.0
	var flat := _from.lerp(_to, smoothstep(0.15, 1.0, k))
	var y := lerpf(_from.y, peak, smoothstep(0.0, 0.35, k)) if k < 0.35 else lerpf(peak, _to.y, pow((k - 0.35) / 0.65, 2.0))
	var p := Vector3(flat.x, y, flat.z)
	_face(p)
	global_position = p
	if k >= 1.0:
		_explode()


func _face(next: Vector3) -> void:
	var d := next - global_position
	if d.length() > 0.001:
		look_at(global_position - d, Vector3.UP if absf(d.normalized().y) < 0.98 else Vector3.RIGHT)


func _explode() -> void:
	_explode_fx(_to, RAIO)
	Sfx.play("chefe_missil_explosao", _to + Vector3(0, 0.5, 0), -2.0, 0.08, 0.05, 4)
	if Game.party != null:
		for h in Game.party.living_heroes():
			if h.global_position.y < 1.6 and Game.flat_distance(h.global_position, _to) <= RAIO + h.body_radius:
				var d := h.global_position - _to
				d.y = 0.0
				h.take_damage(DANO, boss, {"strength": Impact.STRONG, "dir": d.normalized() if d.length() > 0.01 else Vector3.FORWARD, "push": 2.0})
	if is_instance_valid(_aviso):
		_aviso.fade_out(0.1)
	queue_free()


func _explode_fx(at: Vector3, r: float) -> void:
	Game.flash_ring(Vector3(at.x, 0.06, at.z), r, Color(1.0, 0.55, 0.15, 0.85), 0.3)
	var s := SphereMesh.new()
	s.radius = r * 0.45
	s.height = r * 0.9
	var orb := Game.flash_shape(s, Transform3D(Basis.IDENTITY, at + Vector3(0, 0.6, 0)), Color(1.0, 0.8, 0.45, 0.85), 0.22)
	if orb != null:
		orb.create_tween().tween_property(orb, "scale", Vector3.ONE * 1.6, 0.22)
	Game.shake(0.12, 0.12)
