class_name Mobilia
extends RefCounted
## Móveis e objetos das salas do hub (prancha hub-salas-carro-v1): peças com
## quinas chanfradas, tampos de borda inclinada e fotos do ambientCG.
## Cada móvel nasce num "pivô" (posição no chão + giro em graus em y), com a
## frente para +z local. Peças altas colidem; detalhes só desenham.

const TEX := "res://assets/textures/%s/%s_%s.jpg"

static var _m: Dictionary = {}


static func mat(key: String) -> Material:
	if _m.has(key):
		return _m[key]
	var m: Material
	match key:
		"aco":  # armário/arquivo de aço pintado, cinza-esverdeado gasto
			m = Look.surface(Color(0.42, 0.46, 0.44), Look.tex("Metal032", Vector2(1.2, 1.2), Color(0.62, 0.66, 0.58), {"outline": 0.02}))
		"aco_claro":
			m = Look.surface(Color(0.62, 0.6, 0.54), Look.tex("Metal032", Vector2(1.2, 1.2), Color(0.95, 0.88, 0.76), {"outline": 0.02}))
		"inox":
			m = Look.surface(Color(0.7, 0.72, 0.74), Look.tex("Metal032", Vector2(0.8, 0.8), Color(1.0, 0.98, 0.94), {"outline": 0.015}))
		"escuro":
			m = Look.surface(Color(0.08, 0.08, 0.09), {"variation": 0.1, "outline": 0.015})
		"borracha":
			m = Look.surface(Color(0.07, 0.07, 0.075), Look.tex("Leather026", Vector2(0.6, 0.6), Color(1.1, 1.1, 1.1)))
		"vidro":
			m = Look.surface(Color(0.1, 0.16, 0.2), {"variation": 0.15, "noise_scale": 3.0})
		"espelho":
			m = Look.surface(Color(0.45, 0.55, 0.6), {"variation": 0.35, "noise_scale": 5.0})
		"loica":
			m = Look.surface(Color(0.74, 0.73, 0.69), {"variation": 0.12, "outline": 0.015})
		"madeira":
			m = Look.wood(Color(0.42, 0.29, 0.19), 0.02)
		"madeira_clara":
			m = Look.wood(Color(0.55, 0.42, 0.28), 0.02)
		"madeira_escura":
			m = Look.wood(Color(0.26, 0.17, 0.11), 0.02)
		"papelao":
			m = Look.surface(Color(0.6, 0.45, 0.25), Look.tex("Cardboard004", Vector2(0.8, 0.8), Color(0.62, 0.56, 0.5), {"outline": 0.015}))
		"tecido_branco":
			m = Look.surface(Color(0.78, 0.77, 0.74), Look.tex("Fabric045", Vector2(0.8, 0.8), Color(0.95, 0.94, 0.9)))
		"tecido_vermelho":
			m = Look.surface(Color(0.45, 0.17, 0.17), Look.tex("Fabric026", Vector2(0.8, 0.8), Color(1.0, 0.95, 0.95), {"outline": 0.02}))
		"tecido_azul":
			m = Look.surface(Color(0.2, 0.3, 0.45), Look.tex("Fabric026", Vector2(0.8, 0.8), Color(0.55, 0.9, 1.6), {"outline": 0.02}))
		"lona":
			m = Look.surface(Color(0.32, 0.36, 0.26), Look.tex("Fabric045", Vector2(1.2, 1.2), Color(0.45, 0.5, 0.36), {"outline": 0.02}))
		"tapete":
			m = Look.surface(Color(0.4, 0.18, 0.15), Look.tex("Fabric026", Vector2(1.5, 1.5), Color(0.95, 0.75, 0.6)))
		"verde_mesa":
			m = Look.surface(Color(0.1, 0.32, 0.2), Look.tex("Fabric045", Vector2(0.8, 0.8), Color(0.16, 0.42, 0.26), {"outline": 0.02}))
		"azul_mesa":
			m = Look.surface(Color(0.12, 0.25, 0.45), Look.tex("Metal032", Vector2(1.0, 1.0), Color(0.3, 0.55, 1.0), {"outline": 0.02}))
		"tela":
			m = Look.glow(Color(0.35, 0.7, 0.9), 0.9)
		"farol":
			m = Look.glow(Color(1.0, 0.92, 0.7), 2.2)
		"lanterna":
			m = Look.glow(Color(0.9, 0.12, 0.08), 1.6)
		"laranja":
			m = Look.surface(Color(0.9, 0.42, 0.1), Look.tex("Metal032", Vector2(1.0, 1.0), Color(2.2, 1.0, 0.3), {"outline": 0.02}))
		# Furgão: A = o velho da escola (branco, ferrugem); B = reformado.
		"lata_a":
			m = Look.surface(Color(0.86, 0.84, 0.78), Look.tex("PaintedMetal011", Vector2(6.0, 6.0), Color(0.95, 0.92, 0.86), {"outline": 0.03, "tex_contrast": 0.7}))
		"lata_b":
			m = Look.surface(Color(0.2, 0.25, 0.3), Look.tex("Metal032", Vector2(2.0, 2.0), Color(0.42, 0.52, 0.62), {"outline": 0.03}))
		"faixa_a":
			m = Look.surface(Color(0.2, 0.42, 0.75), {"variation": 0.15, "outline": 0.01})
		_:
			m = Look.surface(Color(1, 0, 1))
	_m[key] = m
	return m


# ================================================================ geometria

## Pivô: posição no chão e giro (graus em y). Os móveis se montam nele.
static func pivo(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var p := Node3D.new()
	p.position = pos
	p.rotation_degrees = Vector3(0, yaw, 0)
	parent.add_child(p)
	return p


## Caixa com as quinas verticais chanfradas (c = tamanho do chanfro).
static func chanf(parent: Node3D, centro: Vector3, tam: Vector3, c: float, m: Material, solid: bool = true) -> Node3D:
	var hx := tam.x * 0.5
	var hz := tam.z * 0.5
	c = minf(c, minf(hx, hz) * 0.9)
	var perfil := PackedVector2Array([Vector2(-hx + c, -hz), Vector2(hx - c, -hz), Vector2(hx, -hz + c), Vector2(hx, hz - c), Vector2(hx - c, hz), Vector2(-hx + c, hz), Vector2(-hx, hz - c), Vector2(-hx, -hz + c)])
	var a := centro - Vector3(0, tam.y * 0.5, 0)
	var b := centro + Vector3(0, tam.y * 0.5, 0)
	return BaseKit.prisma(parent, perfil, a, b, Vector3(0, 0, -1), m, solid)


## Tampo: caixa com as bordas de cima chanfradas (frente e trás), ao longo de x.
static func tampo(parent: Node3D, centro: Vector3, tam: Vector3, c: float, m: Material, solid: bool = false) -> Node3D:
	var hz := tam.z * 0.5
	var hy := tam.y * 0.5
	c = minf(c, minf(hz, tam.y) * 0.9)
	# Perfil em (lado = -z, cima = y).
	var perfil := PackedVector2Array([Vector2(-hz, -hy), Vector2(hz, -hy), Vector2(hz, hy - c), Vector2(hz - c, hy), Vector2(-hz + c, hy), Vector2(-hz, hy - c)])
	var a := centro - Vector3(tam.x * 0.5, 0, 0)
	var b := centro + Vector3(tam.x * 0.5, 0, 0)
	return BaseKit.prisma(parent, perfil, a, b, Vector3.UP, m, solid)


## Perfil lateral (z, y) extrudado em x de x0 a x1. O perfil precisa ser convexo.
static func lateral(parent: Node3D, pts: Array, x0: float, x1: float, m: Material, solid: bool = false) -> Node3D:
	var perfil := PackedVector2Array()
	for p in pts:
		perfil.append(Vector2(-(p as Vector2).x, (p as Vector2).y))
	return BaseKit.prisma(parent, perfil, Vector3(x0, 0, 0), Vector3(x1, 0, 0), Vector3.UP, m, solid)


static func peca(parent: Node3D, lo: Vector3, hi: Vector3, m: Material) -> MeshInstance3D:
	return Look.piece(parent, Look.box(hi - lo), m, (lo + hi) * 0.5)


static func cil(parent: Node3D, pos: Vector3, r: float, h: float, m: Material, lados: int = 12, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return Look.piece(parent, Look.cylinder(r, r, h, lados), m, pos, rot)


## Colisão simples (caixa) sem desenho.
static func bloqueio(parent: Node3D, centro: Vector3, tam: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Game.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = tam
	cs.shape = bs
	cs.position = centro
	body.add_child(cs)
	parent.add_child(body)


# ================================================================ escritório

## Arquivo de aço de 4 gavetas (uma entreaberta).
static func arquivo(parent: Node3D, pos: Vector3, yaw: float, aberta: int = -1) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.68, 0), Vector3(0.5, 1.36, 0.62), 0.035, mat("aco"))
	for k in 4:
		var y := 0.12 + k * 0.32
		var fora := 0.18 if k == aberta else 0.0
		tampo(p, Vector3(0, y + 0.14, 0.315 + fora * 0.5), Vector3(0.44, 0.28, 0.02 + fora), 0.01, mat("aco_claro"))
		peca(p, Vector3(-0.08, y + 0.2, 0.33 + fora), Vector3(0.08, y + 0.23, 0.36 + fora), mat("inox"))
		if k == aberta:
			# Pastas aparecendo.
			for j in 5:
				peca(p, Vector3(-0.18 + j * 0.075, y + 0.2, 0.2), Vector3(-0.13 + j * 0.075, y + 0.36, 0.48), mat("papelao"))


## Caixa de papelão (tampa com aba).
static func caixa_papel(parent: Node3D, pos: Vector3, yaw: float, s: float = 1.0) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.15 * s, 0), Vector3(0.45, 0.3, 0.35) * s, 0.01, mat("papelao"), s > 0.9)
	peca(p, Vector3(-0.235, 0.29, -0.185) * s, Vector3(0.235, 0.33, 0.185) * s, mat("papelao"))


## Pilha de pastas e papéis sobre um tampo (altura y).
static func papeis(parent: Node3D, pos: Vector3, n: int = 3) -> void:
	for k in n:
		var g := Look.piece(parent, Look.box(Vector3(0.32, 0.04, 0.24)), mat("papelao") if k % 2 == 0 else mat("tecido_branco"), pos + Vector3(0, 0.02 + k * 0.045, 0), Vector3(0, k * 17.0, 0))
		g.position.x += 0.02 * (k % 2)


## Escrivaninha de madeira com gaveteiro e cadeira.
static func escrivaninha(parent: Node3D, pos: Vector3, yaw: float, com_cadeira: bool = true) -> void:
	var p := pivo(parent, pos, yaw)
	tampo(p, Vector3(0, 0.75, 0), Vector3(1.3, 0.05, 0.65), 0.02, mat("madeira"), true)
	chanf(p, Vector3(0.43, 0.365, 0), Vector3(0.42, 0.73, 0.6), 0.02, mat("madeira_escura"))
	for k in 3:
		peca(p, Vector3(0.28, 0.12 + k * 0.22, 0.3), Vector3(0.58, 0.14 + k * 0.22, 0.31), mat("inox"))
	for sx: float in [-0.6]:
		for sz: float in [-0.27, 0.27]:
			peca(p, Vector3(sx - 0.025, 0, sz - 0.025), Vector3(sx + 0.025, 0.73, sz + 0.025), mat("madeira_escura"))
	papeis(p, Vector3(-0.25, 0.775, -0.05), 2)
	# Luminária de braço.
	cil(p, Vector3(-0.45, 0.79, -0.2), 0.08, 0.03, mat("escuro"))
	var braco := Look.piece(p, Look.box(Vector3(0.025, 0.4, 0.025)), mat("escuro"), Vector3(-0.45, 0.98, -0.12), Vector3(25, 0, 0))
	braco.name = "Braco"
	Look.piece(p, Look.cylinder(0.04, 0.09, 0.12, 10), mat("escuro"), Vector3(-0.45, 1.15, -0.02), Vector3(60, 0, 0))
	if com_cadeira:
		cadeira(p, Vector3(-0.15, 0, 0.6), 180.0 + 12.0)


## Cadeira escolar de madeira com pés de aço.
static func cadeira(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	tampo(p, Vector3(0, 0.45, 0), Vector3(0.42, 0.035, 0.4), 0.012, mat("madeira_clara"))
	for sx: float in [-0.18, 0.18]:
		for sz: float in [-0.17, 0.17]:
			peca(p, Vector3(sx - 0.015, 0, sz - 0.015), Vector3(sx + 0.015, 0.44, sz + 0.015), mat("aco"))
		peca(p, Vector3(sx - 0.015, 0.45, -0.19), Vector3(sx + 0.015, 0.85, -0.16), mat("aco"))
	var enc := Look.piece(p, Look.box(Vector3(0.4, 0.2, 0.025)), mat("madeira_clara"), Vector3(0, 0.75, -0.18), Vector3(-8, 0, 0))
	enc.name = "Encosto"


## Mesa de tampo chanfrado com cavaletes inclinados nas pontas.
static func mesa(parent: Node3D, pos: Vector3, yaw: float, comp: float, prof: float, h: float = 0.76, m: Material = null) -> void:
	var p := pivo(parent, pos, yaw)
	if m == null:
		m = mat("madeira")
	tampo(p, Vector3(0, h - 0.025, 0), Vector3(comp, 0.05, prof), 0.018, m, true)
	for sx: float in [-comp * 0.5 + 0.25, comp * 0.5 - 0.25]:
		lateral(p, [Vector2(-prof * 0.42, 0), Vector2(prof * 0.42, 0), Vector2(prof * 0.3, h - 0.05), Vector2(-prof * 0.3, h - 0.05)], sx - 0.03, sx + 0.03, mat("madeira_escura"))
	peca(p, Vector3(-comp * 0.5 + 0.25, 0.25, -0.03), Vector3(comp * 0.5 - 0.25, 0.31, 0.03), mat("madeira_escura"))


## Banco comprido (refeitório, vestiário).
static func banco(parent: Node3D, pos: Vector3, yaw: float, comp: float, m: Material = null) -> void:
	var p := pivo(parent, pos, yaw)
	if m == null:
		m = mat("madeira")
	tampo(p, Vector3(0, 0.44, 0), Vector3(comp, 0.05, 0.34), 0.015, m, true)
	for sx: float in [-comp * 0.5 + 0.2, comp * 0.5 - 0.2]:
		lateral(p, [Vector2(-0.14, 0), Vector2(0.14, 0), Vector2(0.06, 0.42), Vector2(-0.06, 0.42)], sx - 0.025, sx + 0.025, mat("aco"))


## Tapete fino com borda chanfrada.
static func tapete(parent: Node3D, pos: Vector3, yaw: float, tam: Vector2, m: Material = null) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.008, 0), Vector3(tam.x, 0.016, tam.y), 0.12, m if m != null else mat("tapete"), false)


## Mala ou baú velho no pé da cama.
static func bau(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.22, 0), Vector3(0.8, 0.44, 0.45), 0.04, mat("madeira_escura"))
	lateral(p, [Vector2(-0.225, 0.44), Vector2(0.225, 0.44), Vector2(0.17, 0.52), Vector2(-0.17, 0.52)], -0.4, 0.4, mat("madeira_escura"))
	for sx: float in [-0.3, 0.3]:
		peca(p, Vector3(sx - 0.03, 0.0, -0.23), Vector3(sx + 0.03, 0.53, 0.23), mat("aco"))


# ================================================================ banheiro

## Lavatório: coluna, cuba e espelho na parede (a parede fica atrás, -z).
static func pia(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	Look.piece(p, Look.cylinder(0.1, 0.14, 0.78, 10), mat("loica"), Vector3(0, 0.39, -0.05))
	tampo(p, Vector3(0, 0.82, 0), Vector3(0.6, 0.12, 0.45), 0.04, mat("loica"), true)
	chanf(p, Vector3(0, 0.875, 0.01), Vector3(0.42, 0.02, 0.3), 0.08, mat("escuro"), false)
	peca(p, Vector3(-0.02, 0.88, -0.2), Vector3(0.02, 1.02, -0.17), mat("inox"))
	peca(p, Vector3(-0.02, 0.99, -0.2), Vector3(0.02, 1.02, -0.08), mat("inox"))
	# Espelho com moldura chanfrada (um canto rachado: vidro escuro).
	chanf(p, Vector3(0, 1.55, -0.21), Vector3(0.62, 0.8, 0.03), 0.05, mat("inox"), false)
	peca(p, Vector3(-0.27, 1.19, -0.195), Vector3(0.27, 1.91, -0.185), mat("espelho"))


## Cabine de vaso: duas divisórias e porta entreaberta, vaso dentro.
## Frente da cabine em +z; largura 0,9, fundo 1,4.
static func cabine(parent: Node3D, pos: Vector3, yaw: float, lado_esq: bool = true) -> void:
	var p := pivo(parent, pos, yaw)
	var div := mat("aco_claro")
	for sx in ([-0.45, 0.45] if lado_esq else [0.45]):
		peca(p, Vector3(sx - 0.02, 0.15, -1.4), Vector3(sx + 0.02, 1.95, 0.0), div)
		bloqueio(p, Vector3(sx, 1.0, -0.7), Vector3(0.04, 2.0, 1.4))
	# Porta (aberta 60° para dentro) e pé de apoio.
	var porta := Look.piece(p, Look.box(Vector3(0.62, 1.7, 0.03)), div, Vector3(-0.17, 1.05, -0.27), Vector3(0, -60, 0))
	porta.name = "PortaCabine"
	peca(p, Vector3(0.36, 0.15, -0.02), Vector3(0.43, 1.95, 0.02), div)
	# Vaso.
	Look.piece(p, Look.cylinder(0.17, 0.13, 0.4, 10), mat("loica"), Vector3(0, 0.2, -1.05))
	tampo(p, Vector3(0, 0.42, -1.05), Vector3(0.36, 0.04, 0.42), 0.02, mat("loica"))
	chanf(p, Vector3(0, 0.7, -1.32), Vector3(0.4, 0.4, 0.16), 0.04, mat("loica"), false)


# ================================================================ cozinha

## Balcão de cozinha (comprimento em x local), com portas e tampo de inox.
static func balcao(parent: Node3D, pos: Vector3, yaw: float, comp: float, pia_no_meio: bool = false) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.43, -0.02), Vector3(comp, 0.86, 0.56), 0.02, mat("madeira_clara"))
	peca(p, Vector3(-comp * 0.5, 0.0, 0.2), Vector3(comp * 0.5, 0.1, 0.27), mat("escuro"))
	tampo(p, Vector3(0, 0.89, 0), Vector3(comp + 0.04, 0.06, 0.64), 0.025, mat("inox"))
	var n := int(comp / 0.6)
	for k in n:
		var x := -comp * 0.5 + (k + 0.5) * comp / n
		peca(p, Vector3(x - 0.005, 0.12, 0.26), Vector3(x + 0.005, 0.84, 0.275), mat("escuro"))
		peca(p, Vector3(x + 0.08, 0.7, 0.265), Vector3(x + 0.2, 0.72, 0.29), mat("inox"))
	if pia_no_meio:
		chanf(p, Vector3(0, 0.915, 0.02), Vector3(0.7, 0.02, 0.42), 0.06, mat("escuro"), false)
		peca(p, Vector3(-0.02, 0.92, -0.28), Vector3(0.02, 1.2, -0.24), mat("inox"))
		peca(p, Vector3(-0.02, 1.17, -0.28), Vector3(0.02, 1.2, -0.08), mat("inox"))


## Fogão industrial de 6 bocas com coifa inclinada em cima (parede atrás, -z).
static func fogao(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.44, 0), Vector3(1.3, 0.88, 0.7), 0.03, mat("inox"))
	peca(p, Vector3(-0.6, 0.88, -0.33), Vector3(0.6, 0.9, 0.33), mat("escuro"))
	for i in 3:
		for j in 2:
			cil(p, Vector3(-0.4 + i * 0.4, 0.915, -0.15 + j * 0.3), 0.12, 0.03, mat("escuro"), 8)
			cil(p, Vector3(-0.4 + i * 0.4, 0.935, -0.15 + j * 0.3), 0.05, 0.02, mat("aco"), 8)
	peca(p, Vector3(-0.55, 0.15, 0.35), Vector3(0.55, 0.65, 0.36), mat("escuro"))
	peca(p, Vector3(-0.45, 0.68, 0.35), Vector3(0.45, 0.71, 0.4), mat("inox"))
	for i in 6:
		cil(p, Vector3(-0.5 + i * 0.2, 0.79, 0.36), 0.025, 0.04, mat("escuro"), 8, Vector3(90, 0, 0))
	# Coifa: tronco de pirâmide em perfil (frente inclinada) + duto.
	lateral(p, [Vector2(-0.36, 1.65), Vector2(0.4, 1.65), Vector2(0.4, 1.75), Vector2(0.05, 2.25), Vector2(-0.36, 2.25)], -0.7, 0.7, mat("inox"))
	peca(p, Vector3(-0.2, 2.25, -0.36), Vector3(0.2, 3.5, -0.06), mat("inox"))
	# Panela.
	cil(p, Vector3(0.4, 1.0, 0.15), 0.13, 0.16, mat("aco"), 12)


## Geladeira antiga, de quinas arredondadas (chanfro largo) e puxador.
static func geladeira(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.92, 0), Vector3(0.78, 1.84, 0.72), 0.09, mat("loica"))
	lateral(p, [Vector2(-0.36, 1.84), Vector2(0.36, 1.84), Vector2(0.3, 1.9), Vector2(-0.3, 1.9)], -0.32, 0.32, mat("loica"))
	peca(p, Vector3(-0.36, 1.25, 0.36), Vector3(0.36, 1.27, 0.37), mat("aco"))
	peca(p, Vector3(0.27, 0.6, 0.36), Vector3(0.31, 1.15, 0.42), mat("inox"))
	peca(p, Vector3(0.27, 1.35, 0.36), Vector3(0.31, 1.7, 0.42), mat("inox"))


## Balcão de servir com bandejas e o rail de bandejas.
static func balcao_servir(parent: Node3D, pos: Vector3, yaw: float, comp: float) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.45, 0), Vector3(comp, 0.9, 0.7), 0.04, mat("inox"))
	tampo(p, Vector3(0, 0.92, 0.42), Vector3(comp, 0.04, 0.3), 0.015, mat("inox"))
	for k in int(comp / 0.7):
		var x := -comp * 0.5 + 0.4 + k * 0.7
		chanf(p, Vector3(x, 0.92, -0.05), Vector3(0.55, 0.05, 0.45), 0.05, mat("escuro"), false)
	for k in 4:
		Look.piece(p, Look.box(Vector3(0.42, 0.02, 0.3)), mat("laranja"), Vector3(-comp * 0.5 + 0.35, 0.95 + k * 0.022, 0.42), Vector3(0, k * 4.0, 0))
	# Proteção de vidro inclinada.
	lateral(p, [Vector2(-0.05, 1.25), Vector2(0.0, 1.25), Vector2(0.25, 1.45), Vector2(0.2, 1.45)], -comp * 0.5, comp * 0.5, mat("vidro"))
	for x: float in [-comp * 0.5 + 0.03, comp * 0.5 - 0.03]:
		peca(p, Vector3(x - 0.015, 0.9, -0.03), Vector3(x + 0.015, 1.3, 0.0), mat("inox"))


# ================================================================ vestiário e depósito

## Fileira de armários (lockers) com respiros, um aberto e um amassado.
static func armarios(parent: Node3D, pos: Vector3, yaw: float, n: int, aberto: int = 1) -> void:
	var p := pivo(parent, pos, yaw)
	var w := 0.42
	var comp := w * n
	chanf(p, Vector3(0, 0.98, 0), Vector3(comp, 1.96, 0.5), 0.02, mat("aco"))
	lateral(p, [Vector2(-0.25, 1.96), Vector2(0.25, 1.96), Vector2(0.15, 2.04), Vector2(-0.25, 2.04)], -comp * 0.5, comp * 0.5, mat("aco"))
	peca(p, Vector3(-comp * 0.5, 0.0, 0.2), Vector3(comp * 0.5, 0.1, 0.26), mat("escuro"))
	for k in n:
		var x0 := -comp * 0.5 + k * w
		if k == aberto:
			peca(p, Vector3(x0 + 0.02, 0.12, 0.17), Vector3(x0 + w - 0.02, 1.9, 0.25), mat("escuro"))
			var d := Look.piece(p, Look.box(Vector3(w - 0.04, 1.76, 0.02)), mat("aco_claro"), Vector3(x0 + w + 0.12, 1.0, 0.42), Vector3(0, -70, 0))
			d.name = "PortaArmario"
			# Toalha pendurada.
			peca(p, Vector3(x0 + 0.08, 1.2, 0.15), Vector3(x0 + w - 0.08, 1.7, 0.2), mat("tecido_azul"))
			continue
		peca(p, Vector3(x0 + 0.015, 0.12, 0.25), Vector3(x0 + w - 0.015, 1.9, 0.262), mat("aco_claro"))
		for v in 3:
			peca(p, Vector3(x0 + 0.1, 1.62 + v * 0.06, 0.262), Vector3(x0 + w - 0.1, 1.64 + v * 0.06, 0.27), mat("escuro"))
		peca(p, Vector3(x0 + w - 0.1, 0.95, 0.262), Vector3(x0 + w - 0.07, 1.1, 0.29), mat("inox"))


## Estante de aço com caixas e tambores.
static func estante(parent: Node3D, pos: Vector3, yaw: float, comp: float, seed: int = 0) -> void:
	var p := pivo(parent, pos, yaw)
	var prof := 0.6
	var h := 2.2
	bloqueio(p, Vector3(0, h * 0.5, 0), Vector3(comp, h, prof))
	for sx: float in [-comp * 0.5, comp * 0.5]:
		for sz: float in [-prof * 0.5, prof * 0.5]:
			peca(p, Vector3(sx - 0.03, 0, sz - 0.03), Vector3(sx + 0.03, h, sz + 0.03), mat("aco"))
	for n in 4:
		var y := 0.12 + n * 0.68
		tampo(p, Vector3(0, y, 0), Vector3(comp, 0.04, prof), 0.01, mat("aco_claro"))
		if n == 3:
			break
		var x := -comp * 0.5 + 0.1
		var j := 0
		while x < comp * 0.5 - 0.4:
			var t := (seed + n * 3 + j) % 4
			if t == 3:
				x += 0.35
				j += 1
				continue
			var s := 0.8 + 0.25 * float((seed + j + n) % 3)
			caixa_papel(p, Vector3(x + 0.22 * s, y + 0.02, 0), 90.0 * float(t % 2) + 4.0 * j, s * 0.95)
			x += 0.5 * s + 0.08
			j += 1


## Tambor de metal (200 L).
static func tambor(parent: Node3D, pos: Vector3, m: Material = null) -> void:
	var p := pivo(parent, pos, 0.0)
	var body := StaticBody3D.new()
	body.collision_layer = Game.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := CylinderShape3D.new()
	sh.radius = 0.3
	sh.height = 0.9
	cs.shape = sh
	cs.position.y = 0.45
	body.add_child(cs)
	p.add_child(body)
	cil(p, Vector3(0, 0.45, 0), 0.29, 0.9, m if m != null else mat("laranja"), 14)
	for y: float in [0.3, 0.6]:
		cil(p, Vector3(0, y, 0), 0.305, 0.04, mat("aco"), 14)


# ================================================================ oficina

## Bancada de oficina: tampo grosso, morsa, painel de ferramentas na parede.
static func bancada_oficina(parent: Node3D, pos: Vector3, yaw: float, comp: float) -> void:
	var p := pivo(parent, pos, yaw)
	tampo(p, Vector3(0, 0.9, 0), Vector3(comp, 0.08, 0.75), 0.03, mat("madeira_escura"), true)
	for sx: float in [-comp * 0.5 + 0.08, comp * 0.5 - 0.08]:
		for sz: float in [-0.3, 0.3]:
			peca(p, Vector3(sx - 0.04, 0, sz - 0.04), Vector3(sx + 0.04, 0.86, sz + 0.04), mat("aco"))
	tampo(p, Vector3(0, 0.25, 0), Vector3(comp - 0.2, 0.03, 0.6), 0.01, mat("aco_claro"))
	# Morsa.
	chanf(p, Vector3(comp * 0.5 - 0.35, 1.02, 0.25), Vector3(0.22, 0.16, 0.18), 0.03, mat("azul_mesa"), false)
	peca(p, Vector3(comp * 0.5 - 0.37, 1.04, 0.34), Vector3(comp * 0.5 - 0.33, 1.06, 0.5), mat("inox"))
	# Painel perfurado com ferramentas (silhuetas) e caixa de ferramentas.
	peca(p, Vector3(-comp * 0.5 + 0.1, 1.1, -0.38), Vector3(comp * 0.5 - 0.1, 2.1, -0.36), mat("papelao"))
	for k in int((comp - 0.4) / 0.25):
		var x := -comp * 0.5 + 0.3 + k * 0.25
		var alt := 0.25 + 0.15 * float(k % 3)
		peca(p, Vector3(x - 0.02, 1.9 - alt, -0.36), Vector3(x + 0.02, 1.9, -0.33), mat("escuro") if k % 2 == 0 else mat("laranja"))
	chanf(p, Vector3(-comp * 0.5 + 0.5, 1.07, -0.05), Vector3(0.55, 0.26, 0.3), 0.04, mat("laranja"), false)


## Pilha de pneus.
static func pneus(parent: Node3D, pos: Vector3, n: int = 3) -> void:
	var p := pivo(parent, pos, 0.0)
	bloqueio(p, Vector3(0, n * 0.11, 0), Vector3(0.7, n * 0.22, 0.7))
	for k in n:
		var t := TorusMesh.new()
		t.inner_radius = 0.17
		t.outer_radius = 0.34
		t.rings = 14
		t.ring_segments = 8
		var mi := Look.piece(p, t, mat("borracha"), Vector3(0.03 * (k % 2), 0.1 + k * 0.2, 0), Vector3(0, k * 25.0, 0))
		mi.scale = Vector3(1, 1.3, 1)


## Moto coberta com lona (só a silhueta).
static func moto_lona(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	bloqueio(p, Vector3(0, 0.55, 0), Vector3(0.6, 1.1, 2.0))
	lateral(p, [Vector2(-1.0, 0.15), Vector2(1.0, 0.15), Vector2(0.95, 0.75), Vector2(0.55, 1.1), Vector2(-0.4, 1.0), Vector2(-0.95, 0.7)], -0.32, 0.32, mat("lona"))
	for z: float in [-0.7, 0.75]:
		cil(p, Vector3(0, 0.3, z), 0.3, 0.12, mat("borracha"), 14, Vector3(0, 0, 90))


# ================================================================ lazer

## Mesa de pingue-pongue com rede.
static func pingue_pongue(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	tampo(p, Vector3(0, 0.74, 0), Vector3(2.74, 0.04, 1.52), 0.015, mat("azul_mesa"), true)
	peca(p, Vector3(-1.37, 0.761, -0.01), Vector3(1.37, 0.762, 0.01), mat("tecido_branco"))
	peca(p, Vector3(-0.005, 0.76, -0.8), Vector3(0.005, 0.92, 0.8), mat("tecido_branco"))
	for sx: float in [-1.0, 1.0]:
		lateral(p, [Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(0.1, 0.72), Vector2(-0.1, 0.72)], sx - 0.03, sx + 0.03, mat("aco"))


## Fliperama: gabinete com o painel e a tela inclinados.
static func fliperama(parent: Node3D, pos: Vector3, yaw: float, i: int = 0) -> void:
	var p := pivo(parent, pos, yaw)
	var cor := mat("tecido_vermelho") if i % 2 == 0 else mat("azul_mesa")
	lateral(p, [Vector2(-0.35, 0), Vector2(0.3, 0), Vector2(0.3, 0.95), Vector2(0.4, 1.0), Vector2(0.15, 1.75), Vector2(-0.35, 1.85)], -0.32, 0.32, cor, true)
	lateral(p, [Vector2(-0.35, 1.85), Vector2(0.15, 1.75), Vector2(0.25, 1.95), Vector2(-0.35, 1.95)], -0.33, 0.33, mat("escuro"))
	# Tela (inclinada) e botões no painel.
	lateral(p, [Vector2(0.17, 1.15), Vector2(0.33, 1.12), Vector2(0.15, 1.68), Vector2(0.0, 1.7)], -0.24, 0.24, mat("tela"))
	for k in 4:
		cil(p, Vector3(-0.15 + k * 0.1, 1.0, 0.33), 0.025, 0.03, mat("lanterna") if k % 2 == 0 else mat("farol"), 8)


## Sofá de canto com almofadas (tecido).
static func sofa(parent: Node3D, pos: Vector3, yaw: float, comp: float) -> void:
	var p := pivo(parent, pos, yaw)
	var m := mat("tecido_vermelho")
	chanf(p, Vector3(0, 0.22, 0), Vector3(comp, 0.44, 0.9), 0.05, m)
	lateral(p, [Vector2(-0.45, 0.4), Vector2(-0.2, 0.4), Vector2(-0.25, 0.95), Vector2(-0.45, 0.9)], -comp * 0.5, comp * 0.5, m)
	for sx: float in [-comp * 0.5 + 0.1, comp * 0.5 - 0.1]:
		tampo(p, Vector3(sx, 0.55, 0), Vector3(0.2, 0.22, 0.9), 0.06, m)
	var n := int(comp / 0.7)
	for k in n:
		var x := -comp * 0.5 + 0.2 + (k + 0.5) * (comp - 0.4) / n
		tampo(p, Vector3(x, 0.48, 0.07), Vector3((comp - 0.4) / n - 0.03, 0.1, 0.62), 0.04, m)


## Rack com TV de tubo e mesa de centro.
static func rack_tv(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var p := pivo(parent, pos, yaw)
	chanf(p, Vector3(0, 0.3, 0), Vector3(1.6, 0.6, 0.45), 0.03, mat("madeira_escura"))
	lateral(p, [Vector2(-0.25, 0.6), Vector2(0.2, 0.6), Vector2(0.15, 1.15), Vector2(-0.15, 1.12)], -0.4, 0.4, mat("escuro"))
	lateral(p, [Vector2(0.18, 0.66), Vector2(0.21, 0.66), Vector2(0.16, 1.1), Vector2(0.13, 1.1)], -0.32, 0.32, mat("tela"))
	var frente := Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw)))
	tapete(parent, pos + frente * 1.6, yaw, Vector2(2.4, 1.6))
	var c := pos + frente * 1.5
	var q := pivo(parent, c, yaw)
	tampo(q, Vector3(0, 0.4, 0), Vector3(1.0, 0.04, 0.55), 0.015, mat("madeira"), true)
	for sx: float in [-0.42, 0.42]:
		lateral(q, [Vector2(-0.22, 0), Vector2(0.22, 0), Vector2(0.18, 0.38), Vector2(-0.18, 0.38)], sx - 0.02, sx + 0.02, mat("aco"))


## Livros numa prateleira: fileira em x local de x0 a x1, lombada para +z.
static func livros(parent: Node3D, y: float, z: float, x0: float, x1: float, seed: int) -> void:
	var cores := ["tecido_vermelho", "tecido_azul", "verde_mesa", "papelao", "madeira_escura"]
	var x := x0
	var k := seed
	while x < x1 - 0.05:
		k += 1
		var w := 0.03 + 0.02 * float(k % 3)
		var h := 0.2 + 0.035 * float((k * 7) % 4)
		if k % 11 == 0:
			x += 0.12
			continue
		var lean := 12.0 if k % 13 == 0 else 0.0
		Look.piece(parent, Look.box(Vector3(w, h, 0.18)), mat(cores[(k * 3) % cores.size()]), Vector3(x + w * 0.5, y + h * 0.5, z), Vector3(0, 0, lean))
		x += w + 0.004


# ================================================================ furgão

## Furgão da equipe, frente para +z local. estilo "a": o velho da escola
## (branco gasto com ferrugem e faixa azul); "b": reformado pela equipe
## (grafite com faixa laranja, rack no teto, para-choque de impulsão).
static func furgao(parent: Node3D, pos: Vector3, yaw: float, estilo: String = "a") -> Node3D:
	var p := pivo(parent, pos, yaw)
	p.name = "Furgao"
	var lata := mat("lata_a") if estilo == "a" else mat("lata_b")
	var faixa := mat("faixa_a") if estilo == "a" else mat("laranja")
	var w := 1.0
	# Colisão: corpo inteiro.
	bloqueio(p, Vector3(0, 1.3, 0), Vector3(2.05, 1.9, 5.3))
	# Corpo de baixo (capô curto chanfrado) e cabine com para-brisa inclinado.
	lateral(p, [Vector2(-2.6, 0.42), Vector2(2.45, 0.42), Vector2(2.66, 0.6), Vector2(2.66, 1.02), Vector2(2.42, 1.24), Vector2(-2.6, 1.24)], -w, w, lata)
	lateral(p, [Vector2(-2.6, 1.24), Vector2(1.95, 1.24), Vector2(1.12, 2.24), Vector2(0.92, 2.36), Vector2(-2.48, 2.36), Vector2(-2.6, 2.24)], -w + 0.04, w - 0.04, lata)
	# Saia escura e caixas de roda (disco escuro atrás do pneu faz o arco).
	lateral(p, [Vector2(-2.55, 0.3), Vector2(2.45, 0.3), Vector2(2.45, 0.43), Vector2(-2.55, 0.43)], -w + 0.08, w - 0.08, mat("escuro"))
	for z: float in [1.72, -1.68]:
		for sx: float in [-1.0, 1.0]:
			cil(p, Vector3(sx * (w + 0.003), 0.4, z), 0.47, 0.02, mat("escuro"), 16, Vector3(0, 0, 90))
			cil(p, Vector3(sx * 0.88, 0.38, z), 0.38, 0.27, mat("borracha"), 16, Vector3(0, 0, 90))
			cil(p, Vector3(sx * 1.02, 0.38, z), 0.2, 0.02, mat("inox") if estilo == "a" else mat("escuro"), 8, Vector3(0, 0, 90))
			cil(p, Vector3(sx * 1.035, 0.38, z), 0.06, 0.02, mat("aco"), 6, Vector3(0, 0, 90))
	# Para-brisa (paralelo à rampa da cabine) e janelas laterais.
	var a := Vector2(1.92, 1.3)
	var b := Vector2(1.13, 2.2)
	var d := (b - a).normalized()
	var n := Vector2(d.y, -d.x)
	if n.x < 0.0:
		n = -n
	lateral(p, [a + n * 0.004, b + n * 0.004, b + n * 0.02, a + n * 0.02], -w + 0.12, w - 0.12, mat("vidro"))
	for sx: float in [-1.0, 1.0]:
		var x0 := sx * (w - 0.035)
		var x1 := sx * (w - 0.02)
		lateral(p, [Vector2(0.35, 1.42), Vector2(1.72, 1.42), Vector2(1.12, 2.12), Vector2(0.35, 2.12)], minf(x0, x1), maxf(x0, x1), mat("vidro"))
		if estilo == "a":
			lateral(p, [Vector2(-2.3, 1.5), Vector2(-0.1, 1.5), Vector2(-0.1, 2.1), Vector2(-2.3, 2.1)], minf(x0, x1), maxf(x0, x1), mat("vidro"))
		# Faixa lateral e frisos das portas.
		var f0 := sx * (w + 0.002)
		var f1 := sx * (w + 0.012)
		lateral(p, [Vector2(-2.58, 0.92), Vector2(2.5, 0.92), Vector2(2.5, 1.06), Vector2(-2.58, 1.06)], minf(f0, f1), maxf(f0, f1), faixa)
		for z: float in [0.3, -0.05]:
			peca(p, Vector3(minf(f0, f1), 0.45, z - 0.006), Vector3(maxf(f0, f1), 2.1 if z > 0 else 2.2, z + 0.006), mat("escuro"))
		peca(p, Vector3(minf(f0, f1) - sx * 0.01, 1.3, 0.05), Vector3(maxf(f0, f1) + sx * 0.02, 1.34, 0.22), mat("aco"))
		# Retrovisor.
		chanf(p, Vector3(sx * 1.13, 1.62, 1.6), Vector3(0.08, 0.24, 0.16), 0.03, mat("escuro"), false)
		peca(p, Vector3(minf(sx * 1.0, sx * 1.1), 1.55, 1.62), Vector3(maxf(sx * 1.0, sx * 1.1), 1.58, 1.66), mat("escuro"))
	# Frente: grade, faróis, para-choque. Trás: lanternas, portas, estepe.
	chanf(p, Vector3(0, 0.82, 2.665), Vector3(1.1, 0.3, 0.02), 0.04, mat("escuro"), false)
	for k in 4:
		peca(p, Vector3(-0.5, 0.72 + k * 0.06, 2.67), Vector3(0.5, 0.735 + k * 0.06, 2.68), mat("aco"))
	for sx: float in [-0.76, 0.76]:
		chanf(p, Vector3(sx, 0.86, 2.665), Vector3(0.3, 0.2, 0.02), 0.05, mat("farol"), false)
		peca(p, Vector3(sx * 1.25 - 0.04, 1.6, -2.61), Vector3(sx * 1.25 + 0.04, 2.0, -2.6), mat("lanterna"))
		peca(p, Vector3(sx * 1.2 - 0.07, 0.85, -2.61), Vector3(sx * 1.2 + 0.07, 1.15, -2.6), mat("lanterna"))
	tampo(p, Vector3(0, 0.5, 2.72), Vector3(2.0, 0.2, 0.16), 0.05, mat("escuro"))
	tampo(p, Vector3(0, 0.5, -2.66), Vector3(2.0, 0.2, 0.14), 0.05, mat("escuro"))
	peca(p, Vector3(-0.006, 0.55, -2.615), Vector3(0.006, 2.2, -2.6), mat("escuro"))
	peca(p, Vector3(-0.2, 1.3, -2.63), Vector3(-0.05, 1.34, -2.6), mat("aco"))
	if estilo == "a":
		lateral(p, [Vector2(-2.6, 1.55), Vector2(-2.6, 2.1), Vector2(-2.605, 2.1), Vector2(-2.605, 1.55)], -0.85, -0.1, mat("vidro"))
		lateral(p, [Vector2(-2.6, 1.55), Vector2(-2.6, 2.1), Vector2(-2.605, 2.1), Vector2(-2.605, 1.55)], 0.1, 0.85, mat("vidro"))
		# Emblema redondo da escola na porta e estepe atrás.
		for sx: float in [-1.0, 1.0]:
			cil(p, Vector3(sx * (w + 0.012), 1.55, -1.2), 0.32, 0.01, mat("faixa_a"), 16, Vector3(0, 0, 90))
			cil(p, Vector3(sx * (w + 0.016), 1.55, -1.2), 0.22, 0.01, lata, 16, Vector3(0, 0, 90))
		cil(p, Vector3(0.55, 1.15, -2.75), 0.33, 0.2, mat("borracha"), 14, Vector3(90, 0, 0))
	else:
		# Rack no teto com caixas, barra de luz, para-choque de impulsão e
		# grade nas janelas de trás (chapas).
		for z: float in [-2.2, -0.9, 0.4]:
			peca(p, Vector3(-0.9, 2.36, z - 0.03), Vector3(0.9, 2.46, z + 0.03), mat("escuro"))
		for sx: float in [-0.88, 0.88]:
			peca(p, Vector3(sx - 0.03, 2.46, -2.3), Vector3(sx + 0.03, 2.5, 0.5), mat("escuro"))
		chanf(p, Vector3(-0.3, 2.62, -1.4), Vector3(0.9, 0.3, 0.6), 0.05, mat("lona"), false)
		chanf(p, Vector3(0.45, 2.58, -0.4), Vector3(0.5, 0.22, 0.5), 0.04, mat("laranja"), false)
		chanf(p, Vector3(0, 2.44, 0.75), Vector3(1.4, 0.08, 0.14), 0.03, mat("escuro"), false)
		for k in 5:
			peca(p, Vector3(-0.6 + k * 0.3 - 0.08, 2.42, 0.825), Vector3(-0.6 + k * 0.3 + 0.08, 2.47, 0.83), mat("farol"))
		for sx: float in [-0.55, 0.55]:
			peca(p, Vector3(sx - 0.04, 0.4, 2.8), Vector3(sx + 0.04, 1.15, 2.86), mat("escuro"))
		peca(p, Vector3(-0.6, 1.05, 2.8), Vector3(0.6, 1.11, 2.86), mat("escuro"))
		peca(p, Vector3(-0.6, 0.7, 2.8), Vector3(0.6, 0.76, 2.86), mat("escuro"))
		for sx: float in [-1.0, 1.0]:
			var g0 := sx * (w + 0.002)
			var g1 := sx * (w + 0.01)
			lateral(p, [Vector2(-2.3, 1.5), Vector2(-0.1, 1.5), Vector2(-0.1, 2.1), Vector2(-2.3, 2.1)], minf(g0, g1), maxf(g0, g1), mat("escuro"))
			for k in 6:
				var z := -2.2 + k * 0.38
				peca(p, Vector3(minf(g0, g1) + sx * 0.008, 1.52, z), Vector3(maxf(g0, g1) + sx * 0.008, 2.08, z + 0.04), mat("aco"))
	return p
