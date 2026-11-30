class_name SentinelaModelo
extends Node3D
## Modelo do Sentinela Ômega (chefe da missão 3), montado por código.
## Regra de cenário também no robô: nenhuma peça é caixa reta. Tudo sai de
## perfis octogonais (cantos chanfrados) ligados em anéis, com afunilamentos
## e cortes diagonais. Texturas PBR do ambientCG + camada de detalhe gerada
## (frestas, rebites, grelhas e sujeira) + decalques (número de série e
## faixas de aviso). Ver tools/gera_sentinela_texturas.py.
##
## Frente do modelo = -Z (igual aos outros atores). Altura total ~9 m.
## A animação é procedural: o chefe só ajusta as variáveis de pose abaixo.

const TEX := "res://assets/textures/%s/%s_%s.jpg"
const DETALHE := preload("res://assets/sentinela/painel_detalhe.png")
const DETALHE_N := preload("res://assets/sentinela/painel_normal.png")
const ESTAMPA := preload("res://assets/sentinela/estampa.png")

const HIP_Y := 4.2

## Cores das luzes por fase: azul (Blindado), laranja (Arsenal), vermelho (Sobrecarga).
const FASE_COR := [Color(0.25, 0.75, 1.0), Color(1.0, 0.5, 0.12), Color(1.0, 0.12, 0.1)]

# ------------------------------------------------------------ pose (0..1)
## Passo: avança enquanto anda (radianos).
var walk_cycle: float = 0.0
var walking: float = 0.0
## Perna levantada para o Pisão: -1 esquerda, 1 direita.
var stomp_side: int = 1
var stomp_lift: float = 0.0
## Braço direito (canhão) e esquerdo (punho) apontando para a frente.
var aim_right: float = 0.0
var aim_left: float = 0.0
## Ajoelhado (troca de fase e tontura).
var kneel: float = 0.0
## Escotilha do peito aberta (fase 3).
var hatch_open: float = 0.0
## Propulsores das costas acesos.
var thrust: float = 0.0
## Brilho extra das luzes (aviso).
var charge: float = 0.0
## Tremor (tonto ou morrendo).
var shake_amount: float = 0.0

var glow_color: Color = FASE_COR[0]

# ------------------------------------------------------------ peças
var hips: Node3D
var torso: Node3D
var head: Node3D
var legs: Array[Dictionary] = []
var arm_l: Dictionary
var arm_r: Dictionary
var hatch_l: Node3D
var hatch_r: Node3D
var core: MeshInstance3D
var core_ring: MeshInstance3D
var plate_l: Node3D
var plate_r: Node3D
var fist: Node3D
var muzzle: Node3D
var emitter: Node3D
var pods: Array[Node3D] = []
var thrusters: Array[Node3D] = []
var shield_bubble: MeshInstance3D

var _mats: Dictionary = {}
var _glow_mats: Array[StandardMaterial3D] = []
var _flash: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	_build()


# ================================================================ materiais

func _mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"blindagem":
			_pbr(m, "PaintedMetal013", 2.2, Color(0.56, 0.6, 0.68))
			m.metallic = 0.55
			_detalhe(m, 1.6)
		"blindagem_escura":
			_pbr(m, "Metal027", 1.6, Color(1.25, 1.3, 1.4))
			m.metallic = 0.7
			_detalhe(m, 1.2)
		"estrutura":
			_pbr(m, "MetalPlates013", 1.8, Color(0.8, 0.8, 0.82))
			m.metallic = 0.8
		"pistao":
			_pbr(m, "Metal032", 1.0, Color(1, 1, 1))
			m.metallic = 1.0
			m.roughness = 0.28
		"borracha":
			_pbr(m, "Rubber004", 0.8, Color(0.55, 0.55, 0.58))
			m.metallic = 0.0
		"aviso":
			m.albedo_texture = load(TEX % ["PaintedMetal016", "PaintedMetal016", "color"])
			m.normal_enabled = true
			m.normal_texture = load(TEX % ["PaintedMetal016", "PaintedMetal016", "normal"])
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE / 1.2
			m.metallic = 0.4
			m.roughness = 0.6
		"vidro":
			m.albedo_color = Color(0.05, 0.06, 0.08)
			m.metallic = 0.9
			m.roughness = 0.08
		"escudo":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.albedo_color = Color(0.3, 0.8, 1.0, 0.18)
	_mats[key] = m
	return m


func _pbr(m: StandardMaterial3D, id: String, size: float, tint: Color) -> void:
	m.albedo_texture = load(TEX % [id, id, "color"])
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(TEX % [id, id, "normal"])
	m.normal_scale = 1.2
	if ResourceLoader.exists(TEX % [id, id, "roughness"]):
		m.roughness_texture = load(TEX % [id, id, "roughness"])
		m.roughness = 1.0
	# Projeção pelo objeto (não pelo mundo): a textura acompanha a peça quando ela se move.
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_triplanar_sharpness = 6.0
	m.uv1_scale = Vector3.ONE / size
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


## Camada de detalhe: frestas de painel, rebites e sujeira por cima da foto.
func _detalhe(m: StandardMaterial3D, size: float) -> void:
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_albedo = DETALHE
	m.detail_normal = DETALHE_N
	m.uv2_triplanar = true
	m.uv2_world_triplanar = false
	m.uv2_triplanar_sharpness = 6.0
	m.uv2_scale = Vector3.ONE / size


func _glow(energy: float = 3.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.1, 0.1, 0.1)
	m.emission_enabled = true
	m.emission = glow_color
	m.emission_energy_multiplier = energy
	m.set_meta("base_energy", energy)
	_glow_mats.append(m)
	return m


# ================================================================ geometria

## Octógono (retângulo com cantos chanfrados) no plano XZ.
static func oct(w: float, d: float, c: float) -> PackedVector2Array:
	var x := w * 0.5
	var z := d * 0.5
	c = minf(c, minf(x, z) * 0.95)
	return PackedVector2Array([
		Vector2(-x + c, -z), Vector2(x - c, -z), Vector2(x, -z + c), Vector2(x, z - c),
		Vector2(x - c, z), Vector2(-x + c, z), Vector2(-x, z - c), Vector2(-x, -z + c)])


## Liga anéis ao longo do eixo Y local. Cada anel: [perfil, y, deslocamento Vector2(x, z)].
## Todos os perfis com o mesmo número de pontos. Faces planas (normais por face).
static func loft(rings: Array, cap_bottom: bool = true, cap_top: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for r in rings:
		var prof: PackedVector2Array = r[0]
		var y: float = r[1]
		var off: Vector2 = r[2] if r.size() > 2 else Vector2.ZERO
		var ring: Array[Vector3] = []
		for p in prof:
			ring.append(Vector3(p.x + off.x, y, p.y + off.y))
		pts.append(ring)
	var center := Vector3.ZERO
	var count := 0
	for ring in pts:
		for p in ring:
			center += p
			count += 1
	center /= float(count)
	for i in range(pts.size() - 1):
		var a: Array = pts[i]
		var b: Array = pts[i + 1]
		var n := a.size()
		for k in n:
			var j := (k + 1) % n
			_face(st, [a[k], a[j], b[j], b[k]], center)
	if cap_bottom:
		_face(st, pts[0], center)
	if cap_top:
		_face(st, pts[pts.size() - 1], center)
	return st.commit()


## Face convexa (leque) com normal plana apontando para fora do centro.
static func _face(st: SurfaceTool, poly: Array, center: Vector3) -> void:
	if poly.size() < 3:
		return
	var nm := Vector3.ZERO
	for i in range(1, poly.size() - 1):
		nm += (poly[i] - poly[0]).cross(poly[i + 1] - poly[0])
	if nm.length() < 1e-6:
		return
	nm = nm.normalized()
	var mid := Vector3.ZERO
	for p in poly:
		mid += p
	mid /= float(poly.size())
	if nm.dot(mid - center) < 0.0:
		nm = -nm
	for i in range(1, poly.size() - 1):
		var a: Vector3 = poly[0]
		var b: Vector3 = poly[i]
		var c: Vector3 = poly[i + 1]
		if (b - a).cross(c - a).dot(nm) > 0.0:
			var t := b
			b = c
			c = t
		for p in [a, b, c]:
			st.set_normal(nm)
			st.add_vertex(p)


## Bloco chanfrado em todas as arestas: largura w (x), altura h (y), fundo d (z).
## taper: escala do topo em relação à base; c: chanfro.
static func bloco(w: float, h: float, d: float, c: float, taper: Vector2 = Vector2.ONE, top_off: Vector2 = Vector2.ZERO) -> ArrayMesh:
	var b := minf(c, h * 0.3)
	var wt := w * taper.x
	var dt := d * taper.y
	return loft([
		[oct(w - 2.0 * b, d - 2.0 * b, c), -h * 0.5],
		[oct(w, d, c), -h * 0.5 + b],
		[oct(wt, dt, c), h * 0.5 - b, top_off],
		[oct(wt - 2.0 * b, dt - 2.0 * b, c), h * 0.5, top_off],
	])


func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _pivot(parent: Node3D, pos: Vector3, nm: String) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.position = pos
	parent.add_child(n)
	return n


func _cyl(r_top: float, r_bot: float, h: float, sides: int = 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = sides
	m.rings = 1
	return m


func _sphere(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	return m


func _decal(parent: Node3D, pos: Vector3, size: Vector3, rot_deg: Vector3, region: Rect2 = Rect2(0, 0, 1, 1)) -> Decal:
	var d := Decal.new()
	d.texture_albedo = ESTAMPA
	d.size = size
	d.position = pos
	d.rotation_degrees = rot_deg
	d.upper_fade = 0.05
	d.lower_fade = 0.05
	d.albedo_mix = 0.92
	d.normal_fade = 0.6
	# Só a parte da estampa pedida (o decalque usa a textura toda; a região vira escala).
	parent.add_child(d)
	return d


# ================================================================ montagem

func _build() -> void:
	var arm := _mat("blindagem")
	var dark := _mat("blindagem_escura")
	var frame := _mat("estrutura")
	var steel := _mat("pistao")
	var rubber := _mat("borracha")
	var hazard := _mat("aviso")

	hips = _pivot(self, Vector3(0, HIP_Y, 0), "Quadril")
	# Pélvis: bloco chanfrado afunilado para baixo, com saia diagonal na frente.
	_part(hips, bloco(3.0, 1.0, 1.9, 0.3, Vector2(1.15, 1.05)), frame, Vector3(0, 0.1, 0))
	_part(hips, bloco(1.6, 0.9, 0.35, 0.18, Vector2(0.7, 1.0)), arm, Vector3(0, -0.25, -1.0), Vector3(-18, 0, 0))
	_part(hips, bloco(2.4, 0.5, 1.6, 0.18), dark, Vector3(0, 0.75, 0))

	for side in [-1, 1]:
		legs.append(_build_leg(side, arm, dark, frame, steel, rubber, hazard))

	torso = _pivot(hips, Vector3(0, 0.9, 0), "Tronco")
	# Cintura com cabos de borracha.
	_part(torso, loft([[oct(1.5, 1.1, 0.35), 0.0], [oct(1.2, 0.9, 0.3), 0.45], [oct(1.6, 1.2, 0.35), 0.9]]), dark, Vector3.ZERO)
	for x in [-0.45, 0.45]:
		_part(torso, _cyl(0.09, 0.09, 1.1, 8), rubber, Vector3(x, 0.45, 0.62), Vector3(10, 0, 0))
	# Peito em V: largo nos ombros, afunila na cintura; frente inclinada.
	var chest := loft([
		[oct(1.8, 1.2, 0.35), 0.7],
		[oct(2.9, 1.9, 0.55), 1.5, Vector2(0, -0.05)],
		[oct(3.9, 2.3, 0.7), 2.6, Vector2(0, -0.1)],
		[oct(4.0, 2.2, 0.75), 3.1, Vector2(0, -0.05)],
		[oct(3.0, 1.7, 0.55), 3.55, Vector2(0, 0.05)],
	])
	_part(torso, chest, arm, Vector3.ZERO)
	# Costas: mochila de energia com aletas diagonais.
	_part(torso, bloco(2.2, 1.8, 0.9, 0.3, Vector2(0.8, 0.9)), dark, Vector3(0, 2.4, 1.25))
	for i in 4:
		_part(torso, bloco(2.0, 0.08, 0.5, 0.03), frame, Vector3(0, 1.85 + i * 0.32, 1.75), Vector3(30, 0, 0))
	# Propulsores das costas, inclinados para fora.
	for x in [-0.75, 0.75]:
		var t := _pivot(torso, Vector3(x, 3.2, 1.45), "Propulsor")
		t.rotation_degrees = Vector3(-25, 0, -18.0 * signf(x))
		_part(t, _cyl(0.32, 0.42, 1.2, 10), frame, Vector3(0, 0.3, 0))
		_part(t, _cyl(0.42, 0.5, 0.25, 10), steel, Vector3(0, -0.35, 0))
		var nozzle := _part(t, _cyl(0.36, 0.36, 0.06, 12), _glow(1.5), Vector3(0, -0.5, 0))
		nozzle.name = "Bocal"
		thrusters.append(t)

	# Núcleo no peito, atrás da escotilha.
	var core_root := _pivot(torso, Vector3(0, 2.1, -1.0), "Nucleo")
	_part(core_root, loft([[oct(1.5, 0.5, 0.4), -0.65], [oct(1.5, 0.5, 0.4), 0.65]]), _mat("vidro"), Vector3(0, 0, 0.15))
	core = _part(core_root, _sphere(0.45), _glow(5.0), Vector3(0, 0, 0.2))
	var torus := TorusMesh.new()
	torus.inner_radius = 0.56
	torus.outer_radius = 0.66
	torus.rings = 24
	torus.ring_segments = 8
	core_ring = _part(core_root, torus, _glow(3.0), Vector3(0, 0, -0.08), Vector3(90, 0, 0))
	# Escotilha em duas folhas com dobradiça nas laterais (abre na fase 3).
	for side in [-1, 1]:
		var hinge := _pivot(core_root, Vector3(0.82 * side, 0, -0.3), "Escotilha")
		_part(hinge, bloco(0.85, 1.4, 0.22, 0.12, Vector2(0.92, 1.0)), arm, Vector3(-0.42 * side, 0, -0.05))
		_part(hinge, bloco(0.06, 1.1, 0.05, 0.02), _glow(2.0), Vector3(-0.8 * side, 0, -0.17))
		if side < 0:
			hatch_l = hinge
		else:
			hatch_r = hinge

	# Placas laterais (o Feixe corta): grandes, inclinadas, com borda vermelha.
	plate_l = _build_plate(-1, arm, hazard)
	plate_r = _build_plate(1, arm, hazard)

	# Cabeça: capacete em cunha com viseira diagonal e emissor supressor.
	head = _pivot(torso, Vector3(0, 3.55, -0.15), "Cabeca")
	_part(head, _cyl(0.38, 0.45, 0.35, 10), steel, Vector3(0, 0.15, 0))
	var helmet := loft([
		[oct(1.1, 1.2, 0.3), 0.25],
		[oct(1.35, 1.45, 0.4), 0.6, Vector2(0, -0.1)],
		[oct(1.25, 1.35, 0.4), 1.05, Vector2(0, -0.05)],
		[oct(0.7, 0.9, 0.25), 1.3, Vector2(0, 0.05)],
	])
	_part(head, helmet, arm, Vector3.ZERO)
	_part(head, bloco(1.05, 0.2, 0.25, 0.08, Vector2(0.85, 1.0)), _glow(4.0), Vector3(0, 0.78, -0.72), Vector3(-12, 0, 0))
	_part(head, bloco(1.25, 0.12, 0.3, 0.05), hazard, Vector3(0, 0.5, -0.75), Vector3(-25, 0, 0))
	emitter = _pivot(head, Vector3(0, 1.3, 0.05), "Emissor")
	_part(emitter, bloco(0.3, 0.6, 0.3, 0.1, Vector2(0.4, 0.4)), frame, Vector3(0, 0.3, 0))
	var em_mat := _glow(3.0)
	em_mat.emission = Color(0.7, 0.45, 1.0)
	_glow_mats.erase(em_mat)
	_part(emitter, _sphere(0.18), em_mat, Vector3(0, 0.68, 0))

	# Braços. Esquerdo: punho foguete; direito: canhão laser.
	arm_l = _build_arm(-1, arm, dark, frame, steel, rubber, hazard)
	arm_r = _build_arm(1, arm, dark, frame, steel, rubber, hazard)

	# Escudo adaptativo: bolha em volta do peito (cor do herói mais usado).
	shield_bubble = _part(torso, _sphere(2.9), _mat("escudo"), Vector3(0, 2.2, -0.2))
	shield_bubble.scale = Vector3(1.0, 0.85, 0.75)
	shield_bubble.visible = false
	shield_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Decalques: número de série no peito, olho do Protocolo nos ombros, aviso na coxa.
	_decal(torso, Vector3(-1.15, 2.95, -1.05), Vector3(1.3, 1.2, 0.65), Vector3(-90, 0, 0))
	_decal(torso, Vector3(1.15, 2.95, -1.05), Vector3(1.3, 1.2, 0.65), Vector3(-90, 0, 0))
	set_glow_color(FASE_COR[0])


func _build_leg(side: int, arm: Material, dark: Material, frame: Material, steel: Material, rubber: Material, hazard: Material) -> Dictionary:
	var hip := _pivot(hips, Vector3(1.3 * side, -0.1, 0), "Coxa")
	_part(hip, _sphere(0.6), steel, Vector3.ZERO)
	# Coxa afunilada com placa frontal em diagonal.
	_part(hip, loft([[oct(1.15, 1.25, 0.32), -2.0], [oct(1.35, 1.45, 0.4), -0.9], [oct(1.15, 1.25, 0.32), -0.1]]), frame, Vector3.ZERO)
	_part(hip, bloco(1.2, 1.5, 0.3, 0.14, Vector2(0.75, 1.0)), arm, Vector3(0, -1.0, -0.72), Vector3(8, 0, 0))
	_part(hip, bloco(0.35, 1.3, 0.9, 0.12), arm, Vector3(0.72 * side, -1.0, 0), Vector3(0, 0, -6.0 * side))
	var knee := _pivot(hip, Vector3(0, -2.0, 0), "Joelho")
	_part(knee, bloco(0.95, 0.75, 0.85, 0.22), dark, Vector3(0, 0, -0.2), Vector3(20, 0, 0))
	_part(knee, bloco(0.7, 0.18, 0.4, 0.06), hazard, Vector3(0, 0.1, -0.62), Vector3(-35, 0, 0))
	# Canela que alarga embaixo (pesada), com pistão atrás.
	_part(knee, loft([[oct(0.95, 1.05, 0.28), -0.15], [oct(1.25, 1.35, 0.38), -1.3], [oct(1.4, 1.45, 0.4), -1.85]]), arm, Vector3.ZERO)
	_part(knee, _cyl(0.12, 0.12, 1.4, 8), steel, Vector3(0, -0.95, 0.78), Vector3(-8, 0, 0))
	_part(knee, _cyl(0.2, 0.2, 0.5, 8), frame, Vector3(0, -0.4, 0.74), Vector3(-8, 0, 0))
	var ankle := _pivot(knee, Vector3(0, -2.0, 0), "Tornozelo")
	_part(ankle, _sphere(0.42), steel, Vector3(0, 0.15, 0))
	# Pé em cunha: bico chanfrado para a frente, calcanhar curto.
	var foot := loft([
		[PackedVector2Array([Vector2(-0.75, -1.25), Vector2(0.75, -1.25), Vector2(0.85, -0.9), Vector2(0.8, 0.7), Vector2(0.6, 0.9), Vector2(-0.6, 0.9), Vector2(-0.8, 0.7), Vector2(-0.85, -0.9)]), -0.2],
		[PackedVector2Array([Vector2(-0.6, -1.0), Vector2(0.6, -1.0), Vector2(0.7, -0.7), Vector2(0.65, 0.6), Vector2(0.5, 0.75), Vector2(-0.5, 0.75), Vector2(-0.65, 0.6), Vector2(-0.7, -0.7)]), 0.25],
	])
	_part(ankle, foot, frame, Vector3(0, 0, -0.2))
	_part(ankle, bloco(1.3, 0.12, 0.35, 0.05), hazard, Vector3(0, 0.05, -1.3), Vector3(-40, 0, 0))
	return {"hip": hip, "knee": knee, "ankle": ankle, "side": side}


func _build_plate(side: int, arm: Material, hazard: Material) -> Node3D:
	var p := _pivot(torso, Vector3(2.05 * side, 2.15, -0.1), "Placa")
	p.rotation_degrees = Vector3(0, 0, 12.0 * side)
	_part(p, bloco(0.4, 2.0, 1.9, 0.18, Vector2(1.0, 0.8)), arm, Vector3.ZERO)
	var edge := _glow(3.5)
	edge.emission = Color(1.0, 0.18, 0.22)
	_glow_mats.erase(edge)
	_part(p, bloco(0.08, 1.8, 0.08, 0.03), edge, Vector3(0.2 * side, 0, -0.85))
	_part(p, bloco(0.08, 1.8, 0.08, 0.03), edge, Vector3(0.2 * side, 0, 0.75))
	_part(p, bloco(0.42, 0.18, 1.6, 0.05), hazard, Vector3(0, -0.75, 0))
	return p


func _build_arm(side: int, arm: Material, dark: Material, frame: Material, steel: Material, rubber: Material, hazard: Material) -> Dictionary:
	var shoulder := _pivot(torso, Vector3(2.45 * side, 3.0, 0), "Ombro")
	_part(shoulder, _sphere(0.62), steel, Vector3.ZERO)
	# Ombreira: casco chanfrado inclinado para fora.
	var pauld := loft([[oct(1.3, 1.5, 0.35), -0.3], [oct(1.5, 1.7, 0.45), 0.2], [oct(1.05, 1.25, 0.3), 0.55]])
	_part(shoulder, pauld, arm, Vector3(0.25 * side, 0.35, 0), Vector3(0, 0, -14.0 * side))
	# Casulo de mísseis em cima da ombreira, com 6 bocas.
	var pod := _pivot(shoulder, Vector3(0.25 * side, 1.0, 0.15), "Misseis")
	_part(pod, bloco(1.1, 0.55, 1.3, 0.15, Vector2(0.9, 0.85)), dark, Vector3.ZERO)
	var pod_glow := _glow(2.5)
	pod_glow.emission = Color(1.0, 0.55, 0.15)
	_glow_mats.erase(pod_glow)
	for i in 3:
		for j in 2:
			_part(pod, _cyl(0.11, 0.11, 0.06, 10), pod_glow, Vector3(-0.3 + i * 0.3, 0.29, -0.25 + j * 0.45))
	pods.append(pod)
	var upper := _pivot(shoulder, Vector3(0, -0.2, 0), "Braco")
	_part(upper, loft([[oct(0.85, 0.9, 0.25), -1.9], [oct(1.0, 1.05, 0.3), -0.9], [oct(0.85, 0.9, 0.25), -0.1]]), frame, Vector3.ZERO)
	_part(upper, bloco(0.3, 1.3, 0.85, 0.12), arm, Vector3(0.5 * side, -1.0, 0), Vector3(0, 0, -5.0 * side))
	_part(upper, _cyl(0.08, 0.08, 1.6, 8), rubber, Vector3(-0.45 * side, -1.0, 0.4))
	var elbow := _pivot(upper, Vector3(0, -2.0, 0), "Cotovelo")
	_part(elbow, _sphere(0.48), steel, Vector3.ZERO)
	var out := {"shoulder": shoulder, "upper": upper, "elbow": elbow, "side": side}
	if side < 0:
		# Antebraço pesado que termina no punho foguete (destacável).
		_part(elbow, loft([[oct(0.95, 1.0, 0.28), -0.2], [oct(1.25, 1.3, 0.38), -1.2], [oct(1.1, 1.15, 0.32), -1.75]]), arm, Vector3.ZERO)
		_part(elbow, bloco(1.2, 0.15, 0.4, 0.05), hazard, Vector3(0, -1.5, -0.6), Vector3(-30, 0, 0))
		fist = _pivot(elbow, Vector3(0, -2.2, 0), "Punho")
		_part(fist, bloco(1.15, 0.95, 1.1, 0.28, Vector2(0.9, 0.9)), dark, Vector3.ZERO)
		for i in 4:
			_part(fist, bloco(0.24, 0.35, 0.3, 0.08), frame, Vector3(-0.39 + i * 0.26, -0.58, -0.25))
		var exhaust := _glow(0.0)
		exhaust.emission = Color(1.0, 0.55, 0.15)
		_glow_mats.erase(exhaust)
		var ex := _part(fist, _cyl(0.3, 0.3, 0.05, 12), exhaust, Vector3(0, 0.5, 0))
		ex.name = "Exaustor"
		out["fist_exhaust"] = exhaust
	else:
		# Antebraço-canhão: cano com aletas e boca vermelha.
		_part(elbow, loft([[oct(0.9, 0.95, 0.26), -0.2], [oct(1.15, 1.2, 0.35), -0.9], [oct(0.95, 1.0, 0.28), -1.5]]), dark, Vector3.ZERO)
		_part(elbow, _cyl(0.36, 0.42, 1.0, 12), frame, Vector3(0, -1.95, 0))
		for i in 3:
			_part(elbow, _cyl(0.5, 0.5, 0.08, 12), steel, Vector3(0, -1.65 - i * 0.22, 0))
		muzzle = _pivot(elbow, Vector3(0, -2.5, 0), "Boca")
		var mz_mat := _glow(4.0)
		mz_mat.emission = Color(1.0, 0.16, 0.12)
		_glow_mats.erase(mz_mat)
		_part(muzzle, _cyl(0.26, 0.26, 0.06, 12), mz_mat, Vector3.ZERO)
		out["muzzle_mat"] = mz_mat
	return out


# ================================================================ pose

func set_glow_color(c: Color) -> void:
	glow_color = c
	for m in _glow_mats:
		m.emission = c


func flash() -> void:
	_flash = 0.1


func set_shield(on: bool, c: Color = Color.WHITE) -> void:
	shield_bubble.visible = on
	if on:
		_mat("escudo").albedo_color = Color(c.r, c.g, c.b, 0.22)


func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta)
	var w := walking
	var s := sin(walk_cycle)
	# Pernas: passo alternado + pisão + ajoelhar.
	for leg in legs:
		var side: int = leg["side"]
		# Ângulo positivo = coxa para a frente; joelho negativo = canela para trás.
		var swing := s * 0.35 * w * float(side)
		var lift := stomp_lift if side == stomp_side else 0.0
		var kh: float = 1.45 if side < 0 else -0.2
		var kk: float = -1.35 if side < 0 else -1.37
		var hip_x := lerpf(swing + lift * 0.95, kh, kneel)
		var knee_x := lerpf(-maxf(0.0, s * float(side)) * 0.55 * w - lift * 1.35, kk, kneel)
		(leg["hip"] as Node3D).rotation.x = hip_x
		(leg["knee"] as Node3D).rotation.x = knee_x
		(leg["ankle"] as Node3D).rotation.x = -(hip_x + knee_x) * (1.0 - kneel * 0.6)
	hips.position.y = HIP_Y - absf(cos(walk_cycle)) * 0.12 * w - kneel * 2.0 + stomp_lift * 0.15
	hips.position.z = -kneel * 0.3
	hips.rotation.z = s * 0.03 * w
	torso.rotation.x = -kneel * 0.3 - stomp_lift * 0.12
	torso.rotation.y = -s * 0.06 * w
	# Braços: balanço ao andar e mira para a frente.
	var arm_swing := -s * 0.25 * w
	(arm_l["upper"] as Node3D).rotation.x = lerpf(arm_swing, 1.45, aim_left) + kneel * 0.5
	(arm_r["upper"] as Node3D).rotation.x = lerpf(-arm_swing, 1.45, aim_right) + kneel * 0.5
	(arm_l["elbow"] as Node3D).rotation.x = lerpf(0.25, 0.05, aim_left)
	(arm_r["elbow"] as Node3D).rotation.x = lerpf(0.25, 0.05, aim_right)
	(arm_l["upper"] as Node3D).rotation.z = -0.12 + kneel * 0.2
	(arm_r["upper"] as Node3D).rotation.z = 0.12 - kneel * 0.2
	head.rotation.x = -kneel * 0.25 + sin(_t * 0.7) * 0.03
	hatch_l.rotation.y = -hatch_open * 1.35
	hatch_r.rotation.y = hatch_open * 1.35
	# Luzes: pulsam devagar, sobem com a carga, piscam branco no acerto.
	var pulse := 0.85 + 0.15 * sin(_t * 3.0) + charge * 1.5
	for m in _glow_mats:
		var base: float = m.get_meta("base_energy", 3.0)
		m.emission_energy_multiplier = base * pulse
		m.emission = glow_color.lerp(Color.WHITE, 0.6) if _flash > 0.0 else glow_color
	core.scale = Vector3.ONE * (1.0 + charge * 0.35 + 0.05 * sin(_t * 5.0))
	core_ring.rotation.y += delta * (1.0 + charge * 6.0)
	for t in thrusters:
		var nz := t.get_node("Bocal") as MeshInstance3D
		var nm := nz.material_override as StandardMaterial3D
		nm.emission_energy_multiplier = 0.6 + thrust * 8.0
	if shake_amount > 0.0:
		hips.position.x = randf_range(-1, 1) * shake_amount
	else:
		hips.position.x = 0.0


## Ponto do mundo da boca do canhão e do núcleo.
func muzzle_point() -> Vector3:
	return muzzle.global_position


func core_point() -> Vector3:
	return core.global_position
