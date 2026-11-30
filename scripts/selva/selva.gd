class_name Selva
extends PostoVigia
## Fase 2, "Selva do Igarapé": resgate da Mistral, presa numa caixa de ferro
## num acampamento do Protocolo no meio da mata (prancha selva-mistral-v1,
## aprovada com a fase 1,5x maior). Herda da fase 1 só o miúdo (baús,
## inimigos, avisos, zonas de câmera); o chão é um terreno de verdade.
##
## Planta em anel (x = leste, z = sul, metros):
##   1 Pouso -> 2 Igarapé -> 3 Ruínas -> 4 Ravina -> 5 Acampamento
##   -> 6 Caixa de ferro -> 7 Cipós -> 8 Saída (píer, ao norte do pouso).
## Troncos que só o Feixe corta (Q): T1 saída do pouso, T2 gruta secreta,
## T3 barricada do acampamento, T4 árvore morta que vira ponte na ravina.
## A Mistral sai da caixa quando o Feixe corta o cadeado; a rajada (E) dela
## abre a cortina de cipós da alcova.

signal mistral_rescued

const X0 := -15
const Z0 := -75
const W := 285
const D := 190
## Fundo dos vãos (ravina, igarapé, lagoa, rio).
const FUNDO := -7.0
const AGUA_Y := -0.45
const WAVE_TIME := 60.0

var mistral_box_position := Vector3(100, 0.45, -38)
var mistral_box_yaw := -PI * 0.5

var lote := SelvaKit.Lote.new()
## Áreas andáveis: [nome, centro, raios, giro]. Trilhas: [pontos, meia largura].
var _blobs: Array = []
var _trilhas: Array = []
## Caminho principal (cor de terra no chão).
var _caminho: Array = []
var _walk := PackedByteArray()
var _dist := PackedFloat32Array()
var _alt := PackedFloat32Array()
## Alturas do desenho (iguais às da colisão, menos nas margens da água).
var _vis := PackedFloat32Array()
var _noise := FastNoiseLite.new()
## Lugares onde não nasce planta (x, z, raio).
var _reservado: Array = []
var _caixa: CaixaFerro
var _ponte: Cortavel
var _ravina_meio := Rect2(166, 13, 4, 6)
var _ravina_bloqueio: StaticBody3D
var _wave_t: float = -1.0
var _wave_done: bool = false
var _eventos: Array[Dictionary] = []
var _emboscadas: Array[Dictionary] = []
var _resgatada: bool = false
var _mistral: Hero
## Inimigos da selva: modelos da opção C (data/selva_*.tres). Sem eles,
## usa os da fase 1.
var _sold: EnemyStats = _stats_c("selva_soldado", SOLDIER)
var _esc: EnemyStats = _stats_c("selva_soldado_escudo", SHIELD_SOLDIER)
var _drone: EnemyStats = _stats_c("selva_drone", DRONE)


static func _stats_c(nome: String, padrao: EnemyStats) -> EnemyStats:
	var p := "res://data/%s.tres" % nome
	if ResourceLoader.exists(p):
		return load(p)
	return padrao


func _zone_table() -> Array:
	return [
		[-1, 44, 49, 82, CameraZone.Level.OPEN, "Pouso"],
		[53, 40, 133, 88, CameraZone.Level.OPEN, "Igarapé"],
		[123, 82, 137, 94, CameraZone.Level.CLOSED, "Gruta"],
		[142, 32, 190, 76, CameraZone.Level.OPEN, "Ruínas"],
		[156, 6, 180, 32, CameraZone.Level.MEDIUM, "Ravina"],
		[140, -43, 200, 6, CameraZone.Level.OPEN, "Acampamento"],
		[78, -55, 128, -11, CameraZone.Level.OPEN, "Caixa de ferro"],
		[34, -45, 76, -15, CameraZone.Level.MEDIUM, "Cipós"],
		[49, -58, 61, -45, CameraZone.Level.CLOSED, "Alcova"],
		[-2, -10, 32, 28, CameraZone.Level.MEDIUM, "Saída"],
	]


func build() -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	print("Selva: semente da variação = ", rng.seed)
	_noise.seed = 4
	_noise.frequency = 0.05
	_candidates_root = Node3D.new()
	_candidates_root.name = "Candidatos"
	add_child(_candidates_root)
	player_spawn = Vector3(18, 0, 74)
	_exit_rect = Rect2(-2.5, 6.5, 3.5, 3.5)
	_planta()
	_vaos()
	_mascara()
	_build_lighting()
	_terreno()
	_agua()
	_pouso()
	_igarape()
	_ruinas()
	_ravina()
	_acampamento()
	_clareira_caixa()
	_cipos()
	_saida()
	_vegetacao()
	lote.build(self)
	Game.chests_total = get_tree().get_nodes_in_group("chests").size()


# ================================================================ planta

func _planta() -> void:
	_blobs = [
		["Pouso", Vector2(24, 63), Vector2(25, 19), 0.1],
		["Igarapé", Vector2(93, 64), Vector2(40, 24), -0.05],
		["Gruta", Vector2(130, 88), Vector2(7, 6), 0.3],
		["Ruínas", Vector2(166, 54), Vector2(24, 22), 0.15],
		["Borda sul", Vector2(168, 25), Vector2(10, 5), 0.0],
		["Borda norte", Vector2(168, 7), Vector2(10, 5), 0.0],
		["Acampamento", Vector2(170, -18), Vector2(30, 25), -0.1],
		["Caixa", Vector2(103, -33), Vector2(25, 22), 0.0],
		["Cipós", Vector2(55, -30), Vector2(21, 15), 0.2],
		["Alcova", Vector2(55, -53), Vector2(5, 5), 0.0],
		["Saída", Vector2(15, 9), Vector2(17, 19), -0.2],
	]
	_trilhas = [
		[[Vector2(40, 62), Vector2(57, 62)], 4.0],
		[[Vector2(128, 60), Vector2(147, 56)], 4.0],
		[[Vector2(118, 76), Vector2(127, 85)], 2.6],
		[[Vector2(166, 34), Vector2(167, 22)], 3.5],
		[[Vector2(167, 22), Vector2(168, 10)], 3.5],
		[[Vector2(168, 10), Vector2(168, -2)], 3.5],
		[[Vector2(143, -22), Vector2(126, -29)], 4.0],
		[[Vector2(80, -32), Vector2(72, -30)], 4.0],
		[[Vector2(55, -42), Vector2(55, -49)], 2.6],
		[[Vector2(40, -22), Vector2(26, -4)], 4.0],
	]
	_caminho = [Vector2(18, 72), Vector2(32, 64), Vector2(48, 62), Vector2(65, 60), Vector2(83, 61.5), Vector2(100, 58), Vector2(120, 60),
		Vector2(145, 56), Vector2(160, 50), Vector2(166, 38), Vector2(167, 22), Vector2(168, 5), Vector2(165, -10), Vector2(150, -20),
		Vector2(134, -26), Vector2(115, -31), Vector2(90, -32), Vector2(70, -30), Vector2(55, -27), Vector2(40, -21), Vector2(28, -6),
		Vector2(18, 4), Vector2(6, 8)]


## Vãos de verdade (Game.gaps): igarapé com pedras, lagoa com a ilha,
## ravina (o meio vira ponte), rio do pouso e lago do píer.
func _vaos() -> void:
	var rects := [
		# igarapé: canal x 80..86; pedras em x 82..84 na travessia (z 59..64)
		Rect2(80, 30, 6, 29), Rect2(80, 64, 6, 30), Rect2(80, 59, 2, 5), Rect2(84, 59, 2, 5),
		# lagoa com a ilha (99..103, 74..78)
		Rect2(92, 70, 18, 4), Rect2(92, 78, 18, 8), Rect2(92, 74, 7, 4), Rect2(103, 74, 7, 4),
		# ravina
		Rect2(140, 13, 26, 6), _ravina_meio, Rect2(170, 13, 30, 6),
		# rio ao sul do pouso
		Rect2(-15, 80, 70, 16),
		# lago do píer (o píer é a faixa z 7..9)
		Rect2(-15, -6, 19, 13), Rect2(-15, 9, 19, 14),
	]
	for r in rects:
		_vao(r)


func _vao(r: Rect2) -> StaticBody3D:
	Game.gaps.append(r)
	var body := StaticBody3D.new()
	body.collision_layer = Game.LAYER_GAPS
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, 2.0, r.size.y)
	shape.shape = box
	body.add_child(shape)
	body.position = Vector3(r.get_center().x, 1.0, r.get_center().y)
	add_child(body)
	if r == _ravina_meio:
		_ravina_bloqueio = body
	return body


func _dentro_blob(p: Vector2) -> bool:
	for b in _blobs:
		var c: Vector2 = b[1]
		var rr: Vector2 = b[2]
		var d := (p - c).rotated(-float(b[3]))
		var ang := atan2(d.y, d.x)
		var wob := 1.0 + 0.08 * sin(ang * 3.0 + c.x) + 0.05 * sin(ang * 7.0 + c.y)
		var q := Vector2(d.x / (rr.x * wob), d.y / (rr.y * wob))
		if pow(absf(q.x), 2.4) + pow(absf(q.y), 2.4) <= 1.0:
			return true
	for t in _trilhas:
		var pts: Array = t[0]
		var hw: float = t[1]
		for k in pts.size() - 1:
			if _dist_seg(p, pts[k], pts[k + 1]) <= hw:
				return true
	return false


func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _dist_caminho(p: Vector2) -> float:
	var best := 1e9
	for k in _caminho.size() - 1:
		best = minf(best, _dist_seg(p, _caminho[k], _caminho[k + 1]))
	return best


func _idx(i: int, j: int) -> int:
	return j * (W + 1) + i


## Máscara andável por vértice (1 m) e distância até a borda: positiva fora
## (barranco), negativa dentro.
func _mascara() -> void:
	var n := (W + 1) * (D + 1)
	_walk.resize(n)
	_dist.resize(n)
	for j in D + 1:
		for i in W + 1:
			_walk[_idx(i, j)] = 1 if _dentro_blob(Vector2(X0 + i, Z0 + j)) else 0
	var fora := _chamfer(1)
	var dentro := _chamfer(0)
	for k in n:
		_dist[k] = fora[k] if _walk[k] == 0 else -dentro[k]


## Distância (chanfro 3-4) até a célula mais perto com walk == alvo.
func _chamfer(alvo: int) -> PackedFloat32Array:
	var n := (W + 1) * (D + 1)
	var d := PackedFloat32Array()
	d.resize(n)
	for k in n:
		d[k] = 0.0 if _walk[k] == alvo else 1e6
	for j in D + 1:
		for i in W + 1:
			var k := _idx(i, j)
			var v := d[k]
			if i > 0: v = minf(v, d[k - 1] + 1.0)
			if j > 0: v = minf(v, d[k - W - 1] + 1.0)
			if i > 0 and j > 0: v = minf(v, d[k - W - 2] + 1.414)
			if i < W and j > 0: v = minf(v, d[k - W] + 1.414)
			d[k] = v
	for j in range(D, -1, -1):
		for i in range(W, -1, -1):
			var k := _idx(i, j)
			var v := d[k]
			if i < W: v = minf(v, d[k + 1] + 1.0)
			if j < D: v = minf(v, d[k + W + 1] + 1.0)
			if i < W and j < D: v = minf(v, d[k + W + 2] + 1.414)
			if i > 0 and j < D: v = minf(v, d[k + W] + 1.414)
			d[k] = v
	return d


func _no_vao(p: Vector2) -> bool:
	for r in Game.gaps:
		var g: Rect2 = r
		if p.x > g.position.x + 0.01 and p.x < g.end.x - 0.01 and p.y > g.position.y + 0.01 and p.y < g.end.y - 0.01:
			return true
	return false


## Altura do terreno num vértice.
func _altura_v(i: int, j: int) -> float:
	var k := _idx(i, j)
	var p := Vector2(X0 + i, Z0 + j)
	if _no_vao(p) or (p.y > 12.0 and p.y < 20.0 and p.x > 120.0 and p.x < 215.0):
		return FUNDO
	var d := _dist[k]
	if d <= 0.0:
		return 0.0
	var n := _noise.get_noise_2d(p.x, p.y)
	return minf(16.0, 1.6 * minf(d, 1.0) + d * 0.95 + n * 2.5 * minf(1.0, d / 5.0))


## Altura do chão em qualquer ponto (para assentar árvores e pedras).
func altura(x: float, z: float) -> float:
	var fi := clampf(x - X0, 0.0, W - 0.001)
	var fj := clampf(z - Z0, 0.0, D - 0.001)
	var i := int(fi)
	var j := int(fj)
	var u := fi - i
	var v := fj - j
	var a := _alt[_idx(i, j)]
	var b := _alt[_idx(i + 1, j)]
	var c := _alt[_idx(i, j + 1)]
	var e := _alt[_idx(i + 1, j + 1)]
	return lerpf(lerpf(a, b, u), lerpf(c, e, u), v)


func dist_borda(x: float, z: float) -> float:
	var i := clampi(int(round(x - X0)), 0, W)
	var j := clampi(int(round(z - Z0)), 0, D)
	return _dist[_idx(i, j)]


# ================================================================ terreno

func _build_lighting() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.4, 0.58, 0.6)
	sm.sky_horizon_color = Color(0.72, 0.8, 0.72)
	sm.ground_bottom_color = Color(0.1, 0.14, 0.1)
	sm.ground_horizon_color = Color(0.5, 0.6, 0.5)
	sky.sky_material = sm
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.45, 0.6, 0.5)
	e.ambient_light_energy = 0.55
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 1.05
	e.glow_enabled = true
	e.glow_intensity = 0.7
	e.glow_bloom = 0.06
	e.fog_enabled = true
	e.fog_light_color = Color(0.42, 0.56, 0.42)
	e.fog_density = 0.013
	e.fog_aerial_perspective = 0.3
	e.fog_sky_affect = 0.4
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = 0.02
	e.volumetric_fog_albedo = Color(0.8, 0.9, 0.75)
	e.volumetric_fog_length = 50.0
	e.volumetric_fog_anisotropy = 0.6
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.12
	e.adjustment_contrast = 1.06
	e.ssao_enabled = true
	e.ssao_radius = 1.2
	e.ssao_intensity = 1.6
	we.environment = e
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_color = Color(1.0, 0.9, 0.7)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	sun.light_volumetric_fog_energy = 1.6
	add_child(sun)


func _terreno() -> void:
	var n := (W + 1) * (D + 1)
	_alt.resize(n)
	for j in D + 1:
		for i in W + 1:
			_alt[_idx(i, j)] = _altura_v(i, j)
	# Colisão: um HeightMapShape3D com a mesma grade do desenho.
	var body := StaticBody3D.new()
	body.name = "ChaoColisao"
	body.collision_layer = Game.LAYER_WORLD
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = W + 1
	hm.map_depth = D + 1
	hm.map_data = _alt
	cs.shape = hm
	body.add_child(cs)
	body.position = Vector3(X0 + W * 0.5, 0, Z0 + D * 0.5)
	add_child(body)
	# Desenho em pedaços de 40 m (a câmera só desenha o que vê).
	var root := Node3D.new()
	root.name = "Terreno"
	add_child(root)
	_vis = _alt.duplicate()
	_margens()
	var passo := 40
	for cj in range(0, D, passo):
		for ci in range(0, W, passo):
			root.add_child(_pedaco(ci, cj, mini(ci + passo, W), mini(cj + passo, D)))


## Margens dos vãos com água (só no desenho; a colisão segue o retângulo
## do vão): o barranco desce em rampa irregular até o fundo raso, então a
## linha d'água fica torta em vez de reta.
func _margens() -> void:
	for r in Game.gaps:
		var g: Rect2 = r
		if not _perto_agua(g.get_center()):
			continue
		for j in range(int(g.position.y - Z0), int(g.end.y - Z0) + 1):
			for i in range(int(g.position.x - X0), int(g.end.x - X0) + 1):
				if i < 0 or j < 0 or i > W or j > D:
					continue
				var p := Vector2(X0 + i, Z0 + j)
				if not _no_vao(p):
					continue
				var dentro := minf(minf(p.x - g.position.x, g.end.x - p.x), minf(p.y - g.position.y, g.end.y - p.y))
				var n := _noise.get_noise_2d(p.x * 3.1, p.y * 3.1)
				var rampa := clampf((dentro - 0.2 + n * 0.9) / 1.6, 0.0, 1.0)
				_vis[_idx(i, j)] = lerpf(-0.15, -2.2, rampa)
		# Fora do retângulo: lama que desce torta até a água.
		var fora := g.grow(2.0)
		for j in range(int(fora.position.y - Z0), int(fora.end.y - Z0) + 1):
			for i in range(int(fora.position.x - X0), int(fora.end.x - X0) + 1):
				if i < 0 or j < 0 or i > W or j > D:
					continue
				var p := Vector2(X0 + i, Z0 + j)
				var k := _idx(i, j)
				if _no_vao(p) or _vis[k] < -0.01 or _vis[k] > 0.01:
					continue
				var dx := maxf(maxf(g.position.x - p.x, p.x - g.end.x), 0.0)
				var dz := maxf(maxf(g.position.y - p.y, p.y - g.end.y), 0.0)
				var fd := sqrt(dx * dx + dz * dz)
				var n := _noise.get_noise_2d(p.x * 2.7, p.y * 2.7)
				var t := clampf((fd + n * 1.6) / 1.8, 0.0, 1.0)
				_vis[k] = minf(_vis[k], lerpf(-0.75, 0.0, t))
	# Ravina: borda de pedra quebrada, descendo em degraus tortos.
	for j in range(int(12 - Z0), int(21 - Z0)):
		for i in range(int(120 - X0), mini(W, int(215 - X0)) + 1):
			var k := _idx(i, j)
			if _vis[k] > FUNDO + 0.01:
				continue
			var p := Vector2(X0 + i, Z0 + j)
			var dentro := minf(p.y - 12.0, 20.0 - p.y)
			var n := _noise.get_noise_2d(p.x * 2.3, p.y * 2.3)
			var t := clampf((dentro + n * 1.4) / 2.2, 0.0, 1.0)
			_vis[k] = lerpf(-0.6, FUNDO, t * t)


func _pedaco(i0: int, j0: int, i1: int, j1: int) -> MeshInstance3D:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ids := PackedInt32Array()
	var cols := i1 - i0 + 1
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var h := _vis[_idx(i, j)]
			vs.append(Vector3(X0 + i, h, Z0 + j))
			var hl := _vis[_idx(maxi(i - 1, 0), j)]
			var hr := _vis[_idx(mini(i + 1, W), j)]
			var hd := _vis[_idx(i, maxi(j - 1, 0))]
			var hu := _vis[_idx(i, mini(j + 1, D))]
			ns.append(Vector3(hl - hr, 2.0, hd - hu).normalized())
			var p := Vector2(X0 + i, Z0 + j)
			var tr := 1.0 - smoothstep(1.2, 2.6, _dist_caminho(p))
			var lama := 0.0
			if h < -0.5 or _dist[_idx(i, j)] < -0.5 and _perto_agua(p):
				lama = 0.6
			cs.append(Color(tr, lama, 0.0))
	for j in j1 - j0:
		for i in i1 - i0:
			var a := j * cols + i
			ids.append_array([a, a + 1, a + cols + 1, a, a + cols + 1, a + cols])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = SelvaKit.mat("terreno")
	return mi


func _perto_agua(p: Vector2) -> bool:
	for r in Game.gaps:
		if (r as Rect2).grow(1.5).has_point(p) and r != _ravina_meio and not (r as Rect2).position.y == 13.0:
			return true
	return false


func _agua() -> void:
	var root := Node3D.new()
	root.name = "Agua"
	add_child(root)
	for r in [Rect2(79, 28, 8, 68), Rect2(91, 69, 20, 18), Rect2(-15, 79, 72, 18), Rect2(-15, -7, 20, 31)]:
		var pm := PlaneMesh.new()
		pm.size = (r as Rect2).size + Vector2(5, 5)
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = SelvaKit.mat("agua")
		mi.position = Vector3(r.get_center().x, AGUA_Y, r.get_center().y)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# Fundo escuro da ravina.
	var fm := PlaneMesh.new()
	fm.size = Vector2(100, 8)
	var fundo := MeshInstance3D.new()
	fundo.mesh = fm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.02, 0.03, 0.02)
	fundo.material_override = mat
	fundo.position = Vector3(167, FUNDO + 0.5, 16)
	root.add_child(fundo)


# ================================================================ peças de jogo

func _tronco(pos: Vector3, yaw: float, comp: float, raio: float, seed: int) -> Cortavel:
	var t := Cortavel.new()
	t.tipo = "tronco"
	t.comprimento = comp
	t.raio = raio
	t.semente = seed
	t.position = pos
	t.rotation.y = yaw
	add_child(t)
	_reservado.append([pos.x, pos.z, comp * 0.6])
	return t


func _bloco(x0: float, z0: float, x1: float, z1: float, h: float, mat: String = "ruina", y0: float = 0.0) -> void:
	var mi := SelvaKit.bloco(self, Vector3((x0 + x1) * 0.5, y0 + h * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, h, z1 - z0))
	if mat != "ruina":
		mi.material_override = SelvaKit.mat(mat)
	_reservado.append([(x0 + x1) * 0.5, (z0 + z1) * 0.5, maxf(x1 - x0, z1 - z0) * 0.7])


func _baus(group_name: String, pts: Array, count: int) -> void:
	_chest_candidates(group_name, pts, count)
	for p in pts:
		_reservado.append([p.x, p.z, 1.5])


func _bau(pos: Vector3, rare: bool = false, final_chest: bool = false) -> void:
	_chest(pos, rare, final_chest)
	_reservado.append([pos.x, pos.z, 1.5])


func _pouso() -> void:
	_label("1. Pouso", Vector3(22, 0, 70))
	_barco(Vector3(16, AGUA_Y - 0.1, 84), 0.3)
	_hint(Rect2(8, 66, 22, 14), "Selva do Igarapé: a Mistral está presa numa caixa de ferro, no norte. Siga a trilha.")
	_baus("Pouso baú", [Vector3(6, 0, 56), Vector3(36, 0, 74)], 1)
	_enemy_group("Pouso A", _sold, 2, [Vector3(34, 0, 56), Vector3(36, 0, 66)])
	_enemy_group("Pouso B", _sold, 1, [Vector3(28, 0, 52), Vector3(40, 0, 60)])
	# T1: atravessado na saída leste do pouso. -Z local aponta para o leste
	# (as metades caem para longe de quem chega).
	var t1 := _tronco(Vector3(49, 0, 62), -PI * 0.5, 12.0, 0.85, 11)
	t1.name = "T1"
	_hint(Rect2(38, 56, 9, 12), "Tronco no caminho: troque para o Feixe (2) e segure Q mirando nele.")
	for p in [Vector3(10, 0, 50), Vector3(40, 0, 76)]:
		SelvaKit.pedra(self, p, Vector3(2.0, 1.2, 1.6), int(p.x))


func _igarape() -> void:
	_label("2. Igarapé", Vector3(70, 0, 66))
	# Pedras da travessia (topo no nível do chão, x 82..84).
	SelvaKit.pedra(self, Vector3(83, -1.6, 61.5), Vector3(2.2, 1.9, 5.0), 5, false)
	_reservado.append([83.0, 61.5, 3.0])
	_hint(Rect2(72, 56, 7, 11), "Pedras no igarapé: pule (Espaço) de pedra em pedra.")
	# Ilha da lagoa: 4 m da margem norte, só o Fênix chega planando.
	SelvaKit.pedra(self, Vector3(101, -1.4, 76), Vector3(4.4, 1.6, 4.4), 9, false)
	_bau(Vector3(101, 0, 76))
	_hint(Rect2(92, 64, 18, 6), "Ilha a 4 m da margem: só o Fênix chega, pulando e segurando Espaço para planar.")
	# Árvore gigante com degraus de raiz: 1 m e depois 2 m, baú no alto.
	SelvaKit.arvore(self, lote, Vector3(121, 0, 45), 24.0, 1.3, 77, 4)
	_reservado.append([121.0, 45.0, 6.0])
	_bloco(110, 45, 114, 49, 1.0, "pedra")
	_bloco(114, 42, 118, 47, 2.0, "pedra")
	_bau(Vector3(116, 2, 44.5))
	_enemy_group("Igarapé A", _sold, 2, [Vector3(102, 0, 52), Vector3(118, 0, 62)])
	_enemy_group("Igarapé drone", _drone, 1, [Vector3(96, 0, 58), Vector3(110, 0, 56)])
	# T2: tampa a trilha da gruta secreta.
	var t2 := _tronco(Vector3(122.5, 0, 80.5), -PI * 0.25, 7.5, 0.7, 22)
	t2.name = "T2"
	_hint(Rect2(112, 68, 10, 8), "Pelas frestas desse tronco dá para ver um baú...")
	_bau(Vector3(131, 0, 90), true)
	_label("gruta", Vector3(130, 0, 86))
	for p in [Vector3(60, 0, 48), Vector3(70, 0, 80), Vector3(112, 0, 70), Vector3(126, 0, 66)]:
		SelvaKit.pedra(self, p, Vector3(2.2, 1.3, 1.8), int(p.x + p.z))
		_reservado.append([p.x, p.z, 2.0])


func _ruinas() -> void:
	_label("3. Ruínas", Vector3(160, 0, 62))
	var c := Vector2(166, 54)
	# Muralha norte com três arcos (por onde a emboscada entra).
	for ax in [154.0, 166.0, 178.0]:
		SelvaKit.arco_ruina(self, Vector3(ax, 0, 37), 3.4, 2.8, 0.0, ax == 178.0)
		_reservado.append([ax, 37.0, 3.5])
	for seg in [[146.0, 151.5], [157.0, 163.5], [169.0, 175.5], [181.0, 186.0]]:
		_bloco(seg[0], 36.4, seg[1], 37.6, 2.6 + rng.randf_range(-0.8, 0.6))
	# Mezanino de 1 m no sudoeste, coluna com baú (2 m) no nordeste.
	_bloco(146, 62, 154, 70, 1.0)
	_bloco(174, 41, 177, 44, 1.0)
	_bloco(177, 40, 180.5, 43.5, 2.0)
	_baus("Ruínas baú", [Vector3(178.7, 2, 41.7), Vector3(150, 1, 66)], 1)
	# Colunas redondas (uma caída) e blocos de cobertura de 1,2 m.
	for p in [Vector2(158, 48), Vector2(174, 52), Vector2(160, 62), Vector2(176, 64)]:
		var col := MeshInstance3D.new()
		col.mesh = SelvaKit.sweep(PackedVector3Array([Vector3.ZERO, Vector3(0, 4.2, 0)]), PackedFloat32Array([0.55, 0.48]), PackedFloat32Array([0.55, 0.48]), 16, 0.0, 0, 2.0, 2.0, true)
		col.material_override = SelvaKit.mat("ruina")
		col.position = Vector3(p.x, 0, p.y)
		add_child(col)
		SelvaKit.solid_cylinder(self, Vector3(p.x, 0, p.y), 0.55, 4.2)
		_reservado.append([p.x, p.y, 1.5])
	var caida := MeshInstance3D.new()
	caida.mesh = SelvaKit.sweep(PackedVector3Array([Vector3.ZERO, Vector3(0, 3.6, 0)]), PackedFloat32Array([0.5, 0.45]), PackedFloat32Array([0.5, 0.45]), 16, 0.0, 0, 2.0, 2.0, true)
	caida.material_override = SelvaKit.mat("ruina")
	caida.position = Vector3(166, 0.5, 58)
	caida.rotation = Vector3(0, 0.6, PI * 0.5)
	add_child(caida)
	var cb := BoxShape3D.new()
	cb.size = Vector3(3.6, 1.0, 1.0)
	SelvaKit._solid(self, cb, Transform3D(Basis(Vector3.UP, 0.6), Vector3(166 - cos(0.6) * 1.8, 0.5, 58 + sin(0.6) * 1.8)))
	_reservado.append([166.0, 58.0, 3.0])
	for b in [[161, 44, 2.4, 1.2], [170, 47, 1.2, 2.4], [156, 54, 1.2, 2.4], [178, 56, 2.4, 1.2], [168, 66, 2.4, 1.2]]:
		_bloco(b[0], b[1], b[0] + b[2], b[1] + b[3], 1.2)
	_enemy_group("Ruínas A", _sold, 2, [Vector3(160, 0, 46), Vector3(172, 0, 46)])
	_enemy_group("Ruínas B", _sold, 2, [Vector3(176, 0, 58), Vector3(158, 0, 58)])
	# Emboscada pelos arcos, com aviso de 1 s.
	_emboscadas.append({"rect": Rect2(150, 48, 30, 18), "feita": false, "eventos": [
		{"t": 1.0, "stats": _sold, "pos": Vector3(154, 0, 39.5)},
		{"t": 1.4, "stats": _sold, "pos": Vector3(178, 0, 39.5)},
		{"t": 6.0, "stats": _drone, "pos": Vector3(166, 0, 39.5)},
		{"t": 9.0, "stats": _drone, "pos": Vector3(154, 0, 39.5)},
	]})
	_hint(Rect2(146, 66, 40, 8), "Ruínas: cuidado com os arcos do fundo.")


func _ravina() -> void:
	_label("4. Ravina", Vector3(176, 0, 24))
	# Paredões de pedra descendo dos dois lados.
	for x in range(142, 200, 4):
		for zz in [12.6, 19.4]:
			if absf(x - 168) < 3.0:
				continue
			SelvaKit.pedra(self, Vector3(x + rng.randf_range(-1, 1), -3.5, zz), Vector3(3.6, 4.0, 1.4), x + int(zz), false)
	# T4: árvore morta inclinada na beira sul; cortada, cai para o norte.
	_ponte = Cortavel.new()
	_ponte.tipo = "ponte"
	_ponte.comprimento = 15.0
	_ponte.raio = 0.75
	_ponte.semente = 44
	_ponte.vao_ponte = 10.5
	_ponte.cut_radius = 2.4
	_ponte.position = Vector3(168, 0, 21.8)
	_ponte.name = "T4"
	add_child(_ponte)
	_ponte.cortado.connect(_on_ponte)
	_reservado.append([168.0, 22.0, 3.0])
	_hint(Rect2(160, 22, 16, 8), "A ravina é larga demais até para planar. Aquela árvore morta... o Feixe pode derrubar (Q na base).")


func _on_ponte() -> void:
	Game.gaps.erase(_ravina_meio)
	if _ravina_bloqueio != null:
		_ravina_bloqueio.queue_free()
	_ponte.colisao_ponte(2.0)
	Game.message("A árvore caiu atravessada: agora é uma ponte.", 3.0)


func _acampamento() -> void:
	_label("5. Acampamento", Vector3(172, 0, -6))
	# Barracas de lona (curvas), gerador, holofotes, caixas e a torre.
	for b in [[156, -30, 0.3], [182, -8, -0.2], [190, -24, 1.4], [160, -6, 1.6]]:
		_barraca(Vector3(b[0], 0, b[1]), b[2])
	_gerador(Vector3(172, 0, -30))
	for p in [Vector3(150, 0, -12), Vector3(192, 0, -12), Vector3(170, 0, -38)]:
		_holofote(p)
	_crate(166, -16, 2, 2)
	_crate(176, -20, 2, 1)
	_crate(158, -18, 1, 2)
	_crate(178, -10, 2, 2)
	_reservado.append_array([[166.0, -16.0, 2.0], [176.0, -20.0, 2.0], [158.0, -18.0, 2.0], [178.0, -10.0, 2.0]])
	# Torre de vigia de 2 m com degrau de 1 m e baú.
	_torre(Rect2(186, -36, 4, 4), 2.0)
	_crate(184.5, -33, 1.6, 2.4)
	_bau(Vector3(188, 2, -34))
	_enemy_group("Acamp A", _sold, 2, [Vector3(164, 0, -22), Vector3(174, 0, -14)])
	_enemy_group("Acamp escudo", _esc, 2, [Vector3(170, 0, -8), Vector3(160, 0, -26)])
	_enemy_group("Acamp drones", _drone, 2, [Vector3(180, 0, -26), Vector3(168, 0, -34)])
	_enemy_group("Acamp B", _sold, 2, [Vector3(150, 0, -22), Vector3(186, 0, -18)])
	# T3: barricada de toras atravessada na trilha para a caixa.
	var t3 := _tronco(Vector3(136, 0, -25.5), PI * 0.5 - 0.39, 11.0, 0.8, 33)
	t3.name = "T3"
	_hint(Rect2(138, -30, 10, 10), "Barricada de toras: corte com o Feixe (Q). As metades viram cobertura.")


func _barraca(pos: Vector3, yaw: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = yaw
	add_child(t)
	var lona := StandardMaterial3D.new()
	lona.albedo_color = Color(0.28, 0.33, 0.22)
	lona.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	lona.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Lona em arco (meio cilindro achatado) sobre armação.
	var pts := PackedVector3Array([Vector3(0, 0, -2.4), Vector3(0, 0, 2.4)])
	var ra := PackedFloat32Array([2.0, 2.0])
	var rb := PackedFloat32Array([2.2, 2.2])
	var lm := SelvaKit._mi(t, SelvaKit.sweep(pts, ra, rb, 16, 0.02, 1, 2.0, 2.0), lona)
	lm.scale = Vector3(1, 1, 1)
	# Some com a metade de baixo do tubo enterrada.
	lm.position.y = -0.2
	var box := BoxShape3D.new()
	box.size = Vector3(3.6, 2.0, 4.8)
	SelvaKit._solid(t, box, Transform3D(Basis(), Vector3(0, 1.0, 0)))
	_reservado.append([pos.x, pos.z, 3.5])


func _gerador(pos: Vector3) -> void:
	SelvaKit._mi(self, SelvaKit.caixa_chanfrada(Vector3(2.4, 1.4, 1.4), 0.12, 1), SelvaKit.mat("ferro"), pos + Vector3(0, 0.7, 0))
	var tq := SelvaKit._mi(self, SelvaKit.sweep(PackedVector3Array([Vector3(-0.9, 0, 0), Vector3(0.9, 0, 0)]), PackedFloat32Array([0.45, 0.45]), PackedFloat32Array([0.45, 0.45]), 14, 0.0, 0, 1.0, 1.0, true), SelvaKit.mat("ferro_escuro"), pos + Vector3(0, 1.85, 0))
	tq.name = "Tanque"
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.3, 1.4)
	SelvaKit._solid(self, box, Transform3D(Basis(), pos + Vector3(0, 1.15, 0)))
	var l := OmniLight3D.new()
	l.position = pos + Vector3(0, 2.6, 1.0)
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 1.5
	l.omni_range = 9.0
	add_child(l)
	_reservado.append([pos.x, pos.z, 2.5])


func _holofote(pos: Vector3) -> void:
	var poste := SelvaKit.sweep(PackedVector3Array([pos, pos + Vector3(0, 5.0, 0)]), PackedFloat32Array([0.09, 0.07]), PackedFloat32Array([0.09, 0.07]), 8)
	SelvaKit._mi(self, poste, SelvaKit.mat("ferro_escuro"))
	SelvaKit._mi(self, SelvaKit.caixa_chanfrada(Vector3(0.6, 0.4, 0.4), 0.08, 1), SelvaKit.mat("ferro_escuro"), pos + Vector3(0, 5.1, 0))
	var l := SpotLight3D.new()
	l.position = pos + Vector3(0, 5.0, 0)
	l.rotation_degrees = Vector3(-60, 0, 0)
	l.light_color = Color(1.0, 0.92, 0.75)
	l.light_energy = 3.0
	l.spot_range = 16.0
	l.spot_angle = 35.0
	add_child(l)
	SelvaKit.solid_cylinder(self, pos, 0.15, 5.0)
	_reservado.append([pos.x, pos.z, 1.0])


## Torre de vigia de madeira: plataforma maciça com pernas e guarda-corpo.
func _torre(r: Rect2, h: float) -> void:
	var wood := Look.wood(Color(0.42, 0.3, 0.2))
	var c := Vector3(r.get_center().x, h * 0.5, r.get_center().y)
	SelvaKit._mi(self, SelvaKit.caixa_chanfrada(Vector3(r.size.x, h, r.size.y), 0.08, 1), wood, c)
	var box := BoxShape3D.new()
	box.size = Vector3(r.size.x, h, r.size.y)
	SelvaKit._solid(self, box, Transform3D(Basis(), c))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var p := Vector3(c.x + sx * (r.size.x * 0.5 - 0.15), h, c.z + sz * (r.size.y * 0.5 - 0.15))
			SelvaKit._mi(self, SelvaKit.sweep(PackedVector3Array([p, p + Vector3(0, 3.0, 0)]), PackedFloat32Array([0.1, 0.1]), PackedFloat32Array([0.1, 0.1]), 6), wood)
	var teto := SelvaKit._mi(self, SelvaKit.caixa_chanfrada(Vector3(r.size.x + 0.8, 0.25, r.size.y + 0.8), 0.1, 1), wood, Vector3(c.x, h + 3.1, c.z))
	teto.rotation.x = 0.12
	_reservado.append([c.x, c.z, 4.0])


func _clareira_caixa() -> void:
	_label("6. Caixa de ferro", Vector3(108, 0, -24))
	_caixa = CaixaFerro.new()
	_caixa.name = "CaixaFerro"
	_caixa.position = Vector3(100, 0, -38)
	_caixa.rotation.y = mistral_box_yaw
	_caixa.ja_aberta = Game.progress.get("mistral", false)
	add_child(_caixa)
	_caixa.aberta.connect(_soltar_mistral)
	_reservado.append([100.0, -38.0, 6.0])
	if not _caixa.ja_aberta:
		_hint(Rect2(104, -46, 16, 18), "A Mistral! Com o Feixe, segure Q no cadeado da caixa.")
	_enemy_group("Caixa guarda", _sold, 2, [Vector3(108, 0, -44), Vector3(110, 0, -32)])
	_enemy_group("Caixa escudo", _esc, 1, [Vector3(106, 0, -38), Vector3(104, 0, -28)])
	for p in [Vector3(112, 0, -40), Vector3(92, 0, -26), Vector3(94, 0, -48)]:
		SelvaKit.pedra(self, p, Vector3(2.4, 1.3, 1.8), int(p.x - p.z))
		_reservado.append([p.x, p.z, 2.2])
	_crate(110, -30, 2, 2)
	_reservado.append([110.0, -30.0, 2.0])


func _soltar_mistral() -> void:
	if _resgatada:
		return
	_resgatada = true
	for h in Game.party.heroes if Game.party != null else []:
		if h is Mistral:
			_mistral = h
	if _mistral != null:
		_mistral.rotation.y = 0.0
		_mistral.global_position = _caixa.to_global(Vector3(0, 0.1, -3.2))
		_mistral.facing = Vector3.RIGHT
		_mistral.last_safe_position = _mistral.global_position
	mistral_rescued.emit()
	if not _wave_done:
		_wave_t = 0.0
		Game.message("A Mistral está livre! O Protocolo chegou: aguente 60 segundos.", 3.5)
		var norte := Vector3(100, 0, -52)
		var oeste := Vector3(83, 0, -34)
		var sul := Vector3(104, 0, -16)
		var leste := Vector3(122, 0, -40)
		_agenda([
			{"t": 2.0, "stats": _sold, "pos": norte},
			{"t": 2.5, "stats": _sold, "pos": oeste},
			{"t": 12.0, "stats": _drone, "pos": leste},
			{"t": 14.0, "stats": _esc, "pos": norte},
			{"t": 24.0, "stats": _sold, "pos": sul},
			{"t": 25.0, "stats": _sold, "pos": oeste},
			{"t": 36.0, "stats": _drone, "pos": norte},
			{"t": 37.0, "stats": _sold, "pos": leste},
			{"t": 48.0, "stats": _drone, "pos": oeste},
			{"t": 49.0, "stats": _esc, "pos": sul},
		])


func _cipos() -> void:
	_label("7. Cipós", Vector3(58, 0, -22))
	var cortina := CortinaCipo.new()
	cortina.name = "CortinaCipo"
	cortina.largura = 5.6
	cortina.position = Vector3(55, 0, -45.5)
	add_child(cortina)
	_reservado.append([55.0, -45.5, 4.0])
	_hint(Rect2(48, -44, 14, 6), "Cipós grossos fecham a passagem. A rajada (E) da Mistral abre.")
	_bau(Vector3(55, 0, -54))
	_enemy_group("Cipós", _sold, 2, [Vector3(62, 0, -34), Vector3(48, 0, -26)])
	SelvaKit.arco_ruina(self, Vector3(55, 0, -44.6), 5.0, 3.0, 0.0)


func _saida() -> void:
	_label("8. Saída", Vector3(16, 0, 14))
	# Píer de tábuas sobre o lago (faixa z 7..9) e o barco no fim.
	var wood := Look.wood(Color(0.45, 0.33, 0.22))
	SelvaKit._mi(self, SelvaKit.caixa_chanfrada(Vector3(19.5, 0.25, 2.2), 0.05, 1), wood, Vector3(-5.25, -0.125, 8))
	for x in range(-14, 4, 3):
		for zz in [7.0, 9.0]:
			SelvaKit._mi(self, SelvaKit.sweep(PackedVector3Array([Vector3(x, -2.0, zz), Vector3(x, 0.0, zz)]), PackedFloat32Array([0.1, 0.1]), PackedFloat32Array([0.1, 0.1]), 6), wood)
	var pb := BoxShape3D.new()
	pb.size = Vector3(19.5, 1.0, 2.0)
	SelvaKit._solid(self, pb, Transform3D(Basis(), Vector3(-5.25, -0.5, 8)))
	_barco(Vector3(-3.5, AGUA_Y - 0.1, 11), PI * 0.5)
	_bau(Vector3(10, 0, 13), false, true)
	_label("SAÍDA", Vector3(_exit_rect.get_center().x, 0, _exit_rect.get_center().y))
	var l := OmniLight3D.new()
	l.light_color = Color(0.4, 1.0, 0.6)
	l.light_energy = 1.4
	l.omni_range = 6.0
	l.position = Vector3(_exit_rect.get_center().x, 2.0, _exit_rect.get_center().y)
	add_child(l)
	_hint(Rect2(4, 0, 16, 16), "Píer de saída: vá até o fim do píer.")
	_reservado.append([8.0, 8.0, 3.0])


func _barco(pos: Vector3, yaw: float) -> void:
	var t := Node3D.new()
	t.position = pos
	t.rotation.y = yaw
	add_child(t)
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var rb := PackedFloat32Array()
	for k in 9:
		var f := k / 8.0
		pts.append(Vector3(-3.0 + 6.0 * f, 0.15 * pow(2.0 * f - 1.0, 2.0) * 3.0, 0))
		var w := 0.85 * sqrt(maxf(0.02, 1.0 - pow(2.0 * f - 1.0, 4.0)))
		ra.append(w)
		rb.append(w * 0.55)
	var casco := Look.wood(Color(0.35, 0.24, 0.16))
	SelvaKit._mi(t, SelvaKit.sweep(pts, ra, rb, 12, 0.0, 0, 2.0, 2.0, true), casco)
	SelvaKit._mi(t, SelvaKit.caixa_chanfrada(Vector3(0.3, 0.1, 1.3), 0.03, 1), casco, Vector3(-0.8, 0.4, 0))
	SelvaKit._mi(t, SelvaKit.caixa_chanfrada(Vector3(0.3, 0.1, 1.3), 0.03, 1), casco, Vector3(1.0, 0.4, 0))


# ================================================================ vegetação

func _livre_selva(x: float, z: float, r: float) -> bool:
	for g in Game.gaps:
		if (g as Rect2).grow(r + 0.6).has_point(Vector2(x, z)):
			return false
	for rv in _reservado:
		if Vector2(x, z).distance_to(Vector2(rv[0], rv[1])) < float(rv[2]) + r:
			return false
	return true


func _vegetacao() -> void:
	var v := RandomNumberGenerator.new()
	v.seed = 2026
	var arvores := Node3D.new()
	arvores.name = "Arvores"
	add_child(arvores)
	# Árvores grandes no barranco, em volta de tudo.
	var x := X0 + 2.0
	while x < X0 + W - 2:
		var z := Z0 + 2.0
		while z < Z0 + D - 2:
			var px := x + v.randf_range(-2.5, 2.5)
			var pz := z + v.randf_range(-2.5, 2.5)
			var d := dist_borda(px, pz)
			var no_vale := pz > 11.0 and pz < 21.0 and px > 118.0 and px < 217.0
			if d > 3.5 and d < 30.0 and not no_vale and v.randf() < (0.75 if d < 12.0 else 0.35):
				var y := altura(px, pz)
				SelvaKit.arvore(arvores, lote, Vector3(px, y - 0.2, pz), v.randf_range(15, 24), v.randf_range(0.55, 1.0), int(px * 31 + pz), 2 if d < 10.0 else 0, d < 8.0)
			elif d > 1.2 and d < 9.0 and not no_vale and v.randf() < 0.5:
				var y2 := altura(px, pz)
				if v.randf() < 0.5:
					SelvaKit.palmeira(arvores, lote, Vector3(px, y2 - 0.1, pz), v.randf_range(7, 12), int(px + pz * 7), false)
				else:
					SelvaKit.bananeira(arvores, lote, Vector3(px, y2 - 0.1, pz), v.randf_range(2.4, 3.8), int(px * 3 + pz), false)
			z += 6.0
		x += 6.0
	# Sub-bosque denso na beirada (dos dois lados da borda).
	for i in 9000:
		var px := v.randf_range(X0 + 1, X0 + W - 1)
		var pz := v.randf_range(Z0 + 1, Z0 + D - 1)
		var d := dist_borda(px, pz)
		if d < -2.5 or d > 7.0:
			continue
		if pz > 11.0 and pz < 21.0 and px > 118.0 and px < 217.0:
			continue
		if not _livre_selva(px, pz, 0.8):
			continue
		var y := altura(px, pz)
		if y < -0.3:
			continue
		var p := Vector3(px, y, pz)
		var s := v.randf()
		if d < 0.0 and _dist_caminho(Vector2(px, pz)) < 3.5:
			continue
		if s < 0.32:
			SelvaKit.monstera(lote, p, v.randf_range(0.9, 1.6), i)
		elif s < 0.7:
			SelvaKit.samambaia(lote, p, v.randf_range(0.8, 1.5), i)
		elif s < 0.78 and d > 0.5:
			SelvaKit.bananeira(arvores, lote, p, v.randf_range(2.2, 3.4), i, false)
		else:
			SelvaKit.capim(lote, p, v.randf_range(0.7, 1.2), i)
	# Dentro das áreas: capim e samambaias baixas, longe do caminho.
	for i in 5000:
		var px := v.randf_range(X0 + 1, X0 + W - 1)
		var pz := v.randf_range(Z0 + 1, Z0 + D - 1)
		var d := dist_borda(px, pz)
		if d > -2.5:
			continue
		if _dist_caminho(Vector2(px, pz)) < 2.5 or not _livre_selva(px, pz, 0.5):
			continue
		if v.randf() < 0.7:
			SelvaKit.capim(lote, Vector3(px, 0, pz), v.randf_range(0.6, 1.1), i)
		else:
			SelvaKit.samambaia(lote, Vector3(px, 0, pz), v.randf_range(0.5, 0.8), i)
	# Algumas árvores grandes dentro das áreas largas (sólidas, cobertura).
	for i in 260:
		var px := v.randf_range(X0 + 5, X0 + W - 5)
		var pz := v.randf_range(Z0 + 5, Z0 + D - 5)
		if dist_borda(px, pz) > -7.0 or _dist_caminho(Vector2(px, pz)) < 6.0 or not _livre_selva(px, pz, 3.5):
			continue
		if v.randf() < 0.55:
			SelvaKit.arvore(arvores, lote, Vector3(px, -0.2, pz), v.randf_range(16, 22), v.randf_range(0.6, 0.9), 900 + i, 2)
			_reservado.append([px, pz, 3.5])
	# Teto de copa, aberto na clareira da caixa (a tempestade aparece).
	for i in 4200:
		var px := v.randf_range(X0, X0 + W)
		var pz := v.randf_range(Z0, Z0 + D)
		if Vector2(px, pz).distance_to(Vector2(102, -36)) < 14.0:
			continue
		SelvaKit.copa_teto(lote, Vector3(px, v.randf_range(17, 25) + maxf(0.0, altura(px, pz)) * 0.5, pz), v)
	# Pedras soltas no barranco.
	for i in 140:
		var px := v.randf_range(X0 + 2, X0 + W - 2)
		var pz := v.randf_range(Z0 + 2, Z0 + D - 2)
		var d := dist_borda(px, pz)
		if d < 0.6 or d > 6.0:
			continue
		SelvaKit.pedra(self, Vector3(px, altura(px, pz) - 0.4, pz), Vector3(v.randf_range(1.0, 2.6), v.randf_range(0.8, 1.6), v.randf_range(1.0, 2.4)), i, false)


# ================================================================ por quadro

func objective_text() -> String:
	if not _resgatada:
		return "Liberte a Mistral da caixa de ferro"
	if _wave_t >= 0.0 and not _wave_done:
		return "Aguente a onda: %d s" % int(ceil(maxf(0.0, WAVE_TIME - _wave_t)))
	return "Volte ao píer (rajada abre os cipós)"


func cell_time_left() -> float:
	if _wave_t < 0.0 or _wave_done:
		return -1.0
	return maxf(0.0, WAVE_TIME - _wave_t)


## F3 (teste): solta a Mistral na hora.
func open_cell() -> void:
	if _caixa != null and not _caixa.is_open:
		_caixa.abrir()


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("debug_rescue") and not _resgatada:
		open_cell()
		Game.message("(teste) Caixa aberta com F3.", 2.0)
	_processa_eventos(delta)
	var party := Game.party
	if party == null or party.controlled_hero == null:
		return
	var hero: Hero = party.controlled_hero
	var p := Vector2(hero.global_position.x, hero.global_position.z)
	_update_hints(hero.global_position)
	for e in _emboscadas:
		if not e["feita"] and (e["rect"] as Rect2).has_point(p):
			e["feita"] = true
			_agenda(e["eventos"])
	if not Game.run_finished and _exit_rect.has_point(p):
		run_completed.emit()


var _relogio: float = 0.0


func _processa_eventos(delta: float) -> void:
	_relogio += delta
	if _wave_t >= 0.0 and not _wave_done:
		_wave_t += delta
		if _wave_t >= WAVE_TIME:
			_wave_done = true
			Game.message("O Protocolo recuou. Para o píer de saída!", 3.0)
	for ev in _eventos.duplicate():
		var t: float = float(ev["t"])
		if t - WAVE_WARNING <= _relogio and not ev.has("marker"):
			ev["marker"] = _wave_marker(ev["pos"])
		if t <= _relogio:
			if ev.has("marker") and is_instance_valid(ev["marker"]):
				(ev["marker"] as Node).queue_free()
			var pos: Vector3 = ev["pos"]
			_spawn_enemy(ev["stats"], pos + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), true)
			_eventos.erase(ev)


## Agenda eventos com tempo relativo a agora (no relógio da fase).
func _agenda(lista: Array) -> void:
	for ev in lista:
		var c: Dictionary = (ev as Dictionary).duplicate()
		c["t"] = float(c["t"]) + _relogio
		_eventos.append(c)
