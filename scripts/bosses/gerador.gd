class_name Gerador
extends Enemy
## Gerador da Fábrica Ômega (objetivo da Sabotagem): armário chanfrado com
## bobinas que giram e brilham. Fica no grupo "enemies" para os heróis
## (e a IA deles) poderem atacar; não anda nem atira.

signal destroyed

var _coils: Array[Node3D] = []
var _glow: StandardMaterial3D
var _t := 0.0


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("geradores")
	if stats == null:
		stats = EnemyStats.new()
		stats.display_name = "Gerador"
		stats.max_health = 110.0
		stats.body_radius = 1.2
		stats.aggro_radius = 0.0
	collision_layer = Game.LAYER_ENEMIES | Game.LAYER_WORLD
	collision_mask = 0
	max_health = stats.max_health
	health = max_health
	body_radius = stats.body_radius
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var dark := BaseKit.mat("peca_escura")
	var steel := BaseKit.mat("peca")
	var hazard := BaseKit.mat("aviso")
	# Base octogonal chanfrada, corpo afunilado e tampa inclinada.
	_piece(SentinelaModelo.bloco(2.6, 0.5, 2.6, 0.45), dark, Vector3(0, 0.25, 0))
	_piece(SentinelaModelo.bloco(2.2, 2.4, 2.2, 0.5, Vector2(0.8, 0.8)), steel, Vector3(0, 1.7, 0))
	_piece(SentinelaModelo.bloco(1.9, 0.18, 1.9, 0.3), hazard, Vector3(0, 0.58, 0))
	_glow = StandardMaterial3D.new()
	_glow.albedo_color = Color(0.1, 0.1, 0.12)
	_glow.emission_enabled = true
	_glow.emission = Color(0.3, 0.8, 1.0)
	_glow.emission_energy_multiplier = 3.0
	# Três bobinas em volta de um eixo central que gira.
	var axis := Node3D.new()
	axis.position = Vector3(0, 3.0, 0)
	visual.add_child(axis)
	_coils.append(axis)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.28
	cm.height = 1.6
	core.mesh = cm
	core.material_override = _glow
	core.position.y = 0.6
	axis.add_child(core)
	for i in 3:
		var a := TAU * i / 3.0
		var torus := TorusMesh.new()
		torus.inner_radius = 0.45
		torus.outer_radius = 0.6
		var ring := MeshInstance3D.new()
		ring.mesh = torus
		ring.material_override = steel
		ring.position = Vector3(0, 0.2 + i * 0.45, 0)
		ring.rotation.x = 0.35 * sin(a)
		axis.add_child(ring)
	# Cabos que descem do teto até o gerador.
	for s in [-1.0, 1.0]:
		var cable := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.09
		c.bottom_radius = 0.09
		c.height = 5.0
		cable.mesh = c
		cable.material_override = dark
		cable.position = Vector3(0.75 * s, 5.4, 0.6)
		cable.rotation.z = 0.12 * s
		visual.add_child(cable)
	var light := OmniLight3D.new()
	light.light_color = Color(0.4, 0.8, 1.0)
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.position = Vector3(0, 3.6, 0)
	light.name = "Luz"
	visual.add_child(light)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 3.2, 2.4)
	shape.shape = box
	shape.position.y = 1.6
	add_child(shape)
	active = false


func _piece(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	visual.add_child(mi)
	return mi


func activate() -> void:
	active = true


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_t += delta
	_coils[0].rotation.y += delta * 2.5
	var hurt := 1.0 - health / max_health
	_glow.emission_energy_multiplier = 3.0 + sin(_t * (4.0 + hurt * 20.0)) * (0.5 + hurt * 2.0)


func take_damage(amount: float, source: Node = null, info: Dictionary = {}) -> float:
	if is_dead:
		return 0.0
	active = true
	var dealt := super.take_damage(amount, source, info)
	_glow.emission = Color(1, 1, 1)
	var tw := create_tween()
	tw.tween_property(_glow, "emission", Color(0.3, 0.8, 1.0).lerp(Color(1, 0.3, 0.2), 1.0 - health / max_health), 0.12)
	return dealt


func _react_to_hit(_strength: int, _dir: Vector3, _source: Node, _info: Dictionary, _killed: bool) -> void:
	pass


func push(_dir: Vector3, _meters: float) -> void:
	pass


func freeze(_seconds: float) -> void:
	pass


func tick_visual_feedback(_delta: float) -> void:
	pass


func _on_health_depleted(_source: Node) -> void:
	is_dead = true
	remove_from_group("enemies")
	collision_layer = Game.LAYER_WORLD
	_glow.emission = Color(0.05, 0.05, 0.05)
	_glow.emission_energy_multiplier = 0.0
	(visual.get_node("Luz") as OmniLight3D).light_energy = 0.0
	var c := global_position + Vector3(0, 2.4, 0)
	Game.flash_ring(Vector3(c.x, 0.06, c.z), 3.0, Color(0.4, 0.85, 1.0, 0.85), 0.4)
	var s := SphereMesh.new()
	s.radius = 1.4
	s.height = 2.8
	var orb := Game.flash_shape(s, Transform3D(Basis.IDENTITY, c), Color(0.8, 0.95, 1.0, 0.85), 0.3)
	if orb != null:
		orb.create_tween().tween_property(orb, "scale", Vector3.ONE * 1.8, 0.3)
	Game.shake(0.35, 0.3)
	var tw := create_tween()
	tw.tween_property(_coils[0], "rotation:z", 0.6, 0.4).set_trans(Tween.TRANS_BOUNCE)
	died.emit()
	destroyed.emit()
