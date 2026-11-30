class_name SelvaKit
extends RefCounted
## Kit de peças da selva, todas montadas por código: árvores com raízes
## tabulares, troncos caídos, pedras e blocos de ruína chanfrados, plantas
## (monstera, bananeira, samambaia, capim, hera) e a caixa de ferro.
## Fotos de superfície: ambientCG (CC0). Folhas: assets/selva/ (geradas).

const SUPERFICIE := preload("res://shaders/selva_superficie.gdshader")
const TERRENO := preload("res://shaders/selva_terreno.gdshader")
const FOLHA := preload("res://shaders/selva_folha.gdshader")
const AGUA := preload("res://shaders/selva_agua.gdshader")
const TEX := "res://assets/textures/%s/%s_%s.jpg"
const FOLHAS := "res://assets/selva/%s.png"

static var _mats: Dictionary = {}


static func _t(id: String, kind: String) -> Texture2D:
	return load(TEX % [id, id, kind])


static func superficie(id: String, opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SUPERFICIE
	m.set_shader_parameter("albedo_tex", _t(id, "color"))
	m.set_shader_parameter("normal_tex", _t(id, "normal"))
	m.set_shader_parameter("moss_tex", _t("Moss002", "color"))
	for k in opts:
		m.set_shader_parameter(k, opts[k])
	return m


static func folha(id: String, tint: Color = Color.WHITE, opts: Dictionary = {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FOLHA
	m.set_shader_parameter("albedo_tex", load(FOLHAS % id))
	m.set_shader_parameter("tint", tint)
	for k in opts:
		m.set_shader_parameter(k, opts[k])
	return m


## Materiais compartilhados (um de cada por fase).
static func mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"casca":
			m = superficie("Bark014", {"uv_scale": Vector2(1, 1), "tint": Color(1.0, 0.92, 0.85), "moss_amount": 1.0, "moss_base": 2.5, "moss_tint": Color(0.45, 0.55, 0.32)})
		"casca_clara":
			m = superficie("Bark014", {"tint": Color(1.0, 0.95, 0.85), "moss_amount": 0.7, "moss_base": 1.2, "moss_tint": Color(0.48, 0.58, 0.34)})
		"tronco_caido":
			m = superficie("Bark014", {"tint": Color(1.05, 0.95, 0.85), "moss_amount": 1.3, "moss_tint": Color(0.42, 0.52, 0.3), "moss_size": 1.2})
		"corte":
			m = superficie("TreeEnd003", {"normal_strength": 0.6, "tint": Color(1.0, 0.92, 0.82)})
		"corte_quente":
			m = superficie("TreeEnd003", {"normal_strength": 0.6, "tint": Color(0.55, 0.38, 0.28), "calor": 1.0})
		"pedra":
			m = superficie("Rock030", {"triplanar": true, "tri_size": 2.5, "tint": Color(0.9, 0.92, 0.88), "moss_amount": 1.0, "moss_size": 1.6, "moss_tint": Color(0.42, 0.52, 0.3)})
		"ruina":
			m = superficie("Rock064", {"triplanar": true, "tri_size": 2.2, "moss_amount": 0.8, "moss_size": 1.6, "moss_tint": Color(0.42, 0.52, 0.3)})
		"ferro":
			m = superficie("MetalPlates013", {"triplanar": true, "tri_size": 1.6, "tint": Color(0.7, 0.7, 0.72), "rust_amount": 0.55})
			m.set_shader_parameter("rust_tex", _t("Rust009", "color"))
		"ferro_escuro":
			m = superficie("MetalPlates013", {"triplanar": true, "tri_size": 1.2, "tint": Color(0.4, 0.38, 0.38), "rust_amount": 0.5})
			m.set_shader_parameter("rust_tex", _t("Rust009", "color"))
		"terreno":
			var t := ShaderMaterial.new()
			t.shader = TERRENO
			t.set_shader_parameter("musgo_tex", _t("Ground068", "color"))
			t.set_shader_parameter("musgo_nrm", _t("Ground068", "normal"))
			t.set_shader_parameter("folhas_tex", _t("Ground037", "color"))
			t.set_shader_parameter("folhas_nrm", _t("Ground037", "normal"))
			t.set_shader_parameter("trilha_tex", _t("Ground076", "color"))
			t.set_shader_parameter("trilha_nrm", _t("Ground076", "normal"))
			t.set_shader_parameter("tint_musgo", Color(0.85, 0.95, 0.8))
			t.set_shader_parameter("tint_folhas", Color(0.75, 0.8, 0.6))
			t.set_shader_parameter("tint_trilha", Color(0.72, 0.6, 0.5))
			m = t
		"concreto":
			m = superficie("Rock030", {"triplanar": true, "tri_size": 2.0, "tint": Color(0.75, 0.76, 0.74), "moss_amount": 0.4, "moss_size": 1.2, "moss_tint": Color(0.35, 0.42, 0.25)})
		"terra":
			m = superficie("Ground106", {"triplanar": true, "tri_size": 1.5, "tint": Color(0.4, 0.33, 0.27)})
		"agua":
			var a := ShaderMaterial.new()
			a.shader = AGUA
			m = a
		"copa":
			m = folha("copa_galho", Color(0.78, 0.9, 0.72), {"vento": 0.12, "vento_vel": 0.9, "translucidez": 0.5})
		"copa_escura":
			m = folha("copa_galho", Color(0.5, 0.66, 0.5), {"vento": 0.1, "vento_vel": 0.8, "translucidez": 0.35})
		"monstera":
			m = folha("monstera", Color(1.1, 1.15, 1.0), {"vento": 0.05, "translucidez": 0.4})
		"bananeira":
			m = folha("bananeira", Color(0.95, 1.0, 0.9), {"vento": 0.12, "translucidez": 0.6})
		"samambaia":
			m = folha("samambaia", Color(0.9, 1.0, 0.85), {"vento": 0.05, "translucidez": 0.5})
		"capim":
			m = folha("capim", Color(0.85, 0.95, 0.75), {"vento": 0.08, "corte": 0.35})
		"hera":
			m = folha("hera", Color(0.85, 0.95, 0.8), {"vento": 0.15, "vento_vel": 0.7, "translucidez": 0.4})
		"cipo":
			m = superficie("Bark014", {"tint": Color(0.5, 0.42, 0.32), "uv_scale": Vector2(1, 3)})
		"caule":
			m = superficie("Bark014", {"tint": Color(0.55, 0.62, 0.38), "uv_scale": Vector2(1, 2), "normal_strength": 0.4})
		"raio_azul":
			var g := StandardMaterial3D.new()
			g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			g.albedo_color = Color(0.6, 0.95, 1.0)
			g.emission_enabled = true
			g.emission = Color(0.4, 0.85, 1.0)
			g.emission_energy_multiplier = 4.0
			m = g
		_:
			m = StandardMaterial3D.new()
	_mats[key] = m
	return m


# ================================================================ malhas base

static func _mi(parent: Node3D, mesh: Mesh, m: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi


## Tubo varrido ao longo de pontos. Em cada ponto: raio lateral (a) e raio
## "para cima" (b) da seção elíptica; ruído radial para parecer orgânico.
## uv_v_scale: metros por repetição da foto ao longo do tubo.
static func sweep(pts: PackedVector3Array, ra: PackedFloat32Array, rb: PackedFloat32Array, sides: int = 12, noise_amp: float = 0.0, seed: int = 0, uv_rep_u: float = 1.0, uv_m_v: float = 2.0, caps: bool = false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := pts.size()
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.9
	var ref_up := Vector3.UP
	var acc := 0.0
	var rings: Array = []
	for i in n:
		var fwd: Vector3
		if i == 0:
			fwd = (pts[1] - pts[0]).normalized()
		elif i == n - 1:
			fwd = (pts[n - 1] - pts[n - 2]).normalized()
		else:
			fwd = (pts[i + 1] - pts[i - 1]).normalized()
		if abs(fwd.dot(ref_up)) > 0.95:
			ref_up = Vector3.FORWARD
		var side := fwd.cross(ref_up).normalized()
		var up := side.cross(fwd).normalized()
		ref_up = up
		if i > 0:
			acc += pts[i].distance_to(pts[i - 1])
		var ring: Array = []
		for s in sides + 1:
			var ang := TAU * float(s) / sides
			var d := side * cos(ang) * ra[i] + up * sin(ang) * rb[i]
			var nn := 1.0
			if noise_amp > 0.0:
				nn += noise_amp * noise.get_noise_3d(cos(ang) * 1.5 + i * 0.0, sin(ang) * 1.5, acc * 0.8)
			var p := pts[i] + d * nn
			var nrm := (side * cos(ang) * rb[i] + up * sin(ang) * ra[i]).normalized()
			ring.append([p, nrm, Vector2(uv_rep_u * float(s) / sides, acc / uv_m_v)])
		rings.append(ring)
	for i in n - 1:
		for s in sides:
			var a: Array = rings[i][s]
			var b: Array = rings[i][s + 1]
			var c: Array = rings[i + 1][s + 1]
			var d: Array = rings[i + 1][s]
			for v in [a, d, c, a, c, b]:
				st.set_normal(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	if caps:
		for end in [0, n - 1]:
			var center := pts[end]
			var fwd2 := (pts[1] - pts[0]).normalized() if end == 0 else (pts[n - 1] - pts[n - 2]).normalized()
			var nrm2 := -fwd2 if end == 0 else fwd2
			for s in sides:
				var p0: Vector3 = rings[end][s][0]
				var p1: Vector3 = rings[end][s + 1][0]
				var tri := [center, p0, p1] if end != 0 else [center, p1, p0]
				for v in tri:
					st.set_normal(nrm2)
					st.set_uv(Vector2(0.5, 0.5))
					st.add_vertex(v)
	st.generate_tangents()
	return st.commit()


## Disco (tampa) com UV radial: a foto TreeEnd ocupa o círculo inteiro.
static func disco(center: Vector3, normal: Vector3, ra: float, rb: float, sides: int = 16, noise_amp: float = 0.06, seed: int = 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ref := Vector3.UP if abs(normal.dot(Vector3.UP)) < 0.9 else Vector3.FORWARD
	var side := normal.cross(ref).normalized()
	var up := side.cross(normal).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts: Array = []
	for s in sides:
		var ang := TAU * s / sides
		var k := 1.0 + rng.randf_range(-noise_amp, noise_amp)
		pts.append([center + (side * cos(ang) * ra + up * sin(ang) * rb) * k, Vector2(0.5 + cos(ang) * 0.43 * k, 0.5 - sin(ang) * 0.43 * k)])
	for s in sides:
		var a: Array = pts[s]
		var b: Array = pts[(s + 1) % sides]
		for v in [[center, Vector2(0.5, 0.5)], b, a]:
			st.set_normal(normal)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	st.generate_tangents()
	return st.commit()


## Caixa de cantos arredondados/chanfrados (segs baixo = chanfro).
## jitter deforma os vértices (pedra); 0 deixa reta (ruína, ferro).
static func caixa_chanfrada(size: Vector3, raio: float, segs: int = 2, jitter: float = 0.0, seed: int = 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := size * 0.5
	var inner := (half - Vector3.ONE * raio).max(Vector3.ZERO)
	var res := segs * 2 + 2
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 0.6
	var faces := [
		[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD],
		[Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT],
		[Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT],
	]
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[2]
		var v: Vector3 = f[1]
		var grid: Array = []
		for j in res + 1:
			var row: Array = []
			for i in res + 1:
				var su := -1.0 + 2.0 * i / res
				var sv := -1.0 + 2.0 * j / res
				# Concentra os vértices nas bordas (miolo plano e chanfro fino).
				su = sign(su) * pow(abs(su), 0.35)
				sv = sign(sv) * pow(abs(sv), 0.35)
				var cube := nrm + u * su + v * sv
				var p := cube * half
				var cl := p.clamp(-inner, inner)
				var dir := (p - cl)
				var nn := dir.normalized() if dir.length() > 0.0001 else nrm
				var q := cl + nn * raio
				if jitter > 0.0:
					q += nn * jitter * noise.get_noise_3dv(q * 1.3)
				row.append([q, nn])
			grid.append(row)
		for j in res:
			for i in res:
				var a: Array = grid[j][i]
				var b: Array = grid[j][i + 1]
				var c: Array = grid[j + 1][i + 1]
				var d: Array = grid[j + 1][i]
				for vv in [a, b, c, a, c, d]:
					st.set_normal(vv[1])
					st.set_uv(Vector2.ZERO)
					st.add_vertex(vv[0])
	if jitter > 0.0:
		st.generate_normals()
	return st.commit()


## Folha dobrada: retângulo subdividido, arqueado ao longo do comprimento
## e com a nervura central elevada (vinco em V). UV.y = 0 na ponta.
static func folha_mesh(largura: float, comp: float, arco: float = 0.35, vinco: float = 0.12, segs: int = 7) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := [-1.0, 0.0, 1.0]
	var grid: Array = []
	for j in segs + 1:
		var t := float(j) / segs
		var ang := arco * t * t * 2.0
		var along := Vector3(0, sin(ang), -cos(ang))
		var pos_c := Vector3.ZERO
		# integra o arco
		for k in j:
			var tk := float(k) / segs
			var ak := arco * tk * tk * 2.0
			pos_c += Vector3(0, sin(ak) * 1.0, -cos(ak)) * (comp / segs)
		var row: Array = []
		for c in cols:
			var w: float = largura * 0.5 * c
			var lift: float = vinco * largura * (1.0 - abs(c)) * sin(PI * clamp(t * 1.1, 0.0, 1.0))
			var p: Vector3 = pos_c + Vector3(w, 0, 0) + Vector3(0, cos(ang), sin(ang)) * lift
			row.append([p, Vector2(0.5 + 0.5 * c, 1.0 - t)])
		grid.append(row)
	for j in segs:
		for i in 2:
			var a: Array = grid[j][i]
			var b: Array = grid[j][i + 1]
			var c2: Array = grid[j + 1][i + 1]
			var d: Array = grid[j + 1][i]
			for vv in [a, b, c2, a, c2, d]:
				st.set_uv(vv[1])
				st.add_vertex(vv[0])
	st.generate_normals()
	return st.commit()


## Cartão simples (galho da copa, capim): quadrado vertical, base embaixo.
static func cartao(largura: float, altura: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := largura * 0.5
	var vs := [[Vector3(-w, 0, 0), Vector2(0, 1)], [Vector3(w, 0, 0), Vector2(1, 1)], [Vector3(w, altura, 0), Vector2(1, 0)], [Vector3(-w, altura, 0), Vector2(0, 0)]]
	for idx in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.BACK)
		st.set_uv(vs[idx][1])
		st.add_vertex(vs[idx][0])
	return st.commit()


static func _solid(parent: Node3D, shape: Shape3D, xf: Transform3D) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	body.transform = xf
	parent.add_child(body)
	return body


static func solid_cylinder(parent: Node3D, base: Vector3, radius: float, height: float) -> StaticBody3D:
	var c := CylinderShape3D.new()
	c.radius = radius
	c.height = height
	return _solid(parent, c, Transform3D(Basis(), base + Vector3(0, height * 0.5, 0)))


# ================================================================ lotes

## Junta as cópias de folhas, cartões e caules em MultiMesh por material e
## por pedaço do mapa (40 m): milhares de folhas viram poucas chamadas.
class Lote:
	extends RefCounted
	var itens: Dictionary = {}
	var cell := 40.0

	func add(mesh: Mesh, m: Material, xf: Transform3D, sombra: bool = true) -> void:
		var c := Vector2i(floori(xf.origin.x / cell), floori(xf.origin.z / cell))
		var key := "%d_%d_%d_%d_%d" % [mesh.get_instance_id(), m.get_instance_id(), c.x, c.y, int(sombra)]
		if not itens.has(key):
			itens[key] = {"mesh": mesh, "mat": m, "xf": [], "sombra": sombra}
		(itens[key]["xf"] as Array).append(xf)

	func build(parent: Node3D) -> void:
		var root := Node3D.new()
		root.name = "Vegetacao"
		root.set_meta("so_desenho", true)
		parent.add_child(root)
		for key in itens:
			var it: Dictionary = itens[key]
			var xfs: Array = it["xf"]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = it["mesh"]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = it["mat"]
			if not it["sombra"]:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
		itens.clear()


static var _meshes: Dictionary = {}


## Malhas compartilhadas (uma de cada no jogo todo).
static func malha(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	match key:
		"copa":
			m = cartao(3.4, 3.4)
		"copa_teto":
			m = cartao(4.5, 4.5)
		"hera":
			m = cartao(1.0, 1.0)
		"capim":
			m = cartao(0.9, 0.7)
		"monstera":
			m = folha_mesh(0.9, 0.95, 0.25, 0.1, 6)
		"bananeira":
			m = folha_mesh(0.7, 2.2, 0.6, 0.08, 8)
		"samambaia":
			m = folha_mesh(0.42, 1.3, 0.55, 0.06, 7)
		"palma":
			m = folha_mesh(1.0, 3.2, 0.55, 0.05, 8)
		"caule":
			var c := CylinderMesh.new()
			c.top_radius = 0.6
			c.bottom_radius = 1.0
			c.height = 1.0
			c.radial_segments = 5
			c.rings = 1
			# base em y = 0
			var st := SurfaceTool.new()
			st.append_from(c, 0, Transform3D(Basis(), Vector3(0, 0.5, 0)))
			m = st.commit()
	_meshes[key] = m
	return m


## Junta várias malhas (mesmo material) numa só.
static func juntar(meshes: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for mm in meshes:
		st.append_from(mm, 0, Transform3D.IDENTITY)
	return st.commit()


## Caule reto de a até b (raio na base), pela malha compartilhada.
static func _caule_xf(a: Vector3, b: Vector3, raio: float) -> Transform3D:
	var up := b - a
	var L := up.length()
	var y := up / maxf(L, 0.001)
	var x := y.cross(Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	return Transform3D(Basis(x * raio, y * L, z * raio), a)


static func _xf(pos: Vector3, rot: Vector3, escala: Vector3 = Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot).scaled(escala), pos)


# ================================================================ árvores

## Árvore emergente da selva: tronco alto e torto, raízes tabulares
## (sapopemas), galhos no alto, copa de cartões de galho e cipós pendurados.
## Casca numa malha só; folhas e cipós vão para o lote.
static func arvore(parent: Node3D, lote: Lote, pos: Vector3, altura: float = 16.0, raio: float = 0.7, seed: int = 0, cipos: int = 3, colide: bool = true) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var t := Node3D.new()
	t.name = "Arvore"
	t.position = pos
	t.rotation.y = rng.randf() * TAU
	parent.add_child(t)
	var partes: Array = []
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * altura * 0.05
	var segs := 16
	for i in segs + 1:
		var f := float(i) / segs
		pts.append(Vector3(0, -0.4 + altura * f, 0) + lean * f * f + Vector3(sin(f * 5.0 + seed) * 0.25, 0, cos(f * 4.0 + seed) * 0.2) * f)
		ra.append(raio * (1.0 - 0.45 * f) * (1.0 + 0.8 * exp(-f * 14.0)))
	partes.append(sweep(pts, ra, ra, 14, 0.12, seed, round(TAU * raio / 1.2), 1.6))
	var nfins := rng.randi_range(4, 6)
	for k in nfins:
		var ang := TAU * k / nfins + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var h0 := rng.randf_range(1.6, 3.2) * raio / 0.7
		var dist := rng.randf_range(1.6, 2.6) * raio / 0.7
		var fp := PackedVector3Array()
		var fa := PackedFloat32Array()
		var fb := PackedFloat32Array()
		var swirl := dir.cross(Vector3.UP) * rng.randf_range(-0.6, 0.6)
		for j in 9:
			var s := float(j) / 8.0
			var hh := h0 * pow(1.0 - s, 2.2) + 0.05
			var c := dir * (raio * 0.6 + dist * s) + swirl * s * s
			fp.append(c + Vector3(0, hh * 0.5 - 0.15, 0))
			fa.append(0.16 * raio / 0.7 * (1.0 - 0.4 * s))
			fb.append(hh * 0.5 + 0.12)
		partes.append(sweep(fp, fa, fb, 8, 0.08, seed + k, 1.0, 1.2))
	var top := pts[segs]
	var copa_pts: Array = [top + Vector3(0, 0.5, 0)]
	for k in rng.randi_range(3, 5):
		var ang := TAU * k / 4.0 + rng.randf_range(-0.4, 0.4)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var base := pts[segs - rng.randi_range(1, 3)]
		var L := rng.randf_range(3.0, 5.0) * altura / 16.0
		var bp := PackedVector3Array([base, base + dir * L * 0.5 + Vector3(0, L * 0.45, 0), base + dir * L + Vector3(0, L * 0.6, 0)])
		var br := PackedFloat32Array([raio * 0.38, raio * 0.25, raio * 0.12])
		partes.append(sweep(bp, br, br, 8, 0.05, seed + 10 + k, 2.0, 1.2))
		copa_pts.append(bp[2])
	var casca := _mi(t, juntar(partes), mat("casca"))
	casca.name = "Casca"
	var gxf := t.transform
	for cp in copa_pts:
		for k in 14:
			var off := Vector3(rng.randf_range(-1.6, 1.6), rng.randf_range(-0.6, 1.0), rng.randf_range(-1.6, 1.6))
			var xf := _xf(cp + off - Vector3(0, 1.0, 0), Vector3(rng.randf_range(-1.1, 0.2), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)), Vector3.ONE * rng.randf_range(0.8, 1.3))
			lote.add(malha("copa"), mat("copa") if k % 3 else mat("copa_escura"), gxf * xf)
	for k in cipos:
		var cp: Vector3 = copa_pts[rng.randi_range(0, copa_pts.size() - 1)]
		var len := rng.randf_range(5.0, maxf(5.5, cp.y - 1.5))
		var xf := _xf(cp + Vector3(rng.randf_range(-1, 1), -len - 0.5, rng.randf_range(-1, 1)), Vector3(0, rng.randf() * TAU, 0), Vector3(1.0, len, 1.0))
		lote.add(malha("hera"), mat("hera"), gxf * xf, false)
	if colide:
		solid_cylinder(t, Vector3.ZERO, raio * 1.25, 4.0)
	return t


## Palmeira fina (açaí): estipe liso e coroa de folhas longas.
static func palmeira(parent: Node3D, lote: Lote, pos: Vector3, altura: float = 9.0, seed: int = 0, colide: bool = true) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var bend := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * altura * 0.08
	for i in 9:
		var f := i / 8.0
		pts.append(pos + Vector3(0, altura * f, 0) + bend * f * f)
		ra.append(0.14 * (1.0 - 0.3 * f))
	_mi(parent, sweep(pts, ra, ra, 8, 0.03, seed, 1.0, 0.8), mat("casca_clara"))
	for k in 9:
		lote.add(malha("palma"), mat("samambaia"), _xf(pts[8], Vector3(rng.randf_range(-0.5, 0.1), TAU * k / 9.0 + rng.randf_range(-0.2, 0.2), 0)))
	if colide:
		solid_cylinder(parent, pos, 0.25, 3.0)


# ================================================================ plantas

static func monstera(lote: Lote, pos: Vector3, escala: float = 1.0, seed: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in rng.randi_range(5, 8):
		var ang := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		var dir := Vector3(cos(ang), 0, sin(ang))
		var L := rng.randf_range(0.6, 1.1) * escala
		var tip := pos + dir * L * 0.6 + Vector3(0, L, 0)
		lote.add(malha("caule"), mat("caule"), _caule_xf(pos, tip, 0.025 * escala), false)
		lote.add(malha("monstera"), mat("monstera"), _xf(tip, Vector3(rng.randf_range(-0.6, -0.1), -ang - PI * 0.5, rng.randf_range(-0.3, 0.3)), Vector3.ONE * escala))


static func bananeira(parent: Node3D, lote: Lote, pos: Vector3, altura: float = 3.0, seed: int = 0, colide: bool = true) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var top := pos + Vector3(rng.randf_range(-0.2, 0.2), altura, rng.randf_range(-0.2, 0.2))
	lote.add(malha("caule"), mat("caule"), _caule_xf(pos, top, 0.17))
	for k in 7:
		lote.add(malha("bananeira"), mat("bananeira"), _xf(top - Vector3(0, rng.randf_range(0, 0.3), 0), Vector3(rng.randf_range(-0.9, -0.3), TAU * k / 7.0 + rng.randf_range(-0.3, 0.3), rng.randf_range(-0.2, 0.2))))
	if colide:
		solid_cylinder(parent, pos, 0.22, 2.0)


static func samambaia(lote: Lote, pos: Vector3, escala: float = 1.0, seed: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in 12:
		lote.add(malha("samambaia"), mat("samambaia"), _xf(pos + Vector3(0, 0.05, 0), Vector3(rng.randf_range(-1.1, -0.5), TAU * k / 12.0 + rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)), Vector3.ONE * escala), escala > 0.9)


static func capim(lote: Lote, pos: Vector3, escala: float = 1.0, seed: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in 3:
		lote.add(malha("capim"), mat("capim"), _xf(pos, Vector3(0, PI * k / 3.0 + rng.randf_range(-0.2, 0.2), 0), Vector3.ONE * escala), false)


## Teto de copa: cartões deitados lá no alto, filtram o sol em manchas.
static func copa_teto(lote: Lote, pos: Vector3, rng: RandomNumberGenerator) -> void:
	lote.add(malha("copa_teto"), mat("copa") if rng.randf() < 0.66 else mat("copa_escura"), _xf(pos, Vector3(-PI * 0.5 + rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))))


# ================================================================ pedras e ruínas

static func pedra(parent: Node3D, pos: Vector3, size: Vector3, seed: int = 0, colide: bool = true) -> MeshInstance3D:
	var mi := _mi(parent, caixa_chanfrada(size, min(size.x, min(size.y, size.z)) * 0.42, 3, min(size.x, size.z) * 0.18, seed), mat("pedra"), pos + Vector3(0, size.y * 0.4, 0))
	mi.rotation = Vector3(randf_range(-0.1, 0.1), float(seed) * 1.37, randf_range(-0.1, 0.1))
	if colide:
		var b := BoxShape3D.new()
		b.size = size * 0.85
		_solid(parent, b, mi.transform)
	return mi


## Arco de pedra (aduelas chanfradas em semicírculo) com dois pilares.
static func arco_ruina(parent: Node3D, center: Vector3, vao: float, altura_pilar: float, yaw: float = 0.0, quebrado: bool = false) -> Node3D:
	var t := Node3D.new()
	t.position = center
	t.rotation.y = yaw
	parent.add_child(t)
	var r := vao * 0.5 + 0.35
	for sx in [-1, 1]:
		bloco(t, Vector3(sx * r, altura_pilar * 0.5, 0), Vector3(0.8, altura_pilar, 0.9))
	var n := 9
	for k in n:
		if quebrado and k >= n - 3:
			continue
		var a := PI * (k + 0.5) / n
		var mi := _mi(t, caixa_chanfrada(Vector3(0.72, (PI * r) / n - 0.04, 0.9), 0.06, 1), mat("ruina"), Vector3(-cos(a) * r, altura_pilar + sin(a) * r, 0))
		mi.rotation.z = a - PI * 0.5
	return t


## Bloco de pedra lavrada da ruína (chanfro reto de 6 cm).
static func bloco(parent: Node3D, center: Vector3, size: Vector3, yaw: float = 0.0, colide: bool = true) -> MeshInstance3D:
	var mi := _mi(parent, caixa_chanfrada(size, 0.08, 1), mat("ruina"), center)
	mi.rotation.y = yaw
	if colide:
		var b := BoxShape3D.new()
		b.size = size
		_solid(parent, b, mi.transform)
	return mi


# ================================================================ troncos caídos

## Malha de meio tronco deitado no eixo X (de x0 a x1), com tampas.
## lado: -1 = metade de trás (corte na ponta x1), 1 = da frente (corte em x0).
static func meio_tronco(root: Node3D, x0: float, x1: float, raio: float, seed: int, corte_em: float, quente: bool) -> Node3D:
	var n := Node3D.new()
	root.add_child(n)
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var steps := 10
	for i in steps + 1:
		var x := lerpf(x0, x1, float(i) / steps)
		pts.append(Vector3(x, 0, sin(x * 0.25 + seed) * 0.15))
		ra.append(raio * (1.0 + 0.06 * sin(x * 0.9 + seed)))
	_mi(n, sweep(pts, ra, ra, 14, 0.1, seed, round(TAU * raio / 1.2), 1.6), mat("tronco_caido"))
	for end in [0, steps]:
		var c := pts[end]
		var nrm := Vector3.LEFT if end == 0 else Vector3.RIGHT
		var is_cut := absf(c.x - corte_em) < 0.01
		var m := mat("corte_quente") if (is_cut and quente) else mat("corte")
		_mi(n, disco(c, nrm, ra[end] * 0.98, ra[end] * 0.98, 18, 0.03 if is_cut else 0.1, seed + end), m)
	return n


## Torrão de raízes arrancadas na ponta do tronco caído (normal = para fora).
static func raizes_arrancadas(root: Node3D, center: Vector3, normal: Vector3, raio: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var side := normal.cross(Vector3.UP).normalized()
	# placa de terra (disco grosso, irregular)
	var placa := caixa_chanfrada(Vector3(0.5, raio * 3.4, raio * 3.0), 0.24, 3, 0.35, seed)
	var mi := _mi(root, placa, mat("terra"), center + normal * 0.3)
	# o tronco deita no eixo X: a placa fina já fica de frente para a ponta
	for k in 14:
		var ang := TAU * k / 14.0 + rng.randf_range(-0.2, 0.2)
		var d := (side * cos(ang) + Vector3.UP * sin(ang) * 0.9)
		var r0 := raio * rng.randf_range(0.4, 0.9)
		var L := raio * rng.randf_range(1.2, 2.2)
		var pts := PackedVector3Array([center + d * r0, center + d * (r0 + L * 0.5) + normal * rng.randf_range(0.2, 0.6), center + d * (r0 + L) + normal * rng.randf_range(0.4, 1.0) - Vector3(0, 0.3, 0)])
		var rr := PackedFloat32Array([0.12, 0.07, 0.02])
		_mi(root, sweep(pts, rr, rr, 6, 0.1, seed + k), mat("tronco_caido"))


## Samambaias por cima (como nós próprios: o tronco se mexe ao ser cortado).
static func folhas_no_tronco(root: Node3D, x0: float, x1: float, raio: float, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	for k in 3:
		var base := Vector3(rng.randf_range(x0 + 0.5, x1 - 0.5), raio * 0.8, rng.randf_range(-0.2, 0.2))
		for j in 9:
			var mi := _mi(root, malha("samambaia"), mat("samambaia"), base)
			mi.rotation = Vector3(rng.randf_range(-1.1, -0.5), TAU * j / 9.0, 0)
			mi.scale = Vector3.ONE * 0.6
	# galho quebrado
	var x := rng.randf_range(x0 + 1.0, x1 - 1.0)
	var bp := PackedVector3Array([Vector3(x, raio * 0.6, 0), Vector3(x + 0.3, raio + 0.6, -0.3), Vector3(x + 0.4, raio + 1.1, -0.6)])
	var br := PackedFloat32Array([0.14, 0.09, 0.05])
	_mi(root, sweep(bp, br, br, 6, 0.05, seed), mat("tronco_caido"))


# ================================================================ caixa de ferro

## Caixa de contenção de ferro rebitado (2,6 x 2,8 x 2,6 m) com visor de
## grades na frente (-Z local), faixas de reforço, correntes e cadeados.
static func caixa_ferro(parent: Node3D, pos: Vector3, yaw: float = 0.0) -> Node3D:
	var t := Node3D.new()
	t.name = "CaixaDeFerro"
	t.position = pos
	t.rotation.y = yaw
	parent.add_child(t)
	var W := 2.6
	var H := 2.8
	var D := 2.6
	var ferro := mat("ferro")
	var escuro := mat("ferro_escuro")
	var p := 0.14  # espessura da chapa
	# base de concreto chanfrada
	_mi(t, caixa_chanfrada(Vector3(W + 0.8, 0.35, D + 0.8), 0.1, 1), mat("concreto"), Vector3(0, 0.17, 0))
	var y0 := 0.35
	# fundo, laterais e tampo
	_mi(t, caixa_chanfrada(Vector3(W, H, p), 0.05, 1), ferro, Vector3(0, y0 + H * 0.5, D * 0.5 - p * 0.5))
	_mi(t, caixa_chanfrada(Vector3(p, H, D), 0.05, 1), ferro, Vector3(-W * 0.5 + p * 0.5, y0 + H * 0.5, 0))
	_mi(t, caixa_chanfrada(Vector3(p, H, D), 0.05, 1), ferro, Vector3(W * 0.5 - p * 0.5, y0 + H * 0.5, 0))
	_mi(t, caixa_chanfrada(Vector3(W + 0.1, p * 1.4, D + 0.1), 0.06, 1), ferro, Vector3(0, y0 + H + p * 0.5, 0))
	# tampo com quinas inclinadas (chanfro grande)
	_mi(t, caixa_chanfrada(Vector3(W - 0.5, 0.3, D - 0.5), 0.14, 1), escuro, Vector3(0, y0 + H + p + 0.12, 0))
	# frente: porta com visor (abertura 1,1 x 0,45 m na altura do rosto)
	var porta := Node3D.new()
	porta.name = "Porta"
	porta.position = Vector3(-W * 0.5, y0, -D * 0.5 + p * 0.5)
	t.add_child(porta)
	var vy := 1.55
	var vw := 1.1
	var vh := 0.45
	_mi(porta, caixa_chanfrada(Vector3(W, vy - vh * 0.5, p), 0.05, 1), ferro, Vector3(W * 0.5, (vy - vh * 0.5) * 0.5, 0))
	var topo := H - (vy + vh * 0.5)
	_mi(porta, caixa_chanfrada(Vector3(W, topo, p), 0.05, 1), ferro, Vector3(W * 0.5, vy + vh * 0.5 + topo * 0.5, 0))
	var lado := (W - vw) * 0.5
	_mi(porta, caixa_chanfrada(Vector3(lado, vh, p), 0.03, 1), ferro, Vector3(lado * 0.5, vy, 0))
	_mi(porta, caixa_chanfrada(Vector3(lado, vh, p), 0.03, 1), ferro, Vector3(W - lado * 0.5, vy, 0))
	var bar := CylinderMesh.new()
	bar.top_radius = 0.035
	bar.bottom_radius = 0.035
	bar.height = vh + 0.06
	bar.radial_segments = 8
	for k in 6:
		_mi(porta, bar, escuro, Vector3(lado + vw * (k + 0.5) / 6.0, vy, 0))
	# faixas de reforço com rebites (em volta da caixa e em X na porta)
	var faixa := caixa_chanfrada(Vector3(W + 0.06, 0.16, D + 0.06), 0.04, 1)
	for fy in [0.25, H - 0.25]:
		_mi(t, faixa, escuro, Vector3(0, y0 + fy, 0))
	var diag := sqrt(pow(W, 2.0) + pow(vy - vh * 0.5 - 0.3, 2.0))
	for s in [-1, 1]:
		var d := _mi(porta, caixa_chanfrada(Vector3(diag, 0.14, 0.06), 0.03, 1), escuro, Vector3(W * 0.5, (vy - vh * 0.5) * 0.5, -p * 0.5 - 0.03))
		d.rotation.z = s * atan2(vy - vh * 0.5 - 0.3, W)
	var rebite := SphereMesh.new()
	rebite.radius = 0.035
	rebite.height = 0.04
	rebite.radial_segments = 8
	rebite.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = rebite
	var xfs: Array = []
	for fy in [0.25, H - 0.25]:
		for i in 9:
			var x := -W * 0.5 + 0.15 + (W - 0.3) * i / 8.0
			xfs.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(x, y0 + fy, -D * 0.5 - 0.04)))
			xfs.append(Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3(-W * 0.5 - 0.04, y0 + fy, x)))
			xfs.append(Transform3D(Basis(Vector3.FORWARD, -PI * 0.5), Vector3(W * 0.5 + 0.04, y0 + fy, x)))
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = escuro
	t.add_child(mmi)
	# dobradiças à esquerda e trinco à direita
	var dob := CylinderMesh.new()
	dob.top_radius = 0.07
	dob.bottom_radius = 0.07
	dob.height = 0.45
	for hy in [0.7, H - 0.7]:
		_mi(t, dob, escuro, Vector3(-W * 0.5 - 0.02, y0 + hy, -D * 0.5 - 0.02))
	# correntes cruzadas na frente presas em estacas, com cadeado (tudo no
	# nó "Trava", que cai quando o Feixe corta o cadeado)
	var trava := Node3D.new()
	trava.name = "Trava"
	t.add_child(trava)
	corrente(trava, Vector3(-W * 0.5 - 0.9, 0.2, -D * 0.5 - 0.7), Vector3(0.15, y0 + 1.05, -D * 0.5 - 0.12), 0.45)
	corrente(trava, Vector3(W * 0.5 + 0.9, 0.2, -D * 0.5 - 0.7), Vector3(-0.15, y0 + 1.05, -D * 0.5 - 0.12), 0.45)
	corrente(trava, Vector3(-W * 0.5 - 0.9, 0.2, -D * 0.5 - 0.7), Vector3(W * 0.5 + 0.9, 0.2, -D * 0.5 - 0.7), 0.1, Vector3(0, y0 + 2.2, -D * 0.5 - 0.15))
	for sx in [-1, 1]:
		var est := caixa_chanfrada(Vector3(0.18, 0.7, 0.18), 0.04, 1)
		_mi(trava, est, escuro, Vector3(sx * (W * 0.5 + 0.9), 0.2, -D * 0.5 - 0.7))
	cadeado(trava, Vector3(0, y0 + 0.95, -D * 0.5 - 0.2))
	return t


## Corrente de elos (toro) entre a e b, com barriga (sag) ou passando por "via".
static func corrente(parent: Node3D, a: Vector3, b: Vector3, sag: float = 0.3, via: Vector3 = Vector3.INF) -> void:
	var elo := TorusMesh.new()
	elo.inner_radius = 0.035
	elo.outer_radius = 0.075
	elo.rings = 10
	elo.ring_segments = 5
	var pts: Array = []
	var n := 40
	for i in n + 1:
		var f := float(i) / n
		var p: Vector3
		if via != Vector3.INF:
			p = a.lerp(via, f).lerp(via.lerp(b, f), f)
		else:
			p = a.lerp(b, f) - Vector3(0, sag * 4.0 * f * (1.0 - f), 0)
		pts.append(p)
	var total := 0.0
	for i in n:
		total += (pts[i + 1] as Vector3).distance_to(pts[i])
	var count := int(total / 0.11)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = elo
	mm.instance_count = count
	var seg := 0
	var acc := 0.0
	for k in count:
		var target := k * 0.11
		while seg < n - 1 and acc + (pts[seg + 1] as Vector3).distance_to(pts[seg]) < target:
			acc += (pts[seg + 1] as Vector3).distance_to(pts[seg])
			seg += 1
		var p0: Vector3 = pts[seg]
		var p1: Vector3 = pts[seg + 1]
		var f2 := clampf((target - acc) / maxf(p0.distance_to(p1), 0.001), 0.0, 1.0)
		var pos := p0.lerp(p1, f2)
		var fwd := (p1 - p0).normalized()
		var side := fwd.cross(Vector3.UP).normalized()
		if side.length() < 0.1:
			side = Vector3.RIGHT
		var up := side.cross(fwd)
		var bas := Basis(fwd, up, side) if k % 2 == 0 else Basis(fwd, side, -up)
		mm.set_instance_transform(k, Transform3D(bas, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat("ferro_escuro")
	parent.add_child(mmi)


static func cadeado(parent: Node3D, pos: Vector3) -> void:
	var corpo := _mi(parent, caixa_chanfrada(Vector3(0.32, 0.36, 0.14), 0.05, 1), mat("ferro_escuro"), pos)
	corpo.name = "Cadeado"
	var arco := TorusMesh.new()
	arco.inner_radius = 0.09
	arco.outer_radius = 0.13
	var mi := _mi(parent, arco, mat("ferro_escuro"), pos + Vector3(0, 0.2, 0))
	mi.rotation.x = PI * 0.5
	# luz vermelha de trava
	var led := SphereMesh.new()
	led.radius = 0.03
	led.height = 0.06
	var lm := StandardMaterial3D.new()
	lm.emission_enabled = true
	lm.emission = Color(1, 0.15, 0.1)
	lm.emission_energy_multiplier = 4.0
	lm.albedo_color = Color(1, 0.2, 0.1)
	_mi(parent, led, lm, pos + Vector3(0, -0.06, -0.08))


## Arcos elétricos em zigue-zague (escapando da caixa pela fresta).
static func raio_eletrico(parent: Node3D, a: Vector3, b: Vector3, seed: int, largura: float = 0.025) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var pts := PackedVector3Array()
	var ra := PackedFloat32Array()
	var n := 10
	for i in n + 1:
		var f := float(i) / n
		var j := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.18 * sin(PI * f)
		pts.append(a.lerp(b, f) + j)
		ra.append(largura * (1.0 - 0.5 * f))
	return _mi(parent, sweep(pts, ra, ra, 4), mat("raio_azul"))
