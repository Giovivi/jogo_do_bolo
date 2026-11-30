class_name MesaMapa
extends Node3D
## Mapa da sala dos oficiais. F na mesa: a câmera desce até ficar reta em cima
## do mapa e cada missão vira um alfinete azul. Clicar num alfinete jogável
## pede o cartão da missão; Esc volta à sala.
## As missões da campanha liberam em ordem (ORDER): enquanto a anterior não
## for concluída, o alfinete fica cinza com cadeado e não abre o cartão.

signal mission_chosen(id: String)

const PIN_BLUE := Color(0.25, 0.62, 1.0)
const CAM_HEIGHT := 2.0     # acima do papel
const CAM_FOV := 50.0
const MOVE_TIME := 0.9
const PICK_RADIUS := 48.0   # pixels
const LOCK_GRAY := Color(0.52, 0.54, 0.58)
const DONE_GREEN := Color(0.18, 0.68, 0.35)
const TRAIL_RED := Color(0.75, 0.22, 0.17)

## Ordem da campanha: cada missão só libera depois de concluir a anterior.
const ORDER := ["posto_vigia", "selva", "fabrica"]

## Missões no mapa: posição no papel (x, z), nome, tipo e se já dá para jogar.
const MISSIONS := [
	{"id": "posto_vigia", "pos": Vector2(-0.8, 0.2), "name": "POSTO VIGIA-01", "type": "Resgate", "playable": true},
	{"id": "deposito", "pos": Vector2(0.6, -0.4), "name": "DEPÓSITO 7", "type": "Saque", "playable": false},
	{"id": "torre", "pos": Vector2(1.1, 0.5), "name": "TORRE DE RÁDIO", "type": "Sabotagem", "playable": false},
	{"id": "estacao", "pos": Vector2(-0.2, -0.6), "name": "ESTAÇÃO NORTE", "type": "Resgate", "playable": false},
	{"id": "selva", "pos": Vector2(-0.3, 0.62), "name": "SELVA DO IGARAPÉ", "type": "Resgate", "playable": true},
	{"id": "fabrica", "pos": Vector2(0.25, 0.45), "name": "FÁBRICA ÔMEGA", "type": "Sabotagem", "playable": true},
]

## Missão concluída ao menos uma vez (gravado em main.gd ao fim da fase).
static func concluida(id: String) -> bool:
	return bool(Game.progress.get("concluida_" + id, false))


## "soon" (em breve), "locked" (anterior não concluída), "open" ou "done".
static func estado(m: Dictionary) -> String:
	if not m["playable"]:
		return "soon"
	var i := ORDER.find(m["id"])
	if i > 0 and not concluida(ORDER[i - 1]):
		return "locked"
	return "done" if concluida(m["id"]) else "open"


static func _nome(id: String) -> String:
	for m in MISSIONS:
		if m["id"] == id:
			return m["name"]
	return id


var paper_top: Vector3
## Luz em cima da mesa: fica mais fraca com a câmera perto do papel.
var lamp: OmniLight3D
var _lamp_energy := 0.0
var _pins: Array[Dictionary] = []
var _cam: Camera3D
var _hint_layer: CanvasLayer
var _hint: Label
var _active := false
var _moving := false
var _hover := -1


func setup(top: Vector3) -> void:
	paper_top = top
	process_mode = Node.PROCESS_MODE_ALWAYS
	var needle := Look.surface(Color(0.15, 0.15, 0.15))
	for m in MISSIONS:
		var base := paper_top + Vector3(m["pos"].x, 0.0, m["pos"].y)
		var st := estado(m)
		Look.piece(self, Look.cylinder(0.008, 0.008, 0.16, 4), needle, base + Vector3(0, 0.08, 0))
		var head_mat: Material
		match st:
			"open", "done":
				head_mat = Look.glow(PIN_BLUE, 1.4)
			"locked":
				head_mat = Look.surface(LOCK_GRAY, {"outline": 0.008})
			_:
				head_mat = Look.surface(PIN_BLUE.darkened(0.5), {"outline": 0.008})
		var head_pos := base + Vector3(0, 0.17, 0)
		var head := Look.piece(self, Look.blob(0.035), head_mat, head_pos)
		if st == "locked":
			_cadeado(head_pos + Vector3(0, 0.06, 0.0))
		elif st == "done":
			_selo(head_pos + Vector3(0.045, 0.03, -0.04))
		var label := Label3D.new()
		var sub: String = {"open": m["type"], "done": "concluída · jogar de novo", "locked": "bloqueada", "soon": "em breve"}[st]
		label.text = m["name"] + "\n" + sub
		label.font_size = 32
		label.pixel_size = 0.0011
		label.outline_size = 10
		match st:
			"open":
				label.modulate = Color(1, 1, 1)
			"done":
				label.modulate = Color(0.72, 1.0, 0.78)
			_:
				label.modulate = Color(0.78, 0.82, 0.9, 0.85)
		label.rotation_degrees = Vector3(-90, 0, 0)
		label.position = base + Vector3(0, 0.02, 0.13)
		label.visible = false
		add_child(label)
		_pins.append({"data": m, "state": st, "head": head, "label": label, "base": base})
	_trilha()

	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.far = 200.0
	add_child(_cam)

	_hint_layer = CanvasLayer.new()
	_hint_layer.layer = 20
	_hint_layer.visible = false
	add_child(_hint_layer)
	_hint = Label.new()
	_hint.text = "Clique num alfinete para ver a missão   ·   Esc volta"
	_hint.add_theme_font_size_override("font_size", 24)
	_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hint.add_theme_constant_override("outline_size", 8)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.offset_top = -70
	_hint.offset_bottom = -30
	_hint.offset_left = -500
	_hint.offset_right = 500
	_hint_layer.add_child(_hint)


func is_open() -> bool:
	return _active


func open() -> void:
	if _active or Game.camera == null:
		return
	_active = true
	get_tree().paused = true
	if Game.hud != null:
		Game.hud.set_hidden(true)
	_cam.fov = Game.camera.fov
	_cam.global_transform = Game.camera.global_transform
	_cam.current = true
	if lamp != null:
		_lamp_energy = lamp.light_energy
	var goal := Transform3D(Basis.from_euler(Vector3(-PI * 0.5, 0, 0)), paper_top + Vector3(0, CAM_HEIGHT, 0))
	_moving = true
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_cam, "global_transform", goal, MOVE_TIME)
	tw.tween_property(_cam, "fov", CAM_FOV, MOVE_TIME)
	if lamp != null:
		tw.tween_property(lamp, "light_energy", _lamp_energy * 0.45, MOVE_TIME)
	tw.chain().tween_callback(func() -> void:
		_moving = false
		_show_map_ui(true))


func close() -> void:
	if not _active or _moving:
		return
	_show_map_ui(false)
	_moving = true
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(_cam, "global_transform", Game.camera.global_transform, MOVE_TIME * 0.8)
	tw.tween_property(_cam, "fov", Game.camera.fov, MOVE_TIME * 0.8)
	if lamp != null:
		tw.tween_property(lamp, "light_energy", _lamp_energy, MOVE_TIME * 0.8)
	tw.chain().tween_callback(func() -> void:
		_moving = false
		_active = false
		Game.camera.current = true
		get_tree().paused = false
		if Game.hud != null:
			Game.hud.set_hidden(false))


## O cartão da missão foi fechado (Esc): volta para o mapa.
func back_from_card() -> void:
	if not _active:
		return
	get_tree().paused = true
	if Game.hud != null:
		Game.hud.set_hidden(true)
	_show_map_ui(true)


func _show_map_ui(on: bool) -> void:
	_hint_layer.visible = on
	for p in _pins:
		(p["label"] as Label3D).visible = on
	if not on:
		_set_hover(-1)


func _unhandled_input(event: InputEvent) -> void:
	if not _active or _moving or not _hint_layer.visible:
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventMouseMotion:
		_set_hover(_pick((event as InputEventMouseMotion).position))
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var i := _pick((event as InputEventMouseButton).position)
		if i < 0:
			return
		get_viewport().set_input_as_handled()
		var data: Dictionary = _pins[i]["data"]
		if _pins[i]["state"] in ["open", "done"]:
			_show_map_ui(false)
			mission_chosen.emit(data["id"])
		else:
			_hint.text = _texto(i)


func _pick(screen_pos: Vector2) -> int:
	var best := -1
	var best_d := PICK_RADIUS
	for i in _pins.size():
		var head: Node3D = _pins[i]["head"]
		var sp := _cam.unproject_position(head.global_position)
		var d := sp.distance_to(screen_pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func _set_hover(i: int) -> void:
	if i == _hover:
		return
	if _hover >= 0:
		(_pins[_hover]["head"] as Node3D).scale = Vector3.ONE
	_hover = i
	if i >= 0:
		(_pins[i]["head"] as Node3D).scale = Vector3.ONE * 1.5
		_hint.text = _texto(i)
	else:
		_hint.text = "Clique num alfinete para ver a missão   ·   Esc volta"


## Texto da dica embaixo para o alfinete i.
func _texto(i: int) -> String:
	var data: Dictionary = _pins[i]["data"]
	match _pins[i]["state"]:
		"open":
			return "%s · %s   ·   clique para abrir" % [data["name"], data["type"]]
		"done":
			return "%s · concluída   ·   clique para jogar de novo" % data["name"]
		"locked":
			var antes: String = ORDER[ORDER.find(data["id"]) - 1]
			return "%s: conclua %s primeiro   ·   Esc volta" % [data["name"], _nome(antes)]
	return "%s: em breve   ·   Esc volta" % data["name"]


## Cadeado deitado sobre o alfinete bloqueado (lido de cima pela câmera do mapa).
func _cadeado(pos: Vector3) -> void:
	var metal := Look.surface(Color(0.3, 0.31, 0.34), {"outline": 0.006})
	var arco := TorusMesh.new()
	arco.inner_radius = 0.013
	arco.outer_radius = 0.019
	arco.rings = 16
	arco.ring_segments = 8
	Look.piece(self, arco, metal, pos + Vector3(0, -0.004, -0.016))
	var corpo := Look.box(Vector3(0.052, 0.014, 0.04))
	Look.piece(self, corpo, metal, pos + Vector3(0, 0.002, 0.006))
	var furo := Look.surface(Color(0.08, 0.08, 0.09))
	Look.piece(self, Look.cylinder(0.005, 0.005, 0.004, 8), furo, pos + Vector3(0, 0.01, 0.006))


## Selo verde de missão concluída, ao lado da cabeça do alfinete.
func _selo(pos: Vector3) -> void:
	Look.piece(self, Look.cylinder(0.02, 0.02, 0.008, 16), Look.glow(DONE_GREEN, 1.2), pos)
	var check := Label3D.new()
	check.text = "✓"
	check.font_size = 48
	check.pixel_size = 0.0009
	check.outline_size = 0
	check.modulate = Color(1, 1, 1)
	check.rotation_degrees = Vector3(-90, 0, 0)
	check.position = pos + Vector3(0, 0.006, 0)
	add_child(check)


## Linha tracejada vermelha ligando, em ordem, as missões já liberadas.
func _trilha() -> void:
	var pts: Array[Vector3] = []
	for id in ORDER:
		for p in _pins:
			if p["data"]["id"] == id and p["state"] in ["open", "done"]:
				pts.append((p["base"] as Vector3) + Vector3(0, 0.003, 0))
	var mat := Look.surface(TRAIL_RED)
	for k in range(pts.size() - 1):
		var a := pts[k]
		var b := pts[k + 1]
		var d := b - a
		var n := int(d.length() / 0.07)
		var ang := atan2(-d.z, d.x)
		for j in n:
			var c := a + d * ((j + 0.5) / n)
			Look.piece(self, Look.box(Vector3(0.04, 0.002, 0.009)), mat, c, Vector3(0, rad_to_deg(ang), 0))
