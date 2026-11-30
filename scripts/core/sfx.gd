extends Node
## Autoload "Sfx": efeitos sonoros e som ambiente.
##
## - Sfx.play("nome", posição) toca res://assets/sons/nome.ogg. Se existirem
##   nome_1.ogg, nome_2.ogg..., sorteia uma variação (sem repetir a última).
## - Com posição, o som é 3D (mais baixo longe da câmera); sem posição, é 2D.
## - Cada toque varia um pouco a altura, para golpes repetidos não cansarem.
## - Sfx.loop("nome", nó) toca contínuo preso a um nó; Sfx.stop_loop() some suave.
## - Volumes: barramentos "Efeitos" e "Ambiente" (0 a 1), ajustados nas Opções.
## Créditos dos sons prontos em assets/sons/CREDITOS.md.

const DIR := "res://assets/sons/"
const BUS_SFX := "Efeitos"
const BUS_AMB := "Ambiente"

## Guardados aqui para valer depois de recarregar a cena.
static var sfx_volume: float = 0.8
static var amb_volume: float = 0.7

var _cache: Dictionary = {}     # nome -> Array[AudioStream] (variações)
var _last_variant: Dictionary = {}
var _last_time: Dictionary = {} # nome -> segundos (evita empilhar o mesmo som)
var _playing: Dictionary = {}   # nome -> quantos tocando agora


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(BUS_SFX)
	_ensure_bus(BUS_AMB)
	apply_volumes()


func _ensure_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) >= 0:
		return
	AudioServer.add_bus()
	var i := AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus_name)
	AudioServer.set_bus_send(i, "Master")


func apply_volumes() -> void:
	_set_bus(BUS_SFX, sfx_volume)
	_set_bus(BUS_AMB, amb_volume)


func _set_bus(bus_name: String, v: float) -> void:
	var i := AudioServer.get_bus_index(bus_name)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, v <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Todas as variações de um som (nome.ogg ou nome_1.ogg, nome_2.ogg...).
func streams(sound: String) -> Array:
	if _cache.has(sound):
		return _cache[sound]
	var list: Array = []
	var single := DIR + sound + ".ogg"
	if ResourceLoader.exists(single):
		list.append(load(single))
	else:
		var i := 1
		while ResourceLoader.exists(DIR + "%s_%d.ogg" % [sound, i]):
			list.append(load(DIR + "%s_%d.ogg" % [sound, i]))
			i += 1
	_cache[sound] = list
	return list


func _pick(sound: String) -> AudioStream:
	var list := streams(sound)
	if list.is_empty():
		return null
	if list.size() == 1:
		return list[0]
	var last: int = _last_variant.get(sound, -1)
	var k := randi() % list.size()
	if k == last:
		k = (k + 1) % list.size()
	_last_variant[sound] = k
	return list[k]


## Toca um efeito. at = Vector3 para som 3D, ou null para 2D (interface).
## min_gap: intervalo mínimo entre dois toques do mesmo som (s).
## max_voices: quantos do mesmo som podem tocar ao mesmo tempo.
func play(sound: String, at: Variant = null, volume_db: float = 0.0, pitch_jitter: float = 0.04,
		min_gap: float = 0.05, max_voices: int = 4, bus: String = BUS_SFX, parent_override: Node = null) -> Node:
	var t := _now()
	if t - float(_last_time.get(sound, -10.0)) < min_gap:
		return null
	if int(_playing.get(sound, 0)) >= max_voices:
		return null
	var stream := _pick(sound)
	if stream == null:
		return null
	_last_time[sound] = t
	var p: Node
	var parent: Node = Game.world_root if Game.world_root != null and is_instance_valid(Game.world_root) else self
	if parent_override != null:
		parent = parent_override
	if at is Vector3:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = stream
		p3.bus = bus
		p3.volume_db = volume_db
		p3.unit_size = 9.0
		p3.max_db = 3.0
		p3.max_distance = 45.0
		p3.attenuation_filter_cutoff_hz = 9000.0
		p3.attenuation_filter_db = -12.0
		p3.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
		parent.add_child(p3)
		p3.global_position = at
		p3.play()
		p = p3
	else:
		var p2 := AudioStreamPlayer.new()
		p2.stream = stream
		p2.bus = bus
		p2.volume_db = volume_db
		p2.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
		parent.add_child(p2)
		p2.play()
		p = p2
	_playing[sound] = int(_playing.get(sound, 0)) + 1
	p.connect("finished", _on_finished.bind(p, sound))
	p.tree_exiting.connect(_on_gone.bind(p, sound))
	return p


## Efeito de interface: 2D e funciona com o jogo pausado.
func ui(sound: String, volume_db: float = -4.0) -> void:
	play(sound, null, volume_db, 0.02, 0.03, 3, BUS_SFX, self)


func _on_finished(p: Node, _sound: String) -> void:
	if is_instance_valid(p):
		p.queue_free()


func _on_gone(p: Node, sound: String) -> void:
	if p.has_meta("counted_out"):
		return
	p.set_meta("counted_out", true)
	_playing[sound] = maxi(0, int(_playing.get(sound, 1)) - 1)


## Som contínuo preso a um nó 3D (laser, furacão). Devolve o player.
func loop(sound: String, follow: Node3D, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var stream := _pick(sound)
	if stream == null or follow == null:
		return null
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	var p := AudioStreamPlayer3D.new()
	p.stream = stream
	p.bus = BUS_SFX
	p.unit_size = 9.0
	p.max_distance = 45.0
	p.volume_db = -30.0
	follow.add_child(p)
	p.play(randf() * stream.get_length() * 0.9)
	p.create_tween().tween_property(p, "volume_db", volume_db, 0.12)
	return p


func stop_loop(p: AudioStreamPlayer3D, fade: float = 0.25) -> void:
	if p == null or not is_instance_valid(p):
		return
	var tw := p.create_tween()
	tw.tween_property(p, "volume_db", -40.0, fade)
	tw.tween_callback(p.queue_free)
