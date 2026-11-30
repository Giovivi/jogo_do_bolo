extends Node
## Autoload "Game": entradas, regras globais e utilidades compartilhadas.

const LAYER_WORLD := 1
const LAYER_HEROES := 2
const LAYER_ENEMIES := 4
const LAYER_GAPS := 8
const LAYER_WALKWAY := 16

## Heróis não colidem com o bloqueio dos vãos (os vãos são buracos de
## verdade: dá para pular, planar ou cair). Inimigos continuam bloqueados.
const MASK_HERO := LAYER_WORLD | LAYER_ENEMIES | LAYER_WALKWAY
const MASK_HERO_GLIDING := MASK_HERO

## Alcance vertical: golpes e cones curtos / tiros, laser e áreas grandes.
const REACH_MELEE := 1.5
const REACH_RANGED := 3.0
## Mira pela tela: folga (m) em volta do inimigo para o "ímã" da mira.
const AIM_MAGNET := 1.0
const LASER_RED := Color(1.0, 0.16, 0.1)
const MASK_ENEMY := LAYER_WORLD | LAYER_HEROES | LAYER_ENEMIES | LAYER_GAPS | LAYER_WALKWAY
const MASK_DRONE := LAYER_WORLD | LAYER_ENEMIES

var rules: GameRules = preload("res://data/regras.tres")

## Preenchidos pela cena principal.
var party: Party = null
var hud: Node = null
var camera: Camera3D = null
var world_root: Node3D = null

## Retângulos (x0, z0, x1, z1) dos vãos, no plano do chão.
var gaps: Array[Rect2] = []

## "hub" = a escola; "fase" = a missão escolhida (mission). Sobrevive ao recarregar a cena.
var mode: String = "hub"
## Missão escolhida na mesa do mapa: "posto_vigia", "selva" ou "fabrica" (chefe).
var mission: String = "posto_vigia"
## Progresso da campanha (sobrevive ao recarregar a cena, some ao fechar o jogo).
var progress: Dictionary = {"feixe": false, "mistral": false, "lab_open": false, "runs": 0}

var chests_opened: int = 0
var chests_total: int = 0
var run_time: float = 0.0
var run_finished: bool = false

var _hitstop_running: bool = false
var _flare_tex: ImageTexture = null



func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_inputs()


func mission_name() -> String:
	match mission:
		"selva":
			return "Selva do Igarapé"
		"fabrica":
			return "Fábrica Ômega"
	return "Posto Vigia-01"


## Chave do progresso por missão (melhor tempo, baús): a do Posto Vigia-01
## continua sem sufixo.
func mission_key(k: String) -> String:
	return k if mission == "posto_vigia" else "%s_%s" % [k, mission]


func reset_run() -> void:
	party = null
	hud = null
	camera = null
	world_root = null
	gaps.clear()
	chests_opened = 0
	chests_total = 0
	run_time = 0.0
	run_finished = false
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	if not run_finished and not get_tree().paused and party != null:
		run_time += delta


# ---------------------------------------------------------------- entradas

func _setup_inputs() -> void:
	_add_key("move_up", KEY_W)
	_add_key("move_down", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("move_up", KEY_UP)
	_add_key("move_down", KEY_DOWN)
	_add_key("move_left", KEY_LEFT)
	_add_key("move_right", KEY_RIGHT)
	_add_mouse("attack", MOUSE_BUTTON_LEFT)
	_add_mouse("free_action", MOUSE_BUTTON_RIGHT)
	_add_key("ability_1", KEY_Q)
	_add_key("ability_2", KEY_E)
	_add_key("special", KEY_R)
	_add_key("dash", KEY_SHIFT)
	_add_key("jump", KEY_SPACE)
	_add_key("switch_1", KEY_1)
	_add_key("switch_2", KEY_2)
	_add_key("switch_3", KEY_3)
	_add_key("switch_4", KEY_4)
	_add_key("switch_next", KEY_TAB)
	_add_key("interact", KEY_F)
	_add_key("pause", KEY_ESCAPE)
	_add_key("debug_restart", KEY_F5)
	_add_key("debug_rescue", KEY_F3)
	_add_key("confirm", KEY_ENTER)


func _ensure_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)


func _add_key(action: String, key: Key) -> void:
	_ensure_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	_ensure_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


# ---------------------------------------------------------------- mira

## Projeta o cursor no plano do chão (y = plane_y).
func mouse_ground_point(plane_y: float = 0.0) -> Vector3:
	if camera == null:
		return Vector3.ZERO
	var mouse := camera.get_viewport().get_mouse_position()
	var origin := camera.project_ray_origin(mouse)
	var dir := camera.project_ray_normal(mouse)
	if absf(dir.y) < 0.0001:
		return Vector3(origin.x, plane_y, origin.z)
	var t := (plane_y - origin.y) / dir.y
	return origin + dir * t


## Direções da tela projetadas no chão (WASD relativo à tela).
func screen_axes() -> Array[Vector3]:
	var fwd := Vector3.FORWARD
	var right := Vector3.RIGHT
	if camera != null:
		var b := camera.global_transform.basis
		fwd = -b.z
		fwd.y = 0.0
		fwd = fwd.normalized()
		right = b.x
		right.y = 0.0
		right = right.normalized()
	var out: Array[Vector3] = [fwd, right]
	return out


# ---------------------------------------------------------------- mundo

## Raio contra as paredes (camada 1). Retorna {} se não bater.
func raycast_world(from: Vector3, to: Vector3, mask: int = LAYER_WORLD) -> Dictionary:
	if world_root == null:
		return {}
	var space := world_root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.collide_with_areas = false
	return space.intersect_ray(q)


func has_line_of_sight(a: Vector3, b: Vector3) -> bool:
	var from := Vector3(a.x, a.y + 1.2, a.z)
	var to := Vector3(b.x, b.y + 1.2, b.z)
	return raycast_world(from, to).is_empty()


## O alvo está dentro do alcance vertical de quem ataca (pés em from_y)?
func vertical_ok(from_y: float, target: Actor, reach: float) -> bool:
	return absf(target.global_position.y + target.hover_offset - from_y) <= reach


func is_over_gap(pos: Vector3) -> bool:
	var p := Vector2(pos.x, pos.z)
	for r in gaps:
		if r.has_point(p):
			return true
	return false


## Há um vão logo à frente (até "ahead" metros) na direção dada?
func gap_ahead(pos: Vector3, dir: Vector3, ahead: float = 1.4) -> bool:
	if dir.length() < 0.01:
		return false
	var d := dir.normalized()
	var steps := 6
	for i in range(1, steps + 1):
		var probe := pos + d * (ahead * float(i) / float(steps))
		if is_over_gap(probe):
			return true
	return false


# ---------------------------------------------------------------- feedback

## Pausa no acerto. Sem argumento usa a duração padrão das regras.
func hitstop(seconds: float = -1.0) -> void:
	var t := rules.hitstop_seconds if seconds < 0.0 else seconds
	if _hitstop_running or t <= 0.0:
		return
	_hitstop_running = true
	Engine.time_scale = 0.05
	await get_tree().create_timer(t, true, false, true).timeout
	Engine.time_scale = 1.0
	_hitstop_running = false


## Tremor de câmera (respeita a opção screen_shake das regras).
func shake(amount: float, duration: float) -> void:
	if not rules.screen_shake or amount <= 0.0 or party == null or party.camera_rig == null:
		return
	party.camera_rig.add_shake(amount, duration)


## Pausa e tremor de um acerto (seção 3.6). Só o que o herói controlado
## faz, ou sofre, mexe com o tempo e a câmera; a IA nunca.
func impact_feedback(strength: int, source: Node, target: Node, killed: bool, info: Dictionary = {}) -> void:
	var s := clampi(strength, 0, 2)
	if Impact.from_player(source):
		var frames: int = Impact.HITSTOP_FRAMES[s]
		var sh: Array = Impact.SHAKE[s]
		if info.get("melee", false):
			var heavy := 1 if s >= Impact.STRONG else 0
			var ramp := minf(2.0, 1.0 + Impact.MELEE_COMBO_RAMP * float(info.get("combo", 0)))
			frames = roundi(Impact.MELEE_HITSTOP_FRAMES[heavy] * ramp)
			sh = Impact.MELEE_SHAKE[heavy]
		if killed:
			frames = maxi(frames, Impact.KILL_HITSTOP_FRAMES)
		if frames > 0:
			hitstop(float(frames) / 60.0)
		shake(sh[0], sh[1])
	elif target is Hero and (target as Hero).controlled and s >= Impact.STRONG:
		var light: Array = Impact.SHAKE[Impact.STRONG]
		shake(light[0], light[1])


## Marca flutuante curta (ex.: "!" do inimigo que avistou o grupo).
## O jogo não mostra números de dano nem de cura: a vida reage só na HUD.
func float_mark(pos: Vector3, text: String, color: Color = Color.WHITE) -> void:
	if world_root == null:
		return
	var label := Label3D.new()
	label.text = text
	label.modulate = color
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.outline_size = 10
	label.font_size = 56
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	world_root.add_child(label)
	label.global_position = pos + Vector3(randf_range(-0.3, 0.3), 2.2, randf_range(-0.3, 0.3))
	var tw := label.create_tween()
	tw.set_parallel(true)
	tw.tween_property(label, "global_position", label.global_position + Vector3(0, 1.2, 0), 0.7)
	tw.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.25)
	tw.chain().tween_callback(label.queue_free)


func message(text: String, seconds: float = 3.0) -> void:
	if hud != null and hud.has_method("show_message"):
		hud.show_message(text, seconds)


## Efeito visual simples: um volume que aparece e some.
func flash_shape(mesh: Mesh, xform: Transform3D, color: Color, duration: float = 0.25) -> MeshInstance3D:
	if world_root == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	mi.global_transform = xform
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)
	return mi


func flash_ring(center: Vector3, radius: float, color: Color, duration: float = 0.3) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.1
	flash_shape(m, Transform3D(Basis.IDENTITY, Vector3(center.x, center.y + 0.1, center.z)), color, duration)


## Cone/arco achatado no chão, apontando para "dir".
func flash_cone(origin: Vector3, dir: Vector3, length: float, arc_degrees: float, color: Color, duration: float = 0.25) -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 12
	var half := deg_to_rad(arc_degrees) * 0.5
	for i in segs:
		var a0 := -half + (2.0 * half) * float(i) / float(segs)
		var a1 := -half + (2.0 * half) * float(i + 1) / float(segs)
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3(sin(a0), 0, -cos(a0)) * length)
		im.surface_add_vertex(Vector3(sin(a1), 0, -cos(a1)) * length)
	im.surface_end()
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	if flat.length() < 0.01:
		flat = Vector3.FORWARD
	var basis := Basis.looking_at(flat, Vector3.UP)
	flash_shape(im, Transform3D(basis, Vector3(origin.x, origin.y + 0.15, origin.z)), color, duration)


## Faixa reta no chão de "from" até "to".
func flash_line(from: Vector3, to: Vector3, width: float, color: Color, duration: float = 0.2, height: float = 1.1) -> void:
	# Na altura de quem usou (no mezanino, não no andar de baixo).
	var flat_from := Vector3(from.x, from.y + height, from.z)
	var flat_to := Vector3(to.x, from.y + height, to.z)
	var length := flat_from.distance_to(flat_to)
	if length < 0.01:
		return
	var m := BoxMesh.new()
	m.size = Vector3(width, 0.25, length)
	var basis := Basis.looking_at((flat_to - flat_from).normalized(), Vector3.UP)
	flash_shape(m, Transform3D(basis, (flat_from + flat_to) * 0.5), color, duration)


# ---------------------------------------------------------------- mira e laser

## Altura do centro do corpo de um ator (drones voam acima do nó).
func body_center(a: Actor) -> Vector3:
	var up: float = a.hover_offset + (0.6 if a.flying else 0.85)
	return a.global_position + Vector3(0, up, 0)


## Inimigo embaixo do cursor na tela (com ~1 m de folga), dentro do alcance.
## Resolve a mira em drones: o cursor em cima do drone mira nele, e não no
## chão atrás dele.
func aim_target(from: Node3D, max_range: float) -> Actor:
	if camera == null:
		return null
	var mouse: Vector2 = camera.get_viewport().get_mouse_position()
	# Câmera atrás com retícula: mira no centro da tela.
	if rules.camera_behind:
		mouse = camera.get_viewport().get_visible_rect().size * 0.5
	var right: Vector3 = camera.global_transform.basis.x
	var best: Actor = null
	var best_score: float = INF
	for e in living_enemies():
		var a := e as Actor
		if a == null:
			continue
		if flat_distance(from.global_position, a.global_position) > max_range + a.body_radius:
			continue
		var c: Vector3 = body_center(a)
		if camera.is_position_behind(c):
			continue
		var sc: Vector2 = camera.unproject_position(c)
		var edge: Vector2 = camera.unproject_position(c + right * (a.body_radius + AIM_MAGNET))
		var tol: float = maxf(sc.distance_to(edge), 1.0)
		var score: float = sc.distance_to(mouse) / tol
		if score <= 1.0 and score < best_score:
			best_score = score
			best = a
	return best


## Câmera atrás do herói: o mais perto dentro do cone em frente a "dir",
## com linha de visão. O ângulo pesa um pouco, para preferir o da frente.
func front_pick(from: Vector3, dir: Vector3, max_range: float, candidates: Array) -> Actor:
	var d2 := Vector2(dir.x, dir.z)
	if d2.length() < 0.01:
		return null
	d2 = d2.normalized()
	var cos_max := cos(deg_to_rad(rules.behind_aim_cone))
	var best: Actor = null
	var best_score: float = INF
	for n in candidates:
		var a := n as Actor
		if a == null or a.is_dead:
			continue
		var to := Vector2(a.global_position.x - from.x, a.global_position.z - from.z)
		var dist := to.length()
		if dist > max_range + a.body_radius:
			continue
		var c := 1.0
		if dist > 0.3:
			c = to.normalized().dot(d2)
			if c < cos_max:
				continue
		if not has_line_of_sight(from, a.global_position):
			continue
		var score := dist * (1.0 + (1.0 - c))
		if score < best_score:
			best_score = score
			best = a
	return best


## Ponto para onde a retícula aponta: a primeira parede no centro da tela,
## ou 25 m à frente da câmera.
func reticle_point() -> Vector3:
	if camera == null:
		return Vector3.ZERO
	var center := camera.get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(center)
	var dir := camera.project_ray_normal(center)
	var to := origin + dir * 25.0
	var hit := raycast_world(origin, to)
	if not hit.is_empty():
		return hit["position"]
	return to


func front_target(from: Node3D, dir: Vector3, max_range: float) -> Actor:
	return front_pick(from.global_position, dir, max_range, living_enemies())


## Raio de laser: núcleo claro e fino dentro de um brilho vermelho.
func laser_beam(from: Vector3, to: Vector3, core_width: float, glow_width: float, duration: float = 0.1) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if world_root == null:
		return out
	out.append(_beam_mesh(from, to, glow_width, Color(LASER_RED.r, LASER_RED.g, LASER_RED.b, 0.55), duration))
	out.append(_beam_mesh(from, to, core_width, Color(1.0, 0.88, 0.85, 0.95), duration))
	return out


func _beam_mesh(from: Vector3, to: Vector3, width: float, color: Color, duration: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = Vector3(1, 1, 1)
	mi.mesh = m
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world_root.add_child(mi)
	place_beam(mi, from, to, width)
	if duration > 0.0:
		var tw := mi.create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, duration)
		tw.tween_callback(mi.queue_free)
	return mi


## Estica uma caixa de raio entre dois pontos.
func place_beam(mi: MeshInstance3D, from: Vector3, to: Vector3, width: float) -> void:
	var d: Vector3 = to - from
	var length: float = maxf(d.length(), 0.05)
	var up := Vector3.UP
	if absf(d.normalized().dot(up)) > 0.98:
		up = Vector3.FORWARD
	var basis := Basis.looking_at(d.normalized() if d.length() > 0.01 else Vector3.FORWARD, up)
	mi.global_transform = Transform3D(basis * Basis.from_scale(Vector3(width, width, length)), (from + to) * 0.5)


## Clarão estrelado (referência da Vivi): brilho vermelho redondo com
## estrela branca e risco horizontal. duration <= 0 deixa fixo.
func laser_flare(pos: Vector3, size: float, duration: float = 0.1) -> Sprite3D:
	if world_root == null:
		return null
	var sp := Sprite3D.new()
	sp.texture = _flare_texture()
	sp.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sp.no_depth_test = true
	sp.shaded = false
	sp.pixel_size = size / 128.0
	world_root.add_child(sp)
	sp.global_position = pos
	if duration > 0.0:
		var tw := sp.create_tween()
		tw.set_parallel(true)
		tw.tween_property(sp, "scale", Vector3.ONE * 1.4, duration)
		tw.tween_property(sp, "modulate:a", 0.0, duration)
		tw.chain().tween_callback(sp.queue_free)
	return sp


func _flare_texture() -> ImageTexture:
	if _flare_tex != null:
		return _flare_tex
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var dx: float = (float(x) + 0.5) / float(n) * 2.0 - 1.0
			var dy: float = (float(y) + 0.5) / float(n) * 2.0 - 1.0
			var r2: float = dx * dx + dy * dy
			var glow: float = exp(-r2 * 7.0)
			var streak: float = exp(-absf(dy) * 90.0) * maxf(0.0, 1.0 - absf(dx))
			var star: float = exp(-absf(dx) * 40.0) * maxf(0.0, 1.0 - absf(dy) * 1.6) \
					+ exp(-absf(dy) * 40.0) * maxf(0.0, 1.0 - absf(dx) * 1.6)
			var diag: float = (exp(-absf(dx - dy) * 45.0) + exp(-absf(dx + dy) * 45.0)) * maxf(0.0, 1.0 - sqrt(r2) * 2.6)
			var core: float = exp(-r2 * 140.0)
			var white: float = clampf(star + diag * 0.7 + core + streak * 0.8, 0.0, 1.0)
			var c := Color(LASER_RED.r, LASER_RED.g, LASER_RED.b) * glow
			c = c.lerp(Color(1, 1, 1), white)
			c.a = clampf(maxf(glow * 0.9, white), 0.0, 1.0)
			img.set_pixel(x, y, c)
	_flare_tex = ImageTexture.create_from_image(img)
	return _flare_tex


# ---------------------------------------------------------------- consultas

func living_enemies() -> Array[Node]:
	var out: Array[Node] = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_dead:
			out.append(e)
	return out


## Distância no plano do chão.
func flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


## Distância de um ponto a um segmento, no plano do chão.
func flat_distance_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var p2 := Vector2(p.x, p.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return p2.distance_to(a2)
	var t := clampf((p2 - a2).dot(ab) / len2, 0.0, 1.0)
	return p2.distance_to(a2 + ab * t)


## O alvo está dentro do cone (no plano do chão)?
func in_cone(origin: Vector3, dir: Vector3, target: Vector3, length: float, arc_degrees: float, extra_radius: float = 0.0) -> bool:
	var to := Vector2(target.x - origin.x, target.z - origin.z)
	var dist := to.length()
	if dist > length + extra_radius:
		return false
	if dist < 0.6:
		return true
	var d2 := Vector2(dir.x, dir.z).normalized()
	var angle := absf(d2.angle_to(to))
	return angle <= deg_to_rad(arc_degrees) * 0.5 + atan2(extra_radius, dist)
