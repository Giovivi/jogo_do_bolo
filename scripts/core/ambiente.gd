class_name Ambiente
extends Node
## Som de fundo de um lugar, sem soar repetido:
## - uma base longa (45 a 60 s) em loop, que começa num ponto sorteado;
## - por cima, sons soltos (pássaros, passos, vapor...) sorteados: intervalo,
##   variação, volume, altura (até 2 semitons) e posição em volta da câmera.
## Os sons são gravações prontas de bibliotecas livres (ver assets/sons/CREDITOS.md),
## preparadas por tools/sons/amb_prontos.py (tabela AMB lá = tabela aqui).

## local: [nome, intervalo mín (s), intervalo máx (s), volume mín, volume máx]
const EVENTOS := {
	"selva": [
		["passaros", 3.0, 8.0, 0.32, 0.79],
		["folhas", 6.0, 14.0, 0.25, 0.56],
		["insetos", 10.0, 22.0, 0.20, 0.40],
	],
	"escola": [
		["passos", 8.0, 18.0, 0.25, 0.50],
		["porta", 15.0, 35.0, 0.20, 0.40],
		["sino", 45.0, 90.0, 0.25, 0.40],
		["papel", 10.0, 25.0, 0.20, 0.40],
		["passaro", 12.0, 30.0, 0.16, 0.32],
	],
	"base": [
		["bipes", 4.0, 10.0, 0.20, 0.40],
		["vapor", 12.0, 28.0, 0.20, 0.40],
		["metal", 14.0, 30.0, 0.16, 0.32],
		["radio", 18.0, 40.0, 0.16, 0.32],
		["porta", 25.0, 50.0, 0.20, 0.40],
		["servo", 15.0, 35.0, 0.16, 0.32],
	],
	"fabrica": [
		["prensa", 6.0, 14.0, 0.25, 0.50],
		["correntes", 10.0, 24.0, 0.20, 0.40],
		["vapor", 10.0, 22.0, 0.20, 0.40],
		["metal", 8.0, 20.0, 0.16, 0.32],
		["bip", 14.0, 30.0, 0.16, 0.32],
	],
}
const BED_DB := -6.0
const EVENT_DB := 2.0

var place: String = ""
var _bed: AudioStreamPlayer
var _timers: Array = [] # [segundos até o próximo, índice do evento]


static func create(where: String) -> Ambiente:
	var a := Ambiente.new()
	a.name = "Ambiente"
	a.place = where
	return a


func _ready() -> void:
	var list := Sfx.streams("amb_%s_cama" % place)
	if not list.is_empty():
		var s: AudioStream = list[0]
		if s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		_bed = AudioStreamPlayer.new()
		_bed.stream = s
		_bed.bus = Sfx.BUS_AMB
		_bed.volume_db = -40.0
		add_child(_bed)
		_bed.play(randf() * s.get_length())
		_bed.create_tween().tween_property(_bed, "volume_db", BED_DB, 2.0)
	var ev: Array = EVENTOS.get(place, [])
	for i in ev.size():
		# Primeiro toque espalhado, para não começarem juntos.
		_timers.append([randf_range(0.5, float(ev[i][2]) * 0.6), i])


func _process(delta: float) -> void:
	var ev: Array = EVENTOS.get(place, [])
	for tm in _timers:
		tm[0] -= delta
		if tm[0] <= 0.0:
			var e: Array = ev[tm[1]]
			_fire(e)
			tm[0] = randf_range(float(e[1]), float(e[2]))


func _fire(e: Array) -> void:
	var cam := get_viewport().get_camera_3d()
	var vol := randf_range(float(e[3]), float(e[4]))
	var db := linear_to_db(vol) + EVENT_DB
	var semis := randf_range(-2.0, 2.0)
	var sound := "amb_%s_%s" % [place, e[0]]
	var at: Variant = null
	if cam != null:
		# Em volta da câmera, a 6 a 14 m, para vir de um lado ou do outro.
		var ang := randf() * TAU
		var dist := randf_range(6.0, 14.0)
		at = cam.global_position + Vector3(cos(ang) * dist, randf_range(-1.0, 3.0), sin(ang) * dist)
	var p := Sfx.play(sound, at, db, 0.0, 0.0, 2, Sfx.BUS_AMB)
	if p != null:
		p.set("pitch_scale", pow(2.0, semis / 12.0))
		if p is AudioStreamPlayer3D:
			# Ambiente perde pouco com a distância.
			(p as AudioStreamPlayer3D).unit_size = 18.0
			(p as AudioStreamPlayer3D).attenuation_filter_db = -4.0
