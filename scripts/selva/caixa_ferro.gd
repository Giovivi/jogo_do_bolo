class_name CaixaFerro
extends Node3D
## Caixa de contenção da Mistral (opção A aprovada): o Feixe segura Q no
## cadeado por 3 s, as correntes caem, a porta tomba e a Mistral sai num
## estouro de raios. Visual montado por SelvaKit.caixa_ferro().

signal aberta

var cut_radius: float = 1.8
var tempo_corte: float = 3.0
var progresso: float = 0.0
var is_open: bool = false
var _modelo: Node3D
var _porta: Node3D
var _trava: Node3D
var _arcos: Node3D
var _luz: OmniLight3D
var _faiscas: GPUParticles3D
var _rotulo: Label3D
var _cortando: float = 0.0
var _t: float = 0.0
var _cadeado: Node3D
## Já aberta antes (resgate guardado): começa aberta e vazia.
var ja_aberta: bool = false


func _ready() -> void:
	add_to_group("cortaveis")
	_modelo = SelvaKit.caixa_ferro(self, Vector3.ZERO, 0.0)
	_porta = _modelo.get_node("Porta")
	_trava = _modelo.get_node("Trava")
	_cadeado = _trava.find_child("Cadeado", true, false)
	# O nó fica no cadeado (o raio do Feixe mira aqui).
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 3.4, 3.4)
	SelvaKit._solid(self, box, Transform3D(Basis(), Vector3(0, 1.7, 0)))
	_luz = OmniLight3D.new()
	_luz.position = Vector3(0, 2.2, -1.9)
	_luz.light_color = Color(0.4, 0.85, 1.0)
	_luz.light_energy = 1.6
	_luz.omni_range = 6.0
	add_child(_luz)
	var dentro := OmniLight3D.new()
	dentro.position = Vector3(0, 2.0, 0)
	dentro.light_color = Color(0.4, 0.85, 1.0)
	dentro.light_energy = 5.0
	dentro.omni_range = 2.6
	add_child(dentro)
	_arcos = Node3D.new()
	add_child(_arcos)
	_novos_arcos()
	_faiscas = _make_faiscas()
	_faiscas.position = Vector3(0, 1.3, -1.6)
	add_child(_faiscas)
	_rotulo = Label3D.new()
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.font_size = 48
	_rotulo.pixel_size = 0.006
	_rotulo.outline_size = 12
	_rotulo.position = Vector3(0, 3.8, -1.6)
	_rotulo.visible = false
	add_child(_rotulo)
	if ja_aberta:
		is_open = true
		_trava.visible = false
		_porta.rotation.x = -PI * 0.5
		_arcos.visible = false
		_luz.light_energy = 0.0


## Ponto do cadeado no mundo (alvo do corte e do aviso).
func alvo() -> Vector3:
	return to_global(Vector3(0, 1.3, -1.6))


func can_cut() -> bool:
	return not is_open


func _novos_arcos() -> void:
	for c in _arcos.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_t * 10.0)
	var cantos := [Vector3(-0.6, 2.1, -1.4), Vector3(0.5, 2.0, -1.4), Vector3(1.3, 3.25, 0.5), Vector3(-1.3, 3.25, -0.3)]
	for k in 3:
		var a: Vector3 = cantos[rng.randi_range(0, cantos.size() - 1)]
		var b := a + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.6, 1.3), rng.randf_range(-0.8, 0.2))
		SelvaKit.raio_eletrico(_arcos, a, b, rng.randi())


func cut(delta: float, source: Node) -> void:
	if is_open or not (source is Feixe):
		return
	progresso += delta
	var f := clampf(progresso / tempo_corte, 0.0, 1.0)
	_cortando = 0.15
	_faiscas.emitting = true
	_rotulo.text = "cadeado %d%%" % int(f * 100.0)
	_rotulo.visible = true
	_rotulo.modulate = Color(1.0, 0.6, 0.3)
	if _cadeado != null:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.3, 0.12, 0.08).lerp(Color(1.0, 0.45, 0.15), f)
		m.emission_enabled = true
		m.emission = Color(1.0, 0.35, 0.1)
		m.emission_energy_multiplier = 3.0 * f
		(_cadeado as MeshInstance3D).material_override = m
	if progresso >= tempo_corte:
		abrir()


func abrir() -> void:
	if is_open:
		return
	is_open = true
	_faiscas.emitting = false
	_rotulo.visible = false
	Game.shake(0.3, 0.35)
	# Correntes e cadeado caem; a porta tomba para fora.
	var tw := _trava.create_tween()
	tw.tween_property(_trava, "position:y", -0.35, 0.25).set_ease(Tween.EASE_IN)
	tw.tween_callback(_trava.queue_free)
	var tp := _porta.create_tween()
	tp.tween_interval(0.35)
	tp.tween_property(_porta, "rotation:x", -PI * 0.5, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tp.tween_callback(func() -> void:
		Game.shake(0.4, 0.3)
		_estouro()
		aberta.emit())


## Estouro de raios quando a Mistral sai.
func _estouro() -> void:
	_luz.light_energy = 12.0
	_luz.omni_range = 14.0
	var tl := create_tween()
	tl.tween_property(_luz, "light_energy", 0.0, 1.2)
	for c in _arcos.get_children():
		c.queue_free()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for k in 10:
		var ang := TAU * k / 10.0
		var a := Vector3(0, 1.6, -1.6)
		var b := a + Vector3(cos(ang) * rng.randf_range(2.5, 4.5), rng.randf_range(0.5, 3.5), sin(ang) * rng.randf_range(2.5, 4.5))
		var mi := SelvaKit.raio_eletrico(self, a, b, rng.randi(), 0.05)
		var tm := mi.create_tween()
		tm.tween_interval(0.5 + k * 0.03)
		tm.tween_callback(mi.queue_free)


func _process(delta: float) -> void:
	_t += delta
	if not is_open and fmod(_t, 0.35) < delta:
		_novos_arcos()
		_luz.light_energy = randf_range(1.0, 2.6)
	if _cortando > 0.0:
		_cortando -= delta
		if _cortando <= 0.0:
			_faiscas.emitting = false
			_rotulo.visible = false


func _make_faiscas() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, -1)
	pm.spread = 60.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 4.5
	pm.gravity = Vector3(0, -9.0, 0)
	pm.color = Color(1.0, 0.6, 0.2)
	p.process_material = pm
	var sp := SphereMesh.new()
	sp.radius = 0.025
	sp.height = 0.05
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.7, 0.3)
	sp.material = m
	p.draw_pass_1 = sp
	p.amount = 50
	p.lifetime = 0.5
	p.emitting = false
	return p
