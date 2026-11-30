class_name AvisoChao
extends Node3D
## Aviso pintado no chão antes de um ataque do chefe (telegrafia): a forma
## inteira aparece clara e um preenchimento mais forte cresce até ela ficar
## cheia, que é o momento do golpe. Formas: disco, anel, setor e faixa.
## Frente da forma = -Z local (o nó é girado para a direção do ataque).

const ALTURA := 0.05

var _base: MeshInstance3D
var _fill: MeshInstance3D
var _edge: MeshInstance3D
var _kind := ""
var _color := Color.RED
var _t := 0.0
var progress := 0.0


static func disco(parent: Node, center: Vector3, r: float, color: Color) -> AvisoChao:
	var a := _make(parent, center, Vector3.FORWARD, color, "disco")
	a._build(_sector_mesh(r, 0.0, 360.0), _ring_mesh(r - 0.18, r, 0.0, 360.0))
	return a


static func anel(parent: Node, center: Vector3, r_in: float, r_out: float, color: Color) -> AvisoChao:
	var a := _make(parent, center, Vector3.FORWARD, color, "anel")
	a._build(_ring_mesh(r_in, r_out, 0.0, 360.0), _ring_mesh(r_out - 0.12, r_out, 0.0, 360.0))
	return a


static func setor(parent: Node, origin: Vector3, dir: Vector3, r: float, arc_deg: float, color: Color) -> AvisoChao:
	var a := _make(parent, origin, dir, color, "setor")
	a._build(_sector_mesh(r, -arc_deg * 0.5, arc_deg * 0.5), _ring_mesh(r - 0.18, r, -arc_deg * 0.5, arc_deg * 0.5))
	return a


static func faixa(parent: Node, origin: Vector3, dir: Vector3, length: float, width: float, color: Color) -> AvisoChao:
	var a := _make(parent, origin, dir, color, "faixa")
	a._build(_rect_mesh(length, width), _rect_mesh(0.2, width, length - 0.2))
	return a


static func _make(parent: Node, pos: Vector3, dir: Vector3, color: Color, kind: String) -> AvisoChao:
	var a := AvisoChao.new()
	a._kind = kind
	a._color = color
	parent.add_child(a)
	a.global_position = Vector3(pos.x, pos.y + ALTURA, pos.z)
	var d := Vector3(dir.x, 0, dir.z)
	if d.length() > 0.01:
		a.rotation.y = atan2(-d.x, -d.z)
	return a


func _build(shape: Mesh, edge: Mesh) -> void:
	_base = _mi(shape, 0.16)
	_fill = _mi(shape, 0.42)
	_edge = _mi(edge, 0.85)
	_fill.scale = Vector3(0.001, 1, 0.001)
	set_progress(0.0)


func _mi(mesh: Mesh, alpha: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(_color.r, _color.g, _color.b, alpha)
	m.no_depth_test = false
	m.render_priority = 2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func set_progress(f: float) -> void:
	progress = clampf(f, 0.0, 1.0)
	var k := maxf(progress, 0.001)
	if _kind == "faixa":
		_fill.scale = Vector3(1, 1, k)
	elif _kind == "anel":
		_fill.scale = Vector3.ONE
		(_fill.material_override as StandardMaterial3D).albedo_color.a = 0.1 + 0.5 * progress
	else:
		_fill.scale = Vector3(k, 1, k)


func _process(delta: float) -> void:
	_t += delta
	# A borda pisca mais rápido perto do golpe.
	var speed := lerpf(6.0, 22.0, progress)
	var a := 0.55 + 0.4 * sin(_t * speed)
	(_edge.material_override as StandardMaterial3D).albedo_color.a = a


func fade_out(seconds: float = 0.2) -> void:
	set_process(false)
	var tw := create_tween()
	for mi in [_base, _fill, _edge]:
		tw.parallel().tween_property((mi as MeshInstance3D).material_override, "albedo_color:a", 0.0, seconds)
	tw.tween_callback(queue_free)


# ---------------------------------------------------------------- malhas

## Setor (ou disco) no plano XZ, de a0 a a1 graus, com 0° = -Z.
static func _sector_mesh(r: float, a0: float, a1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(8, int(absf(a1 - a0) / 6.0))
	for i in n:
		var t0 := deg_to_rad(lerpf(a0, a1, float(i) / n))
		var t1 := deg_to_rad(lerpf(a0, a1, float(i + 1) / n))
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(-sin(t1), 0, -cos(t1)) * r)
		st.add_vertex(Vector3(-sin(t0), 0, -cos(t0)) * r)
	return st.commit()


static func _ring_mesh(r0: float, r1: float, a0: float, a1: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(12, int(absf(a1 - a0) / 4.0))
	for i in n:
		var t0 := deg_to_rad(lerpf(a0, a1, float(i) / n))
		var t1 := deg_to_rad(lerpf(a0, a1, float(i + 1) / n))
		var d0 := Vector3(-sin(t0), 0, -cos(t0))
		var d1 := Vector3(-sin(t1), 0, -cos(t1))
		st.set_normal(Vector3.UP)
		for p in [d0 * r0, d1 * r1, d0 * r1, d0 * r0, d1 * r0, d1 * r1]:
			st.add_vertex(p)
	return st.commit()


## Retângulo de "length" para a frente (-Z) a partir da origem, largura "width".
static func _rect_mesh(length: float, width: float, start: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := width * 0.5
	var a := Vector3(-w, 0, -start)
	var b := Vector3(w, 0, -start)
	var c := Vector3(w, 0, -start - length)
	var d := Vector3(-w, 0, -start - length)
	st.set_normal(Vector3.UP)
	for p in [a, c, b, a, d, c]:
		st.add_vertex(p)
	return st.commit()
