class_name EnemyModel
extends Node3D
## Modelo 3D dos inimigos da base (agente e drone), feito no Blender.
## O agente usa o esqueleto dos heróis (parado, andar, correr, tiro, dano e
## queda); o drone é rígido, com hélices ou anéis que giram e o olho que
## acende no aviso do tiro. Estilos: "A" (fase 1), "B" (reserva), "C" (selva).

const DIR := "res://art/modelos/inimigos/"

const IDLE := "Idle"
const WALK := "Walk"
const RUN := "Jog_Fwd"
const SHOOT := "Spell_Simple_Shoot"
const HIT := "Hit_Chest"
const DEATH := "Death01"

const WALK_ANIM_SPEED := 1.6
const RUN_ANIM_SPEED := 4.2
## O drone do jogo é maior que o modelo de referência (1,4 m de lado).
const DRONE_SCALE := 1.35

var enemy: Enemy
var anim: AnimationPlayer
var _one_shot: String = ""
var _rotors: Array[Node3D] = []
var _rotor_speed: float = 18.0
var _visors: Array[StandardMaterial3D] = []
var _overlay: StandardMaterial3D
var _overlay_on: String = ""
var _meshes: Array[MeshInstance3D] = []
var _tilt := Vector2.ZERO
var _time: float = 0.0


## Caminho do glb para os dados do inimigo, ou "" quando não há modelo.
static func path_for(stats: EnemyStats) -> String:
	if stats.model_style == "":
		return ""
	var p: String
	if stats.flying:
		p = DIR + "drone_%s.glb" % stats.model_style
	else:
		p = DIR + "agente_%s%s_animado.glb" % [stats.model_style, "_escudo" if stats.shielded else ""]
	return p if ResourceLoader.exists(p) else ""


func setup(e: Enemy, path: String) -> void:
	enemy = e
	var m := (load(path) as PackedScene).instantiate() as Node3D
	# O glb olha para +Z; os atores do jogo olham para -Z.
	m.rotation_degrees.y = 180.0
	add_child(m)
	if enemy.flying:
		m.scale = Vector3.ONE * DRONE_SCALE
	_overlay = StandardMaterial3D.new()
	_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_prepare(m)
	var found := m.find_children("*", "AnimationPlayer", true, false)
	if not found.is_empty():
		anim = found.front() as AnimationPlayer
		for n in [IDLE, WALK, RUN]:
			if anim.has_animation(n):
				anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
		anim.animation_finished.connect(_on_finished)
		anim.play(IDLE)
		# Cada agente começa num ponto diferente do ciclo (não ficam sincronizados).
		anim.seek(randf() * anim.current_animation_length, true)
	for n in m.find_children("Rotor*", "Node3D", true, false):
		_rotors.append(n as Node3D)


## Copia os materiais (para piscar sem afetar os outros inimigos), guarda os
## visores vermelhos e põe a camada de piscar em cada malha.
func _prepare(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		_meshes.append(mi)
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			if not (src is StandardMaterial3D):
				continue
			var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
			mat.vertex_color_use_as_albedo = false
			if src.resource_name == "visor":
				mat.emission_enabled = true
				mat.emission = Color(1.0, 0.12, 0.05)
				mat.emission_energy_multiplier = 2.0
				_visors.append(mat)
			mi.set_surface_override_material(i, mat)
	for c in node.get_children():
		_prepare(c)


func play_once(anim_name: String, speed: float = 1.0) -> void:
	if anim == null or not anim.has_animation(anim_name) or _one_shot == DEATH:
		return
	_one_shot = anim_name
	anim.speed_scale = speed
	anim.play(anim_name, 0.06)
	anim.seek(0.0, true)


## Aviso do tiro: o agente ergue a arma; o drone acende o olho.
func on_windup(seconds: float) -> void:
	if anim != null and anim.has_animation(SHOOT):
		# O braço chega à frente perto de 40% da animação: casa com o disparo.
		play_once(SHOOT, clampf(anim.get_animation(SHOOT).length * 0.4 / maxf(seconds, 0.05), 0.6, 2.5))


func on_hit(strong: bool) -> void:
	if not enemy.flying and strong:
		play_once(HIT, 1.4)


func on_death() -> void:
	if anim != null and anim.has_animation(DEATH):
		_one_shot = ""
		play_once(DEATH, 1.3)


func _process(delta: float) -> void:
	if enemy == null:
		return
	_time += delta
	_update_overlay()
	var windup := enemy.windup_ratio()
	for v in _visors:
		v.emission_energy_multiplier = 2.0 + 10.0 * windup + (0.6 * sin(_time * 3.0) if enemy.active else 0.0)
	if enemy.flying:
		_update_drone(delta, windup)
	else:
		_update_agent()


func _update_agent() -> void:
	if anim == null or enemy.is_dead or _one_shot != "":
		return
	if enemy.is_frozen():
		anim.speed_scale = 0.0
		return
	var flat := Vector2(enemy.velocity.x, enemy.velocity.z).length()
	if flat < 0.3:
		_play(IDLE)
	else:
		# Andando de lado ou de ré (mirando o alvo): passos ao contrário quando recua.
		var dir := 1.0 if Vector3(enemy.velocity.x, 0, enemy.velocity.z).normalized().dot(enemy.facing) > -0.3 else -1.0
		if flat < 3.0 or dir < 0.0:
			_play(WALK, flat / WALK_ANIM_SPEED * dir)
		else:
			_play(RUN, flat / RUN_ANIM_SPEED)


func _play(anim_name: String, speed: float = 1.0) -> void:
	anim.speed_scale = clampf(absf(speed), 0.5, 2.2) * signf(speed if speed != 0.0 else 1.0)
	if anim.current_animation != anim_name:
		anim.play(anim_name, 0.15)


func _on_finished(anim_name: String) -> void:
	if anim_name == _one_shot and anim_name != DEATH:
		_one_shot = ""


## Drone: hélices giram (mais rápido no aviso), inclina para onde voa e
## flutua um pouco para cima e para baixo.
func _update_drone(delta: float, windup: float) -> void:
	var frozen := enemy.is_frozen()
	var target_speed := 0.0 if frozen or enemy.is_dead else 18.0 + 22.0 * windup
	_rotor_speed = move_toward(_rotor_speed, target_speed, delta * 40.0)
	for i in _rotors.size():
		_rotors[i].rotate_object_local(Vector3.UP, _rotor_speed * delta * (1.0 if i % 2 == 0 else -1.0))
	if frozen:
		return
	# Velocidade no espaço do próprio drone (para inclinar no sentido certo).
	var local := global_transform.basis.inverse() * Vector3(enemy.velocity.x, 0, enemy.velocity.z)
	var want := Vector2(clampf(local.z * 0.06, -0.3, 0.3), clampf(-local.x * 0.06, -0.3, 0.3))
	_tilt = _tilt.lerp(want, minf(1.0, delta * 6.0))
	rotation.x = _tilt.x - 0.12 * windup
	rotation.z = _tilt.y
	position.y = sin(_time * 2.2) * 0.06


## Piscar vermelho ao levar dano e brilho de gelo quando congelado.
func _update_overlay() -> void:
	var want := ""
	if enemy.is_flashing():
		want = "dano"
	elif enemy.is_frozen():
		want = "gelo"
	if want == _overlay_on:
		return
	_overlay_on = want
	match want:
		"dano":
			_overlay.albedo_color = Color(1.0, 0.15, 0.08, 0.75)
		"gelo":
			_overlay.albedo_color = Color(0.35, 0.7, 1.0, 0.45)
	for mi in _meshes:
		mi.material_overlay = _overlay if want != "" else null
