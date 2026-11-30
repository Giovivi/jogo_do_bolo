class_name Fabrica
extends PostoVigia
## Missão 3: "Fábrica Ômega" (Sabotagem). Fábrica do Protocolo Vigia onde os
## Sentinelas são montados. Segue a estrutura do GDD 4.4:
##   1. Doca de carga (entrada, combate leve)
##   2. Linha de montagem (exploração, baús em plataformas, robôs inacabados)
##   3. Sala dos geradores (objetivo: destruir os 3 geradores)
##   4. Hangar de testes: arena octogonal com o chefe Sentinela Ômega
##   5. Saída com o baú final
## Regra de cenário: cantos cortados em diagonal, pilares hexagonais
## chanfrados, rampas diagonais, treliças em arco no teto e faixas de piso
## inclinadas. Coordenadas como no Posto Vigia: x = leste, z = sul.

const ARENA := Rect2(100, -20, 40, 40)
const ARENA_H := 16.0
const LINHA_H := 10.0

var boss: Sentinela
var _geradores: Array[Gerador] = []
var _geradores_vivos := 3
var _wave_sent := false
var _gate_arena_in: StaticBody3D
var _gate_arena_out: StaticBody3D
var _gate_geradores: StaticBody3D
var _fight_state := 0    # 0 antes, 1 porta fechando, 2 lutando, 3 chefe vencido
var _fight_timer := 0.0
var _arena_lights: Array[OmniLight3D] = []
var _boss_bar: BossBar


func _zone_table() -> Array:
	return [
		[-8, -8, 8, 10, CameraZone.Level.MEDIUM, "Doca de carga"],
		[20, -14, 56, 14, CameraZone.Level.OPEN, "Linha de montagem"],
		[66, -12, 90, 12, CameraZone.Level.OPEN, "Geradores"],
		[100, -20, 140, 20, CameraZone.Level.OPEN, "Hangar de testes"],
		[146, -6, 158, 6, CameraZone.Level.CLOSED, "Saida"],
	]


func build() -> void:
	if seed_value == 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	player_spawn = Vector3(-4, 0, 6)
	feixe_cell_position = player_spawn + Vector3(1.2, 0, 0.8)
	_exit_rect = Rect2(153, -2, 4, 4)
	_cell_done = true
	_candidates_root = Node3D.new()
	_candidates_root.name = "Candidatos"
	add_child(_candidates_root)
	_build_lighting()
	_build_doca()
	_build_linha()
	_build_geradores()
	_build_arena()
	_build_saida()
	_vestir()
	_build_pisos()
	_erguer_muros()
	if Game.rules.camera_behind:
		_build_tetos()
	_build_floor_collision()
	Game.chests_total = get_tree().get_nodes_in_group("chests").size()
	_boss_bar = BossBar.new()
	add_child(_boss_bar)
	_boss_bar.visible = false


# ================================================================ 1. Doca

func _build_doca() -> void:
	var c := Color(0.42, 0.44, 0.47)
	_room(-8, -8, 8, 10, c, {"E": [[0.0, 4.0]]})
	_label("1. Doca de carga", Vector3(0, 0, 8.5))
	# Plataforma de carga de 1 m no oeste, com baú.
	_platform(-8, -8, -4, 2, 1.0)
	_chest(Vector3(-6, 1, -6))
	_crate(2, -5, 2, 2)
	_crate(4.2, -5.5, 1.2, 1.2)
	_crate(1, 4, 1.4, 2.4)
	_armario(6.9, 8.3, Vector3.FORWARD)
	_console(-2.0, 9.25, Vector3.FORWARD)
	_enemy_group("Doca", SOLDIER, 2, [Vector3(5, 0, -2), Vector3(4, 0, 3)])
	_hint(Rect2(-8, 2, 10, 8), "Fábrica Ômega: aqui o Protocolo monta os Sentinelas. Destrua os 3 geradores.")
	_corridor_x(8, 20, 0.0, c)


# ================================================================ 2. Linha de montagem

func _build_linha() -> void:
	var c := Color(0.4, 0.42, 0.46)
	_room(20, -14, 56, 14, c, {"W": [[0.0, 4.0]], "E": [[0.0, 4.0]]}, {}, [], LINHA_H)
	_label("2. Linha de montagem", Vector3(38, 0, 12.5))
	# Esteira (1 m) com dois Sentinelas inacabados nos berços.
	_platform(24, -11, 52, -7, 1.0)
	for x in [31.0, 45.0]:
		_robo_inacabado(Vector3(x, 1.0, -9.0), x > 40.0)
	# Plataformas em degraus com baú no alto (sudoeste) e passarela (sudeste).
	_platform(21, 8, 28, 14, 1.0)
	_platform(21, 11, 25, 14, 2.0)
	_chest(Vector3(23, 2, 12.5), true)
	_platform(48, 9, 56, 14, 1.2)
	_chest(Vector3(53, 1.2, 12))
	_chest_candidates("Linha baús", [Vector3(37, 0, 4.5), Vector3(54, 0, -12.5), Vector3(22, 0, -12.5)], 1)
	_crate(34, 3, 2, 2)
	_crate(40.5, -2, 2, 2)
	_crate(46, 4, 2.4, 1.2)
	_crate(46, 4, 1.2, 1.2, 1.2, 1.0)
	BaseKit.ponte_rolante(self, Rect2(20, -14, 36, 28), LINHA_H)
	for tx in [24.0, 27.5]:
		_consoles.append(["tanque", Vector3(tx, 0, -13.2), Vector3.BACK, 0.7])
	_enemy_group("Linha A", SOLDIER, 2, [Vector3(30, 0, 2), Vector3(28, 0, -3)])
	_enemy_group("Linha B", SOLDIER, 2, [Vector3(44, 0, 6), Vector3(48, 0, -2)])
	_enemy_group("Linha escudo", SHIELD_SOLDIER, 1, [Vector3(50, 0, 2), Vector3(38, 0, 7)])
	_enemy_group("Linha drones", DRONE, 2, [Vector3(42, 0, -4), Vector3(36, 0, -4)])
	_hint(Rect2(20, -6, 12, 12), "Robôs inacabados nos berços: o chefe desta fábrica é um deles, pronto.")
	_corridor_x(56, 66, 0.0, c)


## Sentinela pela metade num berço: sem cabeça ou sem braço, luzes apagadas,
## com estrutura de andaime chanfrada em volta. Colide como um bloco.
func _robo_inacabado(pos: Vector3, sem_braco: bool) -> void:
	var m := SentinelaModelo.new()
	m.scale = Vector3.ONE * 0.8
	m.position = pos
	m.rotation.y = PI
	add_child(m)
	m.set_glow_color(Color(0.06, 0.07, 0.09))
	m.hatch_open = 1.0
	m.set_process(false)
	m._process(0.0)
	if sem_braco:
		(m.arm_r["shoulder"] as Node3D).visible = false
		m.plate_r.visible = false
	else:
		m.head.visible = false
		m.plate_l.visible = false
	var body := StaticBody3D.new()
	body.collision_layer = Game.LAYER_WORLD
	var sh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.5, 7.0, 3.0)
	sh.shape = box
	sh.position = pos + Vector3(0, 3.5, 0)
	body.add_child(sh)
	add_child(body)
	# Berço: duas torres chanfradas e uma viga em cima.
	var steel := BaseKit.mat("tinta_amarela")
	for s in [-1.0, 1.0]:
		var tower := MeshInstance3D.new()
		tower.mesh = SentinelaModelo.bloco(0.6, 8.0, 0.6, 0.18)
		tower.material_override = steel
		tower.position = pos + Vector3(3.3 * s, 4.0, 0.9)
		add_child(tower)
		var brace := MeshInstance3D.new()
		brace.mesh = SentinelaModelo.bloco(0.25, 3.6, 0.25, 0.08)
		brace.material_override = BaseKit.mat("peca_escura")
		brace.position = pos + Vector3(3.3 * s - 0.9 * s, 6.6, 0.9)
		brace.rotation.z = 0.6 * s
		add_child(brace)
	var beam := MeshInstance3D.new()
	beam.mesh = SentinelaModelo.bloco(7.2, 0.6, 0.7, 0.2)
	beam.material_override = steel
	beam.position = pos + Vector3(0, 8.1, 0.9)
	add_child(beam)


# ================================================================ 3. Geradores

func _build_geradores() -> void:
	var c := Color(0.38, 0.4, 0.44)
	_room(66, -12, 90, 12, c, {"W": [[0.0, 4.0]], "E": [[0.0, 4.0]]}, {}, [], 9.0)
	_label("3. Geradores", Vector3(78, 0, 10.5))
	for p in [Vector3(71, 0, -6.5), Vector3(85, 0, -6.5), Vector3(78, 0, 6.0)]:
		var g := Gerador.new()
		g.position = p
		add_child(g)
		g.destroyed.connect(_on_gerador_destroyed)
		_geradores.append(g)
	_platform(66, 8, 71, 12, 1.0)
	_chest(Vector3(68, 1, 10))
	_crate(78, -1, 2, 2)
	_crate(72, 3, 1.2, 2.4)
	for tz in [-9.0, -4.0, 4.0, 9.0]:
		_consoles.append(["tanque", Vector3(89.1, 0, tz), Vector3.LEFT, 0.6])
	_enemy_group("Geradores A", SOLDIER, 2, [Vector3(80, 0, 2), Vector3(75, 0, -2)])
	_enemy_group("Geradores escudo", SHIELD_SOLDIER, 1, [Vector3(84, 0, 2), Vector3(78, 0, -9)])
	_hint(Rect2(66, -6, 8, 12), "Destrua os 3 geradores para abrir o hangar de testes.")
	_corridor_x(90, 100, 0.0, c)
	_gate_geradores = _portao(Vector3(90.25, 0, 0), true)


func _on_gerador_destroyed() -> void:
	_geradores_vivos -= 1
	if not _wave_sent:
		_wave_sent = true
		# Reforço: o Protocolo percebe a sabotagem.
		_spawn_enemy(SOLDIER, Vector3(67.5, 0, 1), true)
		_spawn_enemy(SOLDIER, Vector3(67.5, 0, -1), true)
		_spawn_enemy(DRONE, Vector3(88, 0, 9), true)
		Game.message("Alarme! Reforços chegando pela porta oeste.", 2.5)
	if _geradores_vivos <= 0:
		_abrir_portao(_gate_geradores)
		Game.message("Geradores destruídos: o hangar de testes abriu.", 3.0)
	else:
		Game.message("Gerador destruído (%d/3)." % (3 - _geradores_vivos), 2.0)


# ================================================================ 4. Arena

func _build_arena() -> void:
	var c := Color(0.36, 0.38, 0.42)
	var x0 := ARENA.position.x
	var z0 := ARENA.position.y
	var x1 := ARENA.end.x
	var z1 := ARENA.end.y
	_room(x0, z0, x1, z1, c, {"W": [[0.0, 4.0]], "E": [[0.0, 4.0]]}, {}, [], ARENA_H)
	_label("4. Hangar de testes", Vector3(120, 0, 3.5))
	var center := ARENA.get_center()
	var cv := Vector3(center.x, 0, center.y)
	# Cantos cortados em diagonal: o quadrado vira um octógono.
	var corte := 8.0
	var parede := BaseKit.mat("parede")
	for k in [[x0, z0, 1.0, 1.0], [x1, z0, -1.0, 1.0], [x0, z1, 1.0, -1.0], [x1, z1, -1.0, -1.0]]:
		var ax: float = k[0]
		var az: float = k[1]
		var sx: float = k[2]
		var sz: float = k[3]
		var pts := [Vector2(0, 0), Vector2(corte * sx, 0), Vector2(0, corte * sz)]
		var perfil := PackedVector2Array()
		for p in pts:
			perfil.append(Vector2(-p.x, p.y))
		if sx * sz < 0.0:
			perfil.reverse()
		BaseKit.prisma(self, perfil, Vector3(ax, 0, az), Vector3(ax, ARENA_H + LAJE_T, az), Vector3.BACK, parede)
		# Faixa de LED e de aviso ao longo da diagonal.
		var a := Vector3(ax + corte * sx, 0, az)
		var b := Vector3(ax, 0, az + corte * sz)
		var mid := (a + b) * 0.5
		var along := (b - a).normalized()
		var inward := Vector3(sx, 0, sz).normalized()
		for band in [[2.6, 0.12, "led"], [0.35, 0.7, "aviso"], [9.5, 0.12, "led"]]:
			var mi := MeshInstance3D.new()
			mi.mesh = SentinelaModelo.bloco(a.distance_to(b) - 0.4, band[1], 0.08, 0.03)
			mi.material_override = BaseKit.mat(band[2])
			add_child(mi)
			mi.global_position = mid + inward * 0.05 + Vector3(0, band[0], 0)
			mi.rotation.y = -atan2(along.z, along.x)
	# Pilares hexagonais chanfrados (bloqueiam o laser e param a Investida).
	for p in [Vector3(112, 0, -8), Vector3(128, 0, -8), Vector3(112, 0, 8), Vector3(128, 0, 8)]:
		_pilar_hex(p, 1.4)
	# Passarelas de 3 m nos lados norte e sul, com rampas em diagonal.
	_platform(110, -19.5, 130, -15.5, 3.0)
	_platform(110, 15.5, 130, 19.5, 3.0)
	var rampa := BaseKit.mat("plataforma")
	Obra.rampa(self, Vector3(104.5, 0, -9.5), Vector3(110.2, 3.0, -16.8), 2.6, rampa)
	Obra.rampa(self, Vector3(135.5, 0, -9.5), Vector3(129.8, 3.0, -16.8), 2.6, rampa)
	Obra.rampa(self, Vector3(104.5, 0, 9.5), Vector3(110.2, 3.0, 16.8), 2.6, rampa)
	Obra.rampa(self, Vector3(135.5, 0, 9.5), Vector3(129.8, 3.0, 16.8), 2.6, rampa)
	_chest(Vector3(128, 3, -17.5))
	# Teto em arco: treliças curvas de lado a lado.
	for x in [106.0, 113.0, 120.0, 127.0, 134.0]:
		_arco_teto(x, z0 + 0.5, z1 - 0.5, ARENA_H - 4.5, ARENA_H - 0.6)
	# Piso do hangar: concreto polido com faixas diagonais amarelas e o
	# círculo de teste no centro.
	_piso_arena(cv)
	# Luzes do hangar (mudam de cor com a fase do chefe).
	for a in 8:
		var ang := TAU * a / 8.0
		var l := OmniLight3D.new()
		l.light_color = Color(0.7, 0.85, 1.0)
		l.light_energy = 1.6
		l.omni_range = 14.0
		l.position = cv + Vector3(cos(ang), 0, sin(ang)) * 13.0 + Vector3(0, 9.0, 0)
		add_child(l)
		_arena_lights.append(l)
	var top := OmniLight3D.new()
	top.light_energy = 1.2
	top.omni_range = 22.0
	top.position = cv + Vector3(0, 13.5, 0)
	add_child(top)
	_gate_arena_in = _portao(Vector3(x0 - 0.25, 0, 0), false)
	_gate_arena_out = _portao(Vector3(x1 + 0.25, 0, 0), true)
	boss = Sentinela.new()
	boss.name = "SentinelaOmega"
	boss.level = self
	boss.arena_center = cv
	boss.arena_radius = 18.5
	boss.position = cv + Vector3(6, 0, 0)
	add_child(boss)
	boss.facing = Vector3.LEFT
	boss.modelo.rotation.y = PI * 0.5
	boss.defeated.connect(_on_boss_defeated)
	boss.phase_changed.connect(_on_boss_phase)
	_hint(Rect2(100, -4, 6, 8), "Hangar de testes: o Sentinela Ômega. Leia os avisos no chão e revide nas janelas.")


func _pilar_hex(p: Vector3, r: float) -> void:
	var perfil := PackedVector2Array()
	for i in 6:
		var a := TAU * i / 6.0 + PI / 6.0
		perfil.append(Vector2(cos(a), sin(a)) * r)
	BaseKit.prisma(self, perfil, p, p + Vector3(0, ARENA_H, 0), Vector3.BACK, BaseKit.mat("peca_escura"))
	# Base mais larga chanfrada com faixa de aviso e anel de LED.
	var base := MeshInstance3D.new()
	var big := PackedVector2Array()
	var small := PackedVector2Array()
	for v in perfil:
		big.append(v * 1.3)
		small.append(v * 1.05)
	base.mesh = SentinelaModelo.loft([[big, 0.0], [big, 0.9], [small, 1.3]])
	base.material_override = BaseKit.mat("aviso")
	base.position = p
	add_child(base)
	var led := MeshInstance3D.new()
	var ring := PackedVector2Array()
	for v in perfil:
		ring.append(v * 1.04)
	led.mesh = SentinelaModelo.loft([[ring, 3.0], [ring, 3.15]])
	led.material_override = BaseKit.mat("led")
	led.position = p
	add_child(led)


## Treliça em arco de parede a parede (segmentos chanfrados).
func _arco_teto(x: float, za: float, zb: float, y_base: float, y_top: float) -> void:
	var n := 12
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		var z := lerpf(za, zb, t)
		var y := y_base + (y_top - y_base) * sin(t * PI)
		pts.append(Vector3(x, y, z))
	var mat := BaseKit.mat("peca_escura")
	for i in n:
		_viga(pts[i], pts[i + 1], 0.35, 0.55, mat)
		# Montantes diagonais até a corda de baixo.
		if i % 2 == 0 and i > 0:
			var low := Vector3(x, y_base - 0.2, pts[i].z)
			_viga(pts[i], low.lerp(pts[i + 1], 0.0) + Vector3(0, 0, 1.2), 0.15, 0.15, BaseKit.mat("peca"))
	_viga(Vector3(x, y_base - 0.2, za), Vector3(x, y_base - 0.2, zb), 0.25, 0.3, BaseKit.mat("peca"))


func _viga(a: Vector3, b: Vector3, w: float, d: float, mat: Material) -> void:
	var L := a.distance_to(b)
	if L < 0.05:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = SentinelaModelo.bloco(w, L, d, minf(w, d) * 0.3)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var y := (b - a) / L
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.99 else Vector3.RIGHT).normalized()
	var z := x.cross(y).normalized()
	mi.global_transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)


func _piso_arena(cv: Vector3) -> void:
	var root := Node3D.new()
	root.name = "PisoArena"
	add_child(root)
	var conc := StandardMaterial3D.new()
	conc.albedo_texture = load("res://assets/textures/Concrete034/Concrete034_color.jpg")
	conc.normal_enabled = true
	conc.normal_texture = load("res://assets/textures/Concrete034/Concrete034_normal.jpg")
	conc.uv1_triplanar = true
	conc.uv1_world_triplanar = true
	conc.uv1_scale = Vector3.ONE / 4.0
	conc.albedo_color = Color(0.62, 0.64, 0.68)
	conc.roughness = 0.35
	conc.metallic_specular = 0.7
	# Octógono do piso (um pouco acima da chapa padrão).
	var r := 20.0
	var c := 8.0
	var oct := SentinelaModelo.oct(r * 2.0, r * 2.0, c)
	var mi := MeshInstance3D.new()
	mi.mesh = SentinelaModelo.loft([[oct, 0.0], [oct, 0.012]], false, true)
	mi.material_override = conc
	mi.position = cv
	root.add_child(mi)
	# Círculo de teste e faixas diagonais amarelas (dão a leitura da Grade).
	var tinta := BaseKit.mat("tinta_amarela")
	var n := 48
	for k in n:
		var a0 := TAU * k / n
		var seg := MeshInstance3D.new()
		seg.mesh = Look.box(Vector3(TAU * 7.0 / n + 0.02, 0.01, 0.3))
		seg.material_override = tinta
		seg.position = cv + Vector3(cos(a0), 0, sin(a0)) * 7.0 + Vector3(0, 0.02, 0)
		seg.rotation.y = -a0 + PI * 0.5
		root.add_child(seg)
	for s in [-1.0, 1.0]:
		for off in [-14.0, 14.0]:
			var f := MeshInstance3D.new()
			f.mesh = Look.box(Vector3(0.35, 0.01, 9.0))
			f.material_override = BaseKit.mat("tinta_branca")
			f.position = cv + Vector3(off * 0.7, 0.02, off * 0.7 * s)
			f.rotation.y = PI * 0.25 * s
			root.add_child(f)


## Portão de correr chanfrado (sobe/desce do chão) num vão de 4 m.
## along_z: o portão fecha um vão numa parede leste-oeste? (paredes x = cte).
func _portao(pos: Vector3, fechado: bool) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "Portao"
	body.collision_layer = Game.LAYER_WORLD if fechado else 0
	body.collision_mask = 0
	var sh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.5, 3.6, 4.2)
	sh.shape = box
	sh.position.y = 1.8
	body.add_child(sh)
	var folha := Node3D.new()
	folha.name = "Folha"
	body.add_child(folha)
	var placa := MeshInstance3D.new()
	placa.mesh = SentinelaModelo.bloco(0.4, 3.4, 4.0, 0.25)
	placa.material_override = BaseKit.mat("porta")
	placa.position.y = 1.7
	folha.add_child(placa)
	for s in [-1.0, 1.0]:
		var risca := MeshInstance3D.new()
		risca.mesh = SentinelaModelo.bloco(0.44, 0.35, 2.8, 0.08)
		risca.material_override = BaseKit.mat("aviso")
		risca.position = Vector3(0, 1.7 + s * 0.7, 0)
		risca.rotation.x = 0.35 * s
		folha.add_child(risca)
	var lamp := MeshInstance3D.new()
	lamp.mesh = SentinelaModelo.bloco(0.46, 0.12, 1.2, 0.04)
	lamp.material_override = BaseKit.mat("vermelho" if fechado else "led")
	lamp.position = Vector3(0, 3.1, 0)
	lamp.name = "Luz"
	folha.add_child(lamp)
	add_child(body)
	body.position = pos
	if not fechado:
		folha.position.y = -3.5
		folha.visible = false
	return body


func _abrir_portao(g: StaticBody3D) -> void:
	g.collision_layer = 0
	var f := g.get_node("Folha") as Node3D
	(f.get_node("Luz") as MeshInstance3D).material_override = BaseKit.mat("led")
	var tw := create_tween()
	tw.tween_property(f, "position:y", -3.5, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: f.visible = false)


func _fechar_portao(g: StaticBody3D) -> void:
	var f := g.get_node("Folha") as Node3D
	f.visible = true
	(f.get_node("Luz") as MeshInstance3D).material_override = BaseKit.mat("vermelho")
	var tw := create_tween()
	tw.tween_property(f, "position:y", 0.0, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		g.collision_layer = Game.LAYER_WORLD
		Game.shake(0.3, 0.25))


# ================================================================ 5. Saída

func _build_saida() -> void:
	var c := Color(0.34, 0.36, 0.4)
	_corridor_x(140, 146, 0.0, c)
	_room(146, -6, 158, 6, c, {"W": [[0.0, 4.0]]})
	_label("5. Saída", Vector3(152, 0, 4.5))
	_chest(Vector3(150, 0, -4), false, true)
	_consoles.append(["console", Vector3(157.2, 0, -3.5), Vector3.LEFT, 2.2])


# ================================================================ luta

func _on_boss_phase(p: int) -> void:
	var cols := [Color(0.7, 0.85, 1.0), Color(1.0, 0.65, 0.35), Color(1.0, 0.25, 0.2)]
	for l in _arena_lights:
		l.light_color = cols[p]


func _on_boss_defeated() -> void:
	_fight_state = 3
	_boss_bar.visible = false
	_abrir_portao(_gate_arena_out)
	_abrir_portao(_gate_arena_in)
	for l in _arena_lights:
		l.light_color = Color(0.7, 0.85, 1.0)
	Game.progress["sentinela"] = true
	Game.message("Sentinela Ômega destruído! A saída abriu (leste).", 4.0)


func _physics_process(delta: float) -> void:
	var party := Game.party
	if party == null or party.controlled_hero == null:
		return
	var hero: Hero = party.controlled_hero
	_update_hints(hero.global_position)
	var p := hero.global_position
	match _fight_state:
		0:
			if p.x > ARENA.position.x + 4.0 and absf(p.z) < 18.0 and p.x < ARENA.end.x:
				_fight_state = 1
				_fight_timer = 1.6
				# Quem ficou para trás entra junto antes de a porta fechar.
				for h in party.living_heroes():
					if h != hero and h.global_position.x < ARENA.position.x + 1.0:
						h.global_position = hero.global_position + Vector3(-1.5, 0, randf_range(-2, 2))
				_fechar_portao(_gate_arena_in)
				Game.shake(0.25, 0.4)
		1:
			_fight_timer -= delta
			if _fight_timer <= 0.0:
				_fight_state = 2
				boss.start_fight()
				_boss_bar.boss = boss
				_boss_bar.visible = true
	if _boss_bar.visible and boss != null:
		_boss_bar.visible = not boss.is_dead
	if not Game.run_finished and _fight_state == 3 and _exit_rect.has_point(Vector2(p.x, p.z)):
		run_completed.emit()


func objective_text() -> String:
	if _geradores_vivos > 0:
		if Game.party != null and Game.party.controlled_hero != null and Game.party.controlled_hero.global_position.x < 62.0:
			return "Atravesse a linha de montagem até a sala dos geradores"
		return "Destrua os geradores (%d/3)" % (3 - _geradores_vivos)
	match _fight_state:
		0:
			return "Entre no hangar de testes"
		1, 2:
			if boss != null:
				return "Derrote o Sentinela Ômega · fase %d: %s" % [boss.phase + 1, Sentinela.NOMES_FASE[boss.phase]]
	return "Vá para a saída"


func cell_time_left() -> float:
	return -1.0
