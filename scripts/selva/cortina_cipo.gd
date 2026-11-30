class_name CortinaCipo
extends Node3D
## Cortina grossa de cipós fechando uma passagem: só a rajada (E) da
## Mistral abre. Os cipós voam para longe e a colisão some.

signal aberta

@export var largura: float = 5.0
@export var altura: float = 4.5
var aberta_ja: bool = false
var _corpo: StaticBody3D
var _fios: Array[MeshInstance3D] = []


func _ready() -> void:
	add_to_group("rajada_alvos")
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Viga de madeira podre no alto, de onde os cipós caem.
	var vp := PackedVector3Array([Vector3(-largura * 0.6, altura, 0), Vector3(0, altura + 0.2, 0), Vector3(largura * 0.6, altura - 0.1, 0)])
	var vr := PackedFloat32Array([0.22, 0.2, 0.18])
	SelvaKit._mi(self, SelvaKit.sweep(vp, vr, vr, 8, 0.1, 3), SelvaKit.mat("tronco_caido"))
	var hm := SelvaKit.malha("hera")
	var n := int(largura * 7.0)
	for k in n:
		var x := -largura * 0.5 + largura * (k + rng.randf()) / n
		var mi := MeshInstance3D.new()
		mi.mesh = hm
		mi.material_override = SelvaKit.mat("hera")
		mi.position = Vector3(x, 0.0, rng.randf_range(-0.35, 0.35))
		mi.scale = Vector3(rng.randf_range(0.8, 1.2), altura, 1.0)
		mi.rotation.y = rng.randf_range(-0.6, 0.6)
		add_child(mi)
		_fios.append(mi)
	var box := BoxShape3D.new()
	box.size = Vector3(largura, altura, 0.8)
	_corpo = SelvaKit._solid(self, box, Transform3D(Basis(), Vector3(0, altura * 0.5, 0)))


func on_gust(source: Node3D) -> void:
	if aberta_ja:
		return
	aberta_ja = true
	_corpo.queue_free()
	var dir := global_position - source.global_position
	dir.y = 0.0
	dir = dir.normalized()
	var local := global_transform.basis.inverse() * dir
	for mi in _fios:
		var tw := mi.create_tween().set_parallel()
		var alvo := mi.position + local * randf_range(3.0, 6.0) + Vector3(randf_range(-1, 1), randf_range(1.0, 3.0), 0)
		tw.tween_property(mi, "position", alvo, 0.7).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "rotation", mi.rotation + Vector3(randf_range(-2, 2), randf_range(-2, 2), randf_range(-2, 2)), 0.7)
		tw.tween_property(mi, "scale", Vector3(0.01, 0.01, 0.01), 0.7).set_delay(0.2)
		tw.chain().tween_callback(mi.queue_free)
	_fios.clear()
	Game.message("A rajada da Mistral abriu a cortina de cipós!", 3.0)
	aberta.emit()
