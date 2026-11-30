class_name Cortavel
extends Node3D
## Obstáculo da selva que só o Feixe passa: segurar Q com o raio nele.
##   "tronco": tronco caído atravessado na trilha. Corta no meio e as
##             metades giram para os lados (viram cobertura).
##   "ponte":  árvore morta inclinada na beira da ravina. Corta a base e ela
##             cai atravessada, virando ponte.
## O cadeado da caixa de ferro usa a mesma ideia (ver CaixaFerro).

signal cortado

@export var tipo: String = "tronco"
## Tronco: comprimento e raio. Ponte: altura da árvore e raio.
@export var comprimento: float = 11.0
@export var raio: float = 0.85
@export var tempo_corte: float = 2.0
var cut_radius: float = 2.2
var semente: int = 1
## Ponte: até onde ela cai (comprimento deitada) e para que lado (yaw).
var vao_ponte: float = 10.0

var progresso: float = 0.0
var aberto: bool = false
var _corpo: StaticBody3D
var _linha: MeshInstance3D
var _linha_mat: StandardMaterial3D
var _faiscas: GPUParticles3D
var _rotulo: Label3D
var _cortando: float = 0.0
var _metades: Array[Node3D] = []
var _quentes: Array[ShaderMaterial] = []
var _arvore: Node3D
var _som_t: float = 0.0


func _ready() -> void:
	add_to_group("cortaveis")
	if tipo == "ponte":
		_monta_ponte()
	else:
		_monta_tronco()
	_faiscas = _make_faiscas()
	add_child(_faiscas)
	_rotulo = Label3D.new()
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.font_size = 48
	_rotulo.pixel_size = 0.006
	_rotulo.outline_size = 12
	_rotulo.position = Vector3(0, raio * 2.0 + 1.0, 0) if tipo == "tronco" else Vector3(0, 2.6, 0)
	_rotulo.visible = false
	add_child(_rotulo)


func can_cut() -> bool:
	return not aberto


# ---------------------------------------------------------------- tronco

func _monta_tronco() -> void:
	var meio := Node3D.new()
	meio.name = "Inteiro"
	meio.position = Vector3(0, raio * 0.9, 0)
	add_child(meio)
	var half := comprimento * 0.5
	var inteiro := SelvaKit.meio_tronco(meio, -half, half, raio, semente, 99.0, false)
	SelvaKit.folhas_no_tronco(inteiro, -half + 0.5, half - 0.5, raio, semente)
	SelvaKit.raizes_arrancadas(inteiro, Vector3(half, 0, 0), Vector3.RIGHT, raio, semente)
	_metades.append(meio)
	var box := BoxShape3D.new()
	box.size = Vector3(comprimento, raio * 2.0, raio * 2.0)
	_corpo = SelvaKit._solid(self, box, Transform3D(Basis(), Vector3(0, raio * 0.9, 0)))
	_corpo.name = "Colisao"
	# Linha em brasa: arco que desce pela lateral, do topo para a base.
	_linha_mat = StandardMaterial3D.new()
	_linha_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_linha_mat.albedo_color = Color(1.0, 0.55, 0.15) * 3.0
	_linha = MeshInstance3D.new()
	_linha.material_override = _linha_mat
	_linha.position = Vector3(0, raio * 0.9, 0)
	add_child(_linha)


func _desenha_linha(f: float) -> Vector3:
	# Os dois lados do tronco: o arco cresce do topo para baixo dos dois lados.
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	var n := 14
	var ang_max := PI * f
	for k in n + 1:
		var a := -ang_max + 2.0 * ang_max * k / n
		pts.append(Vector3(0, cos(a) * (raio + 0.02), sin(a) * (raio + 0.02)))
		rr.append(0.04)
	if f > 0.01:
		_linha.mesh = SelvaKit.sweep(pts, rr, rr, 5)
	return _linha.position + pts[n]


func _abre_tronco() -> void:
	_corpo.queue_free()
	_linha.visible = false
	var meio := _metades[0]
	meio.queue_free()
	_metades.clear()
	var half := comprimento * 0.5
	var lados := [[-half, -0.18, -1], [0.18, half, 1]]
	for i in 2:
		var l: Array = lados[i]
		var piv := Node3D.new()
		piv.position = Vector3(float(l[2]) * half, raio * 0.9, 0)
		add_child(piv)
		var parte := SelvaKit.meio_tronco(piv, float(l[0]) - piv.position.x, float(l[1]) - piv.position.x, raio, semente + i, (0.0 - piv.position.x) + (-0.18 if i == 0 else 0.18), true)
		if i == 0:
			SelvaKit.folhas_no_tronco(parte, float(l[0]) - piv.position.x + 0.5, -0.5 - piv.position.x, raio, semente)
		else:
			SelvaKit.raizes_arrancadas(parte, Vector3(half - piv.position.x, 0, 0), Vector3.RIGHT, raio, semente)
		# Material quente próprio (esfria sozinho).
		for mi in parte.find_children("*", "MeshInstance3D", true, false):
			var m := (mi as MeshInstance3D).material_override as ShaderMaterial
			if m != null and m.get_shader_parameter("calor") != null and float(m.get_shader_parameter("calor")) > 0.0:
				var q := m.duplicate() as ShaderMaterial
				(mi as MeshInstance3D).material_override = q
				_quentes.append(q)
		_metades.append(piv)
		# Gira para o lado (o corte se afasta da trilha) e desliza para fora.
		var giro := 0.55 * (1.0 if i == 0 else -1.0)
		var tw := piv.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(piv, "rotation:y", giro, 0.9)
		tw.parallel().tween_property(piv, "position", piv.position + Vector3(float(l[2]) * 0.9, -0.12, 0), 0.9)
		tw.tween_callback(_cobertura.bind(piv, float(l[0]) - piv.position.x, float(l[1]) - piv.position.x))
	for q in _quentes:
		var tq := create_tween()
		tq.tween_interval(1.5)
		tq.tween_method(func(v: float) -> void: q.set_shader_parameter("calor", v), 1.0, 0.0, 7.0)


## Cada metade vira cobertura (colisão do mesmo tamanho do desenho).
func _cobertura(piv: Node3D, x0: float, x1: float) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(absf(x1 - x0), raio * 2.0, raio * 2.0)
	SelvaKit._solid(piv, box, Transform3D(Basis(), Vector3((x0 + x1) * 0.5, 0, 0)))


# ---------------------------------------------------------------- árvore-ponte

func _monta_ponte() -> void:
	# Árvore morta, sem copa, inclinada 18° para o lado da queda (-Z local).
	_arvore = Node3D.new()
	_arvore.name = "ArvoreMorta"
	_arvore.rotation.x = -deg_to_rad(18.0)
	add_child(_arvore)
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	for i in 13:
		var f := i / 12.0
		pts.append(Vector3(sin(f * 4.0) * 0.15, comprimento * f, 0))
		ra.append(raio * (1.0 - 0.5 * f) * (1.0 + 0.5 * exp(-f * 12.0)))
	var partes: Array = [SelvaKit.sweep(pts, ra, ra, 14, 0.12, semente, round(TAU * raio / 1.2), 1.6, true)]
	for k in 3:
		var base := pts[7 + k * 2]
		var ang := TAU * k / 3.0
		var d := Vector3(cos(ang), 0, sin(ang))
		var bp := PackedVector3Array([base, base + d * 1.2 + Vector3(0, 1.0, 0), base + d * 2.0 + Vector3(0, 1.4, 0)])
		var br := PackedFloat32Array([raio * 0.3, raio * 0.18, raio * 0.06])
		partes.append(SelvaKit.sweep(bp, br, br, 7, 0.05, semente + k))
	var mi := SelvaKit._mi(_arvore, SelvaKit.juntar(partes), SelvaKit.mat("tronco_caido"))
	mi.name = "Tronco"
	# Toco que fica no chão depois do corte.
	var toco := PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.45, 0)])
	var tr := PackedFloat32Array([raio * 1.5, raio * 1.15])
	SelvaKit._mi(self, SelvaKit.sweep(toco, tr, tr, 14, 0.1, semente, 3.0, 1.6), SelvaKit.mat("tronco_caido"))
	var c := CylinderShape3D.new()
	c.radius = raio * 1.2
	c.height = 4.0
	_corpo = SelvaKit._solid(self, c, Transform3D(Basis(), Vector3(0, 2.0, 0)))
	_linha_mat = StandardMaterial3D.new()
	_linha_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_linha_mat.albedo_color = Color(1.0, 0.55, 0.15) * 3.0
	_linha = MeshInstance3D.new()
	_linha.material_override = _linha_mat
	_linha.position = Vector3(0, 0.5, 0)
	add_child(_linha)


func _desenha_anel(f: float) -> Vector3:
	var pts := PackedVector3Array()
	var rr := PackedFloat32Array()
	var n := 18
	var a0 := PI * 0.5
	for k in n + 1:
		var a := a0 + TAU * f * k / n
		pts.append(Vector3(cos(a) * raio * 1.18, 0, sin(a) * raio * 1.18))
		rr.append(0.05)
	if f > 0.01:
		_linha.mesh = SelvaKit.sweep(pts, rr, rr, 5)
	return _linha.position + pts[n]


func _derruba_arvore() -> void:
	_linha.visible = false
	_corpo.queue_free()
	var tw := _arvore.create_tween()
	tw.tween_property(_arvore, "rotation:x", -deg_to_rad(40.0), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(_arvore, "rotation:x", -PI * 0.5, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_arvore, "position:y", -raio * 0.75, 0.7)
	tw.tween_callback(func() -> void:
		Game.shake(0.35, 0.4)
		cortado.emit())
	tw.tween_property(_arvore, "rotation:x", -PI * 0.5 + 0.03, 0.12)
	tw.tween_property(_arvore, "rotation:x", -PI * 0.5, 0.15)


## Colisão da ponte: faixa plana na altura do chão, de uma beira à outra.
func colisao_ponte(largura: float = 1.8) -> void:
	var box := BoxShape3D.new()
	box.size = Vector3(largura, 1.0, vao_ponte)
	SelvaKit._solid(self, box, Transform3D(Basis(), Vector3(0, -0.5, -vao_ponte * 0.5)))


# ---------------------------------------------------------------- corte

func cut(delta: float, source: Node) -> void:
	if aberto or not (source is Feixe):
		return
	progresso += delta
	var f := clampf(progresso / tempo_corte, 0.0, 1.0)
	var ponta := _desenha_linha(f) if tipo == "tronco" else _desenha_anel(f)
	_cortando = 0.15
	_faiscas.position = ponta
	_faiscas.emitting = true
	_rotulo.text = "cortando %d%%" % int(f * 100.0)
	_rotulo.visible = true
	_rotulo.modulate = Color(1.0, 0.6, 0.3)
	if progresso >= tempo_corte:
		abrir()


func abrir() -> void:
	if aberto:
		return
	aberto = true
	_faiscas.emitting = false
	_rotulo.visible = false
	Game.shake(0.2, 0.25)
	if tipo == "ponte":
		_derruba_arvore()
	else:
		_abre_tronco()
		cortado.emit()


func _process(delta: float) -> void:
	if _cortando > 0.0:
		_cortando -= delta
		if _cortando <= 0.0:
			_faiscas.emitting = false
			if not aberto:
				_rotulo.visible = false
	if _linha_mat != null:
		_linha_mat.albedo_color = Color(1.0, 0.55, 0.15) * (4.0 if _cortando > 0.0 else 2.0)


func _make_faiscas() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 70.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -9.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color = Color(1.0, 0.6, 0.2)
	p.process_material = pm
	var sp := SphereMesh.new()
	sp.radius = 0.025
	sp.height = 0.05
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.7, 0.3)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.15)
	m.emission_energy_multiplier = 4.0
	sp.material = m
	p.draw_pass_1 = sp
	p.amount = 60
	p.lifetime = 0.6
	p.emitting = false
	return p
