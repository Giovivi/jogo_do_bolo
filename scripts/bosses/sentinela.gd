class_name Sentinela
extends Enemy
## Sentinela Ômega: chefe da missão 3 (Fábrica Ômega). Robô de ~9 m com
## 12 poderes em 3 fases (prancha chefe-missao3-v2):
##   Fase 1 Blindado (100-66%): Pisão Sísmico, Varredura Laser, Punho Foguete,
##     Campo Supressor.
##   Fase 2 Arsenal (66-33%): Chuva de Mísseis, Drones de Reforço, Ímã
##     Gravitacional (+ Pisão), Grade Elétrica, Escudo Adaptativo; mantém
##     Pisão e Laser.
##   Fase 3 Sobrecarga (33-0%): Ondas de Calor, Laser Duplo Giratório,
##     Investida Turbo; mantém Mísseis, Pisão e Punho. Núcleo exposto.
## Todo ataque tem aviso no chão (AvisoChao) e uma janela para revidar.
## No máximo 2 ataques ao mesmo tempo (um principal + Grade ou campo).
## Respostas dos heróis: o Feixe corta as placas laterais (sem a direita, o
## laser para; sem a esquerda, cai metade dos mísseis); a Geada da Mistral
## deixa o chefe 50% mais lento (nunca congela) e a Rajada devolve mísseis;
## o Fênix no ar acerta o núcleo exposto com dano dobrado na fase 3.

signal defeated
signal phase_changed(phase: int)

const DRONE: EnemyStats = preload("res://data/drone.tres")
const NOMES_FASE := ["BLINDADO", "ARSENAL", "SOBRECARGA"]

## Valores (prancha v2).
const VIDA := 2000.0
const LIMIARES := [0.66, 0.33, 0.0]
const PAUSA := [Vector2(1.6, 2.5), Vector2(1.5, 2.3), Vector2(1.2, 2.0)]
const VELOCIDADE := 2.4
const GIRO := 70.0           # graus por segundo
const PLACA_VIDA := 55.0     # ~2 s de Q contínuo do Feixe
const ESCUDO_PARTE := 0.4    # herói com 40% do dano da fase
const ESCUDO_MINIMO := 200.0
const LENTO_MAX := 3.0

const AV_VERMELHO := Color(1.0, 0.18, 0.12)
const AV_LARANJA := Color(1.0, 0.55, 0.12)
const AV_AZUL := Color(0.3, 0.7, 1.0)
const AV_ROXO := Color(0.7, 0.4, 1.0)

var modelo: SentinelaModelo
var arena_center := Vector3.ZERO
var arena_radius := 18.0
## Quem pode criar inimigos (drones) e ser avisado: a fase.
var level: Node3D

var fight_started := false
var phase := 0
var _transition := 0.0
var _crash := false
var _slow := 0.0
var _cool := 2.5
var _attack := ""
var _last_attack := ""
var _t := 0.0
var _step := 0
var _data: Dictionary = {}
var _avisos: Array[Node] = []
var _hit_once: Dictionary = {}

var plates := {"l": PLACA_VIDA, "r": PLACA_VIDA}
var _dmg_by_hero: Dictionary = {}
var _phase_dmg := 0.0
var shield_hero := ""

## Ataques de fundo (ficam rodando enquanto o chefe faz outro).
var _grid: Dictionary = {}
var _grid_parity := 0
var _fields: Array[Dictionary] = []
var _fist_state := ""   # "", "voando", "preso", "voltando"
var _fist_dir := Vector3.ZERO
var _fist_dist := 0.0
var _fist_max := 18.0
var _fist_timer := 0.0
var _beams: Array[MeshInstance3D] = []
var _death_t := -1.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("boss")
	if stats == null:
		stats = EnemyStats.new()
		stats.display_name = "Sentinela Ômega"
		stats.color = Color(0.45, 0.5, 0.58)
		stats.max_health = VIDA
		stats.move_speed = VELOCIDADE
		stats.body_radius = 2.2
		stats.aggro_radius = 0.0
	collision_layer = Game.LAYER_ENEMIES
	collision_mask = Game.MASK_ENEMY
	max_health = stats.max_health
	health = max_health
	body_radius = stats.body_radius
	modelo = SentinelaModelo.new()
	modelo.name = "Modelo"
	add_child(modelo)
	visual = modelo
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 2.0
	cap.height = 8.6
	shape.shape = cap
	shape.position.y = 4.3
	add_child(shape)
	_build_blob_shadow(2.8)
	facing = Vector3.FORWARD
	active = false


# ================================================================ ciclo

func start_fight() -> void:
	if fight_started:
		return
	fight_started = true
	active = true
	_cool = 2.0
	Game.shake(0.4, 0.6)
	Sfx.play("chefe_alarme", null, -8.0, 0.0)
	Game.message("SENTINELA ÔMEGA ativado! Fase 1: BLINDADO", 4.0)


func activate() -> void:
	# Sem o "!" dos soldados: o chefe acorda pela arena.
	active = true


func _physics_process(delta: float) -> void:
	tick_visual_feedback(delta)
	pull_velocity = Vector3.ZERO
	knockback_velocity = Vector3.ZERO
	if is_dead:
		_tick_death(delta)
		return
	_apply_gravity_only(delta)
	if not fight_started:
		modelo.walking = move_toward(modelo.walking, 0.0, delta * 2.0)
		return
	# A Geada deixa tudo mais lento: andar, avisos e ataques.
	var dt := delta
	if _slow > 0.0:
		_slow = maxf(0.0, _slow - delta)
		dt *= 0.5
	modelo.charge = move_toward(modelo.charge, 0.0, delta * 1.5)
	_tick_background(dt)
	_tick_fist(dt)
	if _transition > 0.0:
		_tick_transition(dt)
		return
	if _stun > 0.0:
		_stun -= dt
		modelo.kneel = move_toward(modelo.kneel, 0.55, delta * 3.0)
		modelo.shake_amount = 0.05
		if _stun <= 0.0:
			_crash = false
			modelo.shake_amount = 0.0
		return
	modelo.kneel = move_toward(modelo.kneel, 0.0, delta * 2.0)
	_target = _pick_target()
	if _attack != "":
		_t += dt
		call("_atk_" + _attack, dt)
		return
	_tick_walk(dt, delta)
	_cool -= dt
	if _cool <= 0.0 and _target != null:
		_begin(_pick_attack())


func _apply_gravity_only(delta: float) -> void:
	var v := Vector3(0, velocity.y - GRAVITY * delta, 0)
	if is_on_floor():
		v.y = -0.5
	velocity = v
	move_and_slide()


func _tick_walk(dt: float, delta: float) -> void:
	if _target == null:
		modelo.walking = move_toward(modelo.walking, 0.0, delta * 2.0)
		return
	_turn_to(_target.global_position, dt)
	var d := Game.flat_distance(global_position, _target.global_position)
	var want := 1.0 if d > 9.0 else 0.0
	modelo.walking = move_toward(modelo.walking, want, delta * 1.5)
	if modelo.walking > 0.05:
		velocity.x = facing.x * VELOCIDADE * modelo.walking * (dt / maxf(delta, 0.0001))
		velocity.z = facing.z * VELOCIDADE * modelo.walking * (dt / maxf(delta, 0.0001))
		move_and_slide()
		modelo.walk_cycle += dt * 3.2 * modelo.walking


func _turn_to(point: Vector3, dt: float, rate: float = GIRO) -> void:
	var to := point - global_position
	to.y = 0.0
	if to.length() < 0.1:
		return
	var want := atan2(-to.x, -to.z)
	var cur := atan2(-facing.x, -facing.z)
	var diff := wrapf(want - cur, -PI, PI)
	var step := deg_to_rad(rate) * dt
	cur += clampf(diff, -step, step)
	facing = Vector3(-sin(cur), 0, -cos(cur))
	modelo.rotation.y = cur


# ================================================================ escolha

func _pool() -> Array:
	var p: Array = []
	match phase:
		0:
			p = ["pisao", "laser", "punho", "supressor"]
		1:
			p = ["misseis", "drones", "ima", "grade", "pisao", "laser"]
		_:
			p = ["calor", "duplo", "investida", "misseis", "pisao", "punho"]
	# Sem a placa direita o canhão não funciona.
	if plates["r"] <= 0.0:
		p.erase("laser")
		p.erase("duplo")
	if not _grid.is_empty():
		p.erase("grade")
	if _count_drones() >= 3:
		p.erase("drones")
	if _fist_state != "":
		p.erase("punho")
	return p


func _pick_attack() -> String:
	var p := _pool()
	if p.size() > 1:
		p.erase(_last_attack)
	var d := Game.flat_distance(global_position, _target.global_position)
	# Pisão só faz sentido de perto; de longe vira outro ataque.
	if d > 9.0 and p.size() > 1:
		p.erase("pisao")
	return p[randi() % p.size()]


func _begin(name_: String) -> void:
	_attack = name_
	_last_attack = name_
	_t = 0.0
	_step = 0
	_data = {}
	_hit_once = {}


func _end_attack() -> void:
	_attack = ""
	_clear_avisos()
	_clear_beams()
	modelo.aim_right = 0.0
	modelo.aim_left = 0.0
	modelo.stomp_lift = 0.0
	modelo.thrust = 0.0
	var r: Vector2 = PAUSA[phase]
	_cool = randf_range(r.x, r.y)


func _clear_avisos() -> void:
	for a in _avisos:
		if is_instance_valid(a):
			if a is AvisoChao:
				(a as AvisoChao).fade_out(0.15)
			else:
				a.queue_free()
	_avisos.clear()


func _aviso(a: Node) -> Node:
	_avisos.append(a)
	return a


# ================================================================ ajudas

func _heroes() -> Array[Hero]:
	if Game.party == null:
		return []
	return Game.party.living_heroes()


func _on_ground(h: Hero) -> bool:
	return h.global_position.y < 0.55


func _hit(h: Hero, dmg: float, key: String, strength: int = Impact.STRONG, push_from: Vector3 = Vector3.INF, push_m: float = 2.5) -> void:
	if key != "" and _hit_once.has(key + h.name):
		return
	if key != "":
		_hit_once[key + h.name] = true
	var info := {"strength": strength}
	if push_from != Vector3.INF:
		var d := h.global_position - push_from
		d.y = 0.0
		info["dir"] = d.normalized() if d.length() > 0.01 else -facing
		info["push"] = push_m
	h.take_damage(dmg, self, info)


func _ground_point(origin: Vector3, dir: Vector3, length: float) -> Vector3:
	## Ponto onde uma linha no chão (a 1 m de altura) bate numa parede ou pilar.
	var from := Vector3(origin.x, 1.0, origin.z)
	var to := from + dir.normalized() * length
	var hit := Game.raycast_world(from, to)
	if hit.is_empty():
		return Vector3(to.x, 0.0, to.z)
	var p: Vector3 = hit["position"]
	return Vector3(p.x, 0.0, p.z)


func _inside_arena(p: Vector3, margin: float = 1.5) -> Vector3:
	var off := p - arena_center
	off.y = 0.0
	if off.length() > arena_radius - margin:
		off = off.normalized() * (arena_radius - margin)
	return arena_center + off


func _count_drones() -> int:
	var n := 0
	for e in get_tree().get_nodes_in_group("drones_chefe"):
		if is_instance_valid(e) and not e.is_dead:
			n += 1
	return n


func _beam(from: Vector3, to: Vector3, width: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = width * 0.5
	cm.bottom_radius = width * 0.5
	cm.height = 1.0
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color * 3.0
	m.albedo_color.a = 1.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	_place_beam(mi, from, to)
	_beams.append(mi)
	return mi


func _place_beam(mi: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var d := to - from
	var L := d.length()
	if L < 0.01:
		return
	var y := d / L
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	mi.global_transform = Transform3D(Basis(x, y * L, z), (from + to) * 0.5)


func _clear_beams() -> void:
	for b in _beams:
		if is_instance_valid(b):
			b.queue_free()
	_beams.clear()


func _boom(at: Vector3, r: float, color: Color) -> void:
	Game.flash_ring(Vector3(at.x, 0.06, at.z), r, Color(color.r, color.g, color.b, 0.85), 0.35)
	var s := SphereMesh.new()
	s.radius = r * 0.5
	s.height = r
	var orb := Game.flash_shape(s, Transform3D(Basis.IDENTITY, at + Vector3(0, r * 0.3, 0)), Color(1.0, 0.8, 0.45, 0.8), 0.25)
	if orb != null:
		orb.create_tween().tween_property(orb, "scale", Vector3.ONE * 1.7, 0.25)


# ================================================================ 1. Pisão Sísmico

func _atk_pisao(dt: float) -> void:
	var r := 6.0
	if _step == 0:
		_step = 1
		modelo.stomp_side = 1 if randf() < 0.5 else -1
		var foot := global_position + facing * 1.6 + facing.cross(Vector3.UP) * -1.3 * modelo.stomp_side
		_data["c"] = foot
		_aviso(AvisoChao.disco(level, foot, r, AV_VERMELHO))
		if _target != null:
			_turn_to(_target.global_position, dt, 200.0)
	var tele := 0.9
	if _t < tele:
		modelo.stomp_lift = smoothstep(0.0, 0.7, _t / tele)
		(_avisos[0] as AvisoChao).set_progress(_t / tele)
	elif _step == 1:
		_step = 2
		modelo.stomp_lift = 0.0
		_clear_avisos()
		var c: Vector3 = _data["c"]
		Game.shake(0.55, 0.35)
		Sfx.play("chefe_pisao", c, 2.0)
		_boom(c, r, AV_LARANJA)
		Game.flash_ring(Vector3(c.x, 0.06, c.z), r * 0.6, Color(1, 0.9, 0.6, 0.9), 0.25)
		for h in _heroes():
			if _on_ground(h) and Game.flat_distance(h.global_position, c) <= r + h.body_radius:
				_hit(h, 20.0, "pisao", Impact.STRONG, c, 3.0)
	elif _t > tele + 1.5:
		# 1,5 s com o pé no chão: janela de dano.
		_end_attack()


# ================================================================ 2. Varredura Laser

func _atk_laser(dt: float) -> void:
	var L := 16.0
	var arc := 120.0
	var tele := 1.2
	var sweep := 1.0
	if _step == 0:
		_step = 1
		if _target != null:
			_data["dir"] = (_target.global_position - global_position).normalized()
		else:
			_data["dir"] = facing
		_aviso(AvisoChao.setor(level, global_position, _data["dir"], L, arc, AV_VERMELHO))
	var dir: Vector3 = _data["dir"]
	_turn_to(global_position + dir, dt, 180.0)
	modelo.aim_right = move_toward(modelo.aim_right, 1.0, dt * 2.5)
	if _t < tele:
		(_avisos[0] as AvisoChao).set_progress(_t / tele)
		modelo.charge = _t / tele
		return
	if _step == 1:
		_step = 2
		_clear_avisos()
		Sfx.play("chefe_laser", modelo.muzzle_point(), -1.0)
		_beam(modelo.muzzle_point(), global_position, 0.35, Game.LASER_RED)
	var k := clampf((_t - tele) / sweep, 0.0, 1.0)
	var ang := deg_to_rad(lerpf(arc * 0.5, -arc * 0.5, k))
	var d := dir.rotated(Vector3.UP, ang)
	d.y = 0.0
	d = d.normalized()
	var end := _ground_point(global_position, d, L)
	if not _beams.is_empty():
		_place_beam(_beams[0], modelo.muzzle_point(), end + Vector3(0, 0.3, 0))
		Game.laser_flare(end + Vector3(0, 0.3, 0), 1.6, 0.05)
		Game.flash_ring(end + Vector3(0, 0.05, 0), 0.6, Color(1, 0.3, 0.1, 0.6), 0.25)
	for h in _heroes():
		if h.global_position.y < 2.5 and Game.flat_distance_to_segment(h.global_position, global_position, end) <= 0.7 + h.body_radius:
			_hit(h, 15.0, "laser", Impact.STRONG, global_position, 2.0)
	if k >= 1.0:
		_end_attack()


# ================================================================ 3. Punho Foguete

func _atk_punho(dt: float) -> void:
	var tele := 0.8
	if _step == 0:
		_step = 1
		var dir := facing
		if _target != null:
			dir = (_target.global_position - global_position)
			dir.y = 0.0
			dir = dir.normalized()
		_data["dir"] = dir
		var end := _ground_point(global_position, dir, 18.0)
		_data["len"] = Game.flat_distance(global_position, end)
		_aviso(AvisoChao.faixa(level, global_position, dir, _data["len"], 2.2, AV_LARANJA))
	var dir: Vector3 = _data["dir"]
	_turn_to(global_position + dir, dt, 200.0)
	modelo.aim_left = move_toward(modelo.aim_left, 1.0, dt * 2.0)
	if _t < tele:
		(_avisos[0] as AvisoChao).set_progress(_t / tele)
		return
	if _step == 1:
		_step = 2
		_clear_avisos()
		_launch_fist(dir, _data["len"])
	if _t > tele + 0.4:
		_end_attack()


func _launch_fist(dir: Vector3, max_len: float) -> void:
	_fist_state = "voando"
	_fist_dir = dir
	_fist_dist = 0.0
	_fist_max = max_len
	var f := modelo.fist
	var gt := f.global_transform
	f.top_level = true
	f.global_transform = gt
	f.global_position = global_position + dir * 2.4 + Vector3(0, 2.2, 0)
	f.rotation = Vector3(-PI * 0.5, atan2(-dir.x, -dir.z), 0)
	var ex: StandardMaterial3D = modelo.arm_l.get("fist_exhaust")
	if ex != null:
		ex.emission_energy_multiplier = 6.0
	Sfx.play("chefe_punho", f.global_position, 0.0)
	Game.shake(0.2, 0.2)


func _tick_fist(dt: float) -> void:
	if _fist_state == "":
		return
	var f := modelo.fist
	match _fist_state:
		"voando":
			var step := 30.0 * dt
			_fist_dist += step
			f.global_position += _fist_dir * step
			for h in _heroes():
				if Game.flat_distance(h.global_position, f.global_position) <= 1.3 + h.body_radius and h.global_position.y < 3.5:
					_hit(h, 18.0, "punho", Impact.STRONG, f.global_position - _fist_dir, 3.0)
			if _fist_dist >= _fist_max:
				var wall := _fist_max < 17.5
				if wall:
					# Bateu na parede: fica preso 2 s e o chefe toma dano dobrado.
					_fist_state = "preso"
					_fist_timer = 2.0
					Game.shake(0.3, 0.25)
					_boom(f.global_position, 2.0, AV_LARANJA)
					Game.float_mark(global_position + Vector3(0, 9.5, 0), "PUNHO PRESO!", Color(1, 0.7, 0.2))
				else:
					_fist_state = "voltando"
		"preso":
			_fist_timer -= dt
			if _fist_timer <= 0.0:
				_fist_state = "voltando"
		"voltando":
			var home := modelo.arm_l["elbow"] as Node3D
			var target := home.global_position + home.global_transform.basis.y * -2.2
			var to := target - f.global_position
			var step := 25.0 * dt
			if to.length() <= step:
				f.top_level = false
				f.position = Vector3(0, -2.2, 0)
				f.rotation = Vector3.ZERO
				_fist_state = ""
				var ex: StandardMaterial3D = modelo.arm_l.get("fist_exhaust")
				if ex != null:
					ex.emission_energy_multiplier = 0.0
			else:
				f.global_position += to.normalized() * step


# ================================================================ 4. Campo Supressor

func _atk_supressor(_dt: float) -> void:
	var tele := 1.0
	if _step == 0:
		_step = 1
		var p := _target.global_position if _target != null else global_position + facing * 6.0
		p = _inside_arena(p)
		_data["p"] = p
		_aviso(AvisoChao.disco(level, p, 4.0, AV_ROXO))
		modelo.charge = 1.0
	if _t < tele:
		(_avisos[0] as AvisoChao).set_progress(_t / tele)
		return
	if _step == 1:
		_step = 2
		_clear_avisos()
		var p: Vector3 = _data["p"]
		_fields.append({"p": p, "r": 4.0, "t": 3.0, "node": _field_visual(p, 4.0)})
		Game.flash_ring(p + Vector3(0, 0.06, 0), 4.0, Color(0.7, 0.4, 1.0, 0.9), 0.3)
	if _t > tele + 0.3:
		_end_attack()


func _field_visual(p: Vector3, r: float) -> Node3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = 3.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 40
	mi.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.7, 0.4, 1.0, 0.22)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(mi)
	mi.global_position = p + Vector3(0, 1.5, 0)
	var disc := AvisoChao.disco(mi, p, r, AV_ROXO)
	disc.set_progress(1.0)
	return mi


# ================================================================ 5. Chuva de Mísseis

func _atk_misseis(_dt: float) -> void:
	var tele := 1.0
	if _step == 0:
		_step = 1
		for pod in modelo.pods:
			pod.scale = Vector3.ONE * 1.08
		modelo.charge = 1.0
	if _t < tele:
		return
	if _step == 1:
		_step = 2
		for pod in modelo.pods:
			pod.scale = Vector3.ONE
		var n := 0
		if plates["l"] > 0.0:
			n += 4
		n += 3
		var heroes := _heroes()
		for i in n:
			var base := global_position + facing * 8.0
			if not heroes.is_empty():
				base = heroes[i % heroes.size()].global_position
			var off := Vector3.ZERO if i < heroes.size() else Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			var p := _inside_arena(base + off)
			var pod: Node3D = modelo.pods[i % modelo.pods.size()]
			MissilChefe.lancar(level, self, pod.global_position + Vector3(0, 0.6, 0), Vector3(p.x, 0, p.z), 1.0 + i * 0.12)
			Sfx.play("chefe_missil_lancamento", pod.global_position, -6.0, 0.08, 0.06, 4)
		Game.shake(0.15, 0.3)
	if _t > tele + 0.8:
		_end_attack()


# ================================================================ 6. Drones de Reforço

func _atk_drones(_dt: float) -> void:
	if _step == 0:
		_step = 1
		modelo.hatch_open = 0.6
		modelo.charge = 1.0
	if _t >= 0.8 and _step == 1:
		_step = 2
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			var p := global_position + facing * 3.0 + facing.cross(Vector3.UP) * side * 2.5
			p = _inside_arena(p)
			var e := Enemy.new()
			e.stats = DRONE
			e.start_active = true
			level.add_child(e)
			e.global_position = Vector3(p.x, 0, p.z)
			e.add_to_group("drones_chefe")
			Game.flash_ring(Vector3(p.x, 0.06, p.z), 1.4, Color(0.3, 0.8, 1.0, 0.8), 0.3)
	if _t >= 1.2:
		modelo.hatch_open = 1.0 if phase >= 2 else 0.0
		_end_attack()


# ================================================================ 7. Ímã Gravitacional (+ Pisão)

func _atk_ima(dt: float) -> void:
	var R := 12.0
	if _step == 0:
		_step = 1
		_aviso(AvisoChao.anel(level, global_position, R - 0.25, R, AV_AZUL))
		modelo.set_glow_color(Color(0.3, 0.6, 1.0))
	if _t < 1.0:
		(_avisos[0] as AvisoChao).set_progress(_t)
		modelo.charge = _t
		return
	if _t < 3.0:
		if _step == 1:
			_step = 2
			Game.flash_ring(global_position + Vector3(0, 0.06, 0), R, Color(0.3, 0.7, 1.0, 0.7), 0.4)
		for h in _heroes():
			var d := global_position - h.global_position
			d.y = 0.0
			var dist := d.length()
			if dist <= R and dist > body_radius + 1.2:
				h.knockback_velocity = d.normalized() * 4.5
		if randf() < 0.3:
			Game.flash_ring(global_position + Vector3(0, 0.06, 0), randf_range(3.0, R), Color(0.3, 0.7, 1.0, 0.35), 0.3)
		return
	modelo.set_glow_color(SentinelaModelo.FASE_COR[phase])
	_clear_avisos()
	# Emenda direto num Pisão.
	_begin("pisao")
	_last_attack = "ima"


# ================================================================ 8. Grade Elétrica

func _atk_grade(_dt: float) -> void:
	if _step == 0:
		_step = 1
		_start_grid()
		modelo.charge = 1.0
	if _t > 0.4:
		_end_attack()


func _start_grid() -> void:
	_grid_parity = 1 - _grid_parity
	var root := Node3D.new()
	root.name = "GradeEletrica"
	level.add_child(root)
	var stripes: Array = []
	var w := 4.0
	var axis := Vector3(1, 0, 1).normalized()       # faixas em diagonal
	var along := Vector3(1, 0, -1).normalized()
	var n := int(ceil(arena_radius / w))
	for i in range(-n, n):
		if posmod(i, 2) != _grid_parity:
			continue
		var c := (float(i) + 0.5) * w
		if absf(c) >= arena_radius - 0.5:
			continue
		var half := sqrt(maxf(0.0, arena_radius * arena_radius - c * c)) - 0.5
		var center := arena_center + axis * c
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(w - 0.3, half * 2.0)
		mi.mesh = pm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.9, 1.0, 0.0)
		m.render_priority = 1
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.global_position = center + Vector3(0, 0.045, 0)
		mi.rotation.y = atan2(along.x, along.z)
		stripes.append({"c": c, "mi": mi, "mat": m})
	_grid = {"root": root, "stripes": stripes, "t": 0.0, "axis": axis}


func _tick_grid(dt: float) -> void:
	if _grid.is_empty():
		return
	_grid["t"] = float(_grid["t"]) + dt
	var t: float = _grid["t"]
	var warn := 1.5
	var on := 3.0
	var live := t >= warn and t < warn + on
	for s in _grid["stripes"]:
		var m: StandardMaterial3D = s["mat"]
		if t < warn:
			m.albedo_color = Color(0.55, 0.9, 1.0, 0.12 + 0.25 * absf(sin(t * lerpf(6.0, 20.0, t / warn))))
		elif live:
			m.albedo_color = Color(0.7, 0.95, 1.0, 0.45 + 0.25 * randf())
		else:
			m.albedo_color.a = maxf(0.0, m.albedo_color.a - dt * 2.0)
	if live:
		var axis: Vector3 = _grid["axis"]
		_grid["tick"] = float(_grid.get("tick", 0.0)) - dt
		var tick := float(_grid["tick"]) <= 0.0
		if tick:
			_grid["tick"] = 0.25
		for s in _grid["stripes"]:
			if randf() < 0.08:
				var p := arena_center + axis * float(s["c"]) + Vector3(1, 0, -1).normalized() * randf_range(-10, 10)
				Game.flash_line(p - axis * 1.6, p + axis * 1.6, 0.06, Color(0.8, 0.95, 1.0, 0.9), 0.08, 0.1)
		if tick:
			for h in _heroes():
				if not _on_ground(h):
					continue
				var u := (h.global_position - arena_center).dot(axis)
				for s in _grid["stripes"]:
					if absf(u - float(s["c"])) <= 2.0 and Game.flat_distance(h.global_position, arena_center) < arena_radius:
						h.take_damage(2.5, self, {"strength": Impact.WEAK})
						break
	if t >= warn + on + 0.5:
		(_grid["root"] as Node).queue_free()
		_grid = {}


# ================================================================ 10. Ondas de Calor

func _atk_calor(_dt: float) -> void:
	var tele := 1.5
	if _t < tele:
		modelo.charge = 0.5 + 0.5 * absf(sin(_t / tele * PI * 3.0))
		return
	if _step == 0:
		_step = 1
		_data["rings"] = []
		for i in 3:
			_data["rings"].append({"t0": tele + i * 0.7, "node": null})
	var speed := 9.0
	var done := true
	for ring in _data["rings"]:
		var age := _t - float(ring["t0"])
		if age < 0.0:
			done = false
			continue
		var r := age * speed + body_radius
		if r > arena_radius + 1.0:
			if ring["node"] != null and is_instance_valid(ring["node"]):
				(ring["node"] as Node).queue_free()
				ring["node"] = null
			continue
		done = false
		if ring["node"] == null:
			ring["node"] = _heat_ring()
			Game.shake(0.12, 0.15)
		var n: MeshInstance3D = ring["node"]
		n.scale = Vector3(r, 1, r)
		var key := "calor%d" % (ring["t0"] * 10.0)
		for h in _heroes():
			var d := Game.flat_distance(h.global_position, global_position)
			if absf(d - r) <= 0.7 and h.global_position.y < 0.45:
				_hit(h, 14.0, key, Impact.STRONG, global_position, 2.0)
	if done:
		_end_attack()


func _heat_ring() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = AvisoChao._ring_mesh(0.92, 1.0, 0.0, 360.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1.0, 0.45, 0.1, 0.85)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	level.add_child(mi)
	mi.global_position = Vector3(global_position.x, 0.25, global_position.z)
	# Parede de calor baixa (dá para pular por cima).
	var wall := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.0
	cm.bottom_radius = 1.0
	cm.height = 0.5
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 48
	wall.mesh = cm
	var wm := m.duplicate() as StandardMaterial3D
	wm.albedo_color = Color(1.0, 0.55, 0.15, 0.45)
	wall.material_override = wm
	wall.position.y = 0.0
	mi.add_child(wall)
	_avisos.append(mi)
	return mi


# ================================================================ 11. Laser Duplo Giratório

func _atk_duplo(dt: float) -> void:
	var tele := 1.5
	var spin := 5.0
	var L := 20.0
	if _step == 0:
		_step = 1
		_data["a0"] = atan2(-facing.x, -facing.z)
		for k in 2:
			var d := facing.rotated(Vector3.UP, PI * k)
			_aviso(AvisoChao.faixa(level, global_position, d, L, 0.8, AV_VERMELHO))
		modelo.aim_right = 1.0
	if _t < tele:
		for a in _avisos:
			(a as AvisoChao).set_progress(_t / tele)
		modelo.charge = _t / tele
		return
	if _step == 1:
		_step = 2
		_clear_avisos()
		for k in 2:
			_beam(modelo.core_point(), global_position, 0.4, Game.LASER_RED)
	var k := clampf((_t - tele) / spin, 0.0, 1.0)
	var base: float = _data["a0"] + k * TAU
	modelo.rotation.y = base
	facing = Vector3(-sin(base), 0, -cos(base))
	for b in 2:
		var d := facing.rotated(Vector3.UP, PI * b)
		var end := _ground_point(global_position, d, L)
		_place_beam(_beams[b], modelo.core_point(), end + Vector3(0, 0.4, 0))
		Game.laser_flare(end + Vector3(0, 0.4, 0), 1.4, 0.05)
		for h in _heroes():
			if h.global_position.y < 2.5 and Game.flat_distance_to_segment(h.global_position, global_position, end) <= 0.6 + h.body_radius:
				var key := "duplo%d" % int((_t - tele))
				_hit(h, 20.0, key, Impact.STRONG, global_position, 2.0)
	if k >= 1.0:
		_end_attack()


# ================================================================ 12. Investida Turbo

func _atk_investida(dt: float) -> void:
	var tele := 1.0
	var L := 20.0
	if _step == 0:
		_step = 1
		var dir := facing
		if _target != null:
			dir = _target.global_position - global_position
			dir.y = 0.0
			dir = dir.normalized()
		_data["dir"] = dir
		_data["start"] = global_position
		_aviso(AvisoChao.faixa(level, global_position, dir, L, 4.5, AV_VERMELHO))
	var dir: Vector3 = _data["dir"]
	if _t < tele:
		_turn_to(global_position + dir, dt, 300.0)
		(_avisos[0] as AvisoChao).set_progress(_t / tele)
		modelo.thrust = _t / tele
		return
	if _step == 1:
		_step = 2
		_clear_avisos()
		modelo.thrust = 1.0
	if _step == 2:
		velocity.x = dir.x * 22.0 * (dt / maxf(get_physics_process_delta_time(), 0.0001))
		velocity.z = dir.z * 22.0 * (dt / maxf(get_physics_process_delta_time(), 0.0001))
		move_and_slide()
		modelo.walk_cycle += dt * 9.0
		modelo.walking = 1.0
		for h in _heroes():
			if Game.flat_distance(h.global_position, global_position) <= body_radius + 0.8 + h.body_radius:
				var side := dir.cross(Vector3.UP)
				if side.dot(h.global_position - global_position) < 0.0:
					side = -side
				_hit(h, 25.0, "investida", Impact.STRONG, h.global_position - side, 4.0)
		var traveled := Game.flat_distance(global_position, _data["start"])
		var ahead := Game.raycast_world(global_position + Vector3(0, 1.0, 0), global_position + Vector3(0, 1.0, 0) + dir * (body_radius + 0.6))
		if not ahead.is_empty() or get_slide_collision_count() > 0 and _hit_wall():
			_step = 3
			modelo.thrust = 0.0
			modelo.walking = 0.0
			_crash = true
			_stun = 3.0
			Game.shake(0.7, 0.45)
			_boom(global_position + dir * body_radius + Vector3(0, 1.5, 0), 3.0, AV_LARANJA)
			Game.message("O Sentinela bateu e ficou tonto: ataque o núcleo!", 2.5)
			_end_attack()
			_cool = 0.5
			return
		if traveled >= L:
			_step = 3
			modelo.thrust = 0.0
			_data["end_t"] = _t
	if _step == 3:
		modelo.walking = move_toward(modelo.walking, 0.0, dt * 3.0)
		if _t > float(_data.get("end_t", _t)) + 1.0:
			_end_attack()


func _hit_wall() -> bool:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y < 0.5 and not (c.get_collider() is Hero):
			return true
	return false


# ================================================================ fundo

func _tick_background(dt: float) -> void:
	_tick_grid(dt)
	for f in _fields.duplicate():
		f["t"] = float(f["t"]) - dt
		for h in _heroes():
			if Game.flat_distance(h.global_position, f["p"]) <= float(f["r"]):
				h.suppressed = maxf(h.suppressed, 0.25)
		if float(f["t"]) <= 0.0:
			if is_instance_valid(f["node"]):
				(f["node"] as Node).queue_free()
			_fields.erase(f)


# ================================================================ dano recebido

func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	if not fight_started:
		start_fight()
	var mult := 1.0
	var hero := source as Hero
	var who := hero.stats.display_name if hero != null else ""
	# Feixe corta as placas laterais.
	if hero is Feixe:
		for side in ["r", "l"]:
			if plates[side] > 0.0:
				plates[side] -= amount
				if plates[side] <= 0.0:
					_break_plate(side)
				break
	if who != "" and who == shield_hero:
		mult *= 0.5
	if _transition > 0.0:
		mult *= 1.25
	if _crash:
		mult *= 2.0
	if _fist_state == "preso":
		mult *= 2.0
	if phase >= 2 and hero is Fenix and hero.global_position.y > 1.0:
		mult *= 2.0
		Game.float_mark(modelo.core_point(), "NÚCLEO!", Color(1, 0.8, 0.3))
	amount *= mult
	# Cada fase tem um piso: a vida não passa dele antes da troca de fase.
	# De joelhos (troca de fase) dá para tirar até 8% a mais, nunca pular a fase seguinte.
	var floor_hp: float = max_health * float(LIMIARES[phase])
	if _transition > 0.0:
		floor_hp = max_health * (float(LIMIARES[phase]) - 0.08)
	amount = minf(amount, maxf(0.0, health - floor_hp))
	if who != "" and amount > 0.0:
		_dmg_by_hero[who] = float(_dmg_by_hero.get(who, 0.0)) + amount
		_phase_dmg += amount
		_update_shield()
	modelo.flash()
	var dealt := 0.0
	if amount > 0.0:
		dealt = super.take_damage(amount, source, info)
	else:
		# Mesmo sem tirar vida, o golpe aparece (faísca e pausa curta).
		Game.impact_feedback(Impact.WEAK, source, self, false, info)
	if not is_dead and _transition <= 0.0 and phase < 2 and health <= max_health * float(LIMIARES[phase]) + 0.01:
		_begin_transition()
	return dealt


func _react_to_hit(_strength: int, _dir: Vector3, _source: Node, _info: Dictionary, _killed: bool) -> void:
	pass


func push(_dir: Vector3, _meters: float) -> void:
	pass


## Geada da Mistral: o chefe não congela, fica 50% mais lento.
func freeze(seconds: float) -> void:
	if is_dead:
		return
	if _slow <= 0.0:
		Game.float_mark(global_position + Vector3(0, 9.5, 0), "LENTO", Color(0.6, 0.9, 1.0))
	_slow = maxf(_slow, minf(seconds, LENTO_MAX))


func is_frozen() -> bool:
	return false


func tick_visual_feedback(_delta: float) -> void:
	_update_blob_shadow()


func _update_shield() -> void:
	if phase < 1 or _phase_dmg < ESCUDO_MINIMO:
		return
	var best := ""
	var best_v := 0.0
	for k in _dmg_by_hero:
		if float(_dmg_by_hero[k]) > best_v:
			best_v = _dmg_by_hero[k]
			best = k
	if best_v / _phase_dmg >= ESCUDO_PARTE and best != shield_hero:
		shield_hero = best
		var c := Color.WHITE
		for h in _heroes():
			if h.stats.display_name == best:
				c = h.stats.color
		modelo.set_shield(true, c)
		Game.message("Escudo adaptativo contra %s: troque de herói!" % best, 3.0)


func _break_plate(side: String) -> void:
	var p: Node3D = modelo.plate_l if side == "l" else modelo.plate_r
	var gt := p.global_transform
	p.top_level = true
	p.global_transform = gt
	var out := gt.basis.x * (-1.0 if side == "l" else 1.0)
	var tw := p.create_tween()
	tw.tween_property(p, "global_position", p.global_position + out * 2.5 + Vector3(0, -p.global_position.y + 0.4, 0), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(p, "rotation:z", p.rotation.z + (1.4 if side == "r" else -1.4), 0.6)
	_boom(gt.origin, 2.4, AV_LARANJA)
	Game.shake(0.35, 0.3)
	if side == "r":
		Game.message("Placa direita cortada: o canhão laser parou!", 3.0)
	else:
		Game.message("Placa esquerda cortada: metade dos mísseis caiu!", 3.0)


# ================================================================ fases

func _begin_transition() -> void:
	_clear_avisos()
	_clear_beams()
	_attack = ""
	modelo.aim_right = 0.0
	modelo.aim_left = 0.0
	modelo.stomp_lift = 0.0
	modelo.thrust = 0.0
	_transition = 4.0
	_stun = 0.0
	_crash = false
	Game.shake(0.6, 0.5)
	Game.message("O Sentinela caiu de joelhos: ataque!", 3.0)


func _tick_transition(dt: float) -> void:
	_transition -= dt
	modelo.kneel = move_toward(modelo.kneel, 1.0, dt * 3.0)
	modelo.walking = 0.0
	if _transition <= 0.0:
		_transition = 0.0
		phase = mini(phase + 1, 2)
		_dmg_by_hero.clear()
		_phase_dmg = 0.0
		shield_hero = ""
		modelo.set_shield(false)
		modelo.set_glow_color(SentinelaModelo.FASE_COR[phase])
		if phase >= 2:
			modelo.hatch_open = 1.0
		_cool = 1.2
		phase_changed.emit(phase)
		Game.shake(0.5, 0.5)
		Sfx.play("chefe_alarme", null, -8.0, 0.0)
		Game.message("Fase %d: %s" % [phase + 1, NOMES_FASE[phase]], 3.0)
		Game.flash_ring(global_position + Vector3(0, 0.06, 0), 8.0, SentinelaModelo.FASE_COR[phase], 0.5)


func _on_health_depleted(_source: Node) -> void:
	is_dead = true
	remove_from_group("enemies")
	collision_layer = Game.LAYER_WORLD
	_clear_avisos()
	_clear_beams()
	if not _grid.is_empty():
		(_grid["root"] as Node).queue_free()
		_grid = {}
	for f in _fields:
		if is_instance_valid(f["node"]):
			(f["node"] as Node).queue_free()
	_fields.clear()
	for e in get_tree().get_nodes_in_group("drones_chefe"):
		if is_instance_valid(e) and not e.is_dead:
			e.take_damage(999.0, self, {})
	_death_t = 0.0
	died.emit()
	Game.message("O Sentinela Ômega está explodindo!", 3.0)


func _tick_death(delta: float) -> void:
	if _death_t < 0.0:
		return
	_death_t += delta
	modelo.shake_amount = 0.1 if _death_t < 2.6 else 0.0
	modelo.kneel = minf(1.0, _death_t * 0.8)
	modelo.charge = 1.0 if _death_t < 2.6 else 0.0
	if _death_t < 2.6 and randf() < delta * 6.0:
		var p := global_position + Vector3(randf_range(-2.5, 2.5), randf_range(2.0, 7.5), randf_range(-2.0, 2.0))
		_boom(p, randf_range(1.2, 2.4), AV_LARANJA)
		Sfx.play("explosao", p, -2.0, 0.1, 0.12, 3)
		Game.shake(0.2, 0.15)
	if _death_t >= 2.6 and _death_t - delta < 2.6:
		_boom(modelo.core_point(), 6.0, Color(1, 0.8, 0.4))
		Sfx.play("explosao", modelo.core_point(), 4.0, 0.0, 0.0)
		Game.shake(0.9, 0.7)
		modelo.set_glow_color(Color(0.05, 0.05, 0.05))
		var tw := modelo.create_tween()
		tw.tween_property(modelo, "rotation:x", -0.35, 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if _death_t >= 3.6 and _death_t - delta < 3.6:
		defeated.emit()
