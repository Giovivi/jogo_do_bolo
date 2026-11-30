class_name BossBar
extends CanvasLayer
## Barra do chefe no alto da tela (no estilo da HUD: inclinada e em
## segmentos). Mostra o nome, a fase, as marcas de 66% e 33%, o escudo
## adaptativo (cor do herói) e as placas que o Feixe ainda não cortou.
## A regra "sem barra em cima dos personagens" continua valendo.

var boss: Sentinela
var _bar: Bar
var _phase: Label
var _info: Label


func _ready() -> void:
	layer = 6
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -430
	box.offset_right = 430
	box.offset_top = 18
	box.add_theme_constant_override("separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var name_l := UIStyle.title("Sentinela Ômega", 30)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_l)
	_phase = UIStyle.label("", 22, UIStyle.LAMP)
	_phase.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(_phase)
	_bar = Bar.new()
	_bar.custom_minimum_size = Vector2(860, 26)
	box.add_child(_bar)
	_info = UIStyle.label("", 18, UIStyle.PAPER, 6)
	box.add_child(_info)


func _process(_d: float) -> void:
	if boss == null or not is_instance_valid(boss):
		return
	_bar.value = boss.health / boss.max_health
	_bar.phase_color = SentinelaModelo.FASE_COR[boss.phase]
	_phase.text = "FASE %d · %s" % [boss.phase + 1, Sentinela.NOMES_FASE[boss.phase]]
	var parts: Array[String] = []
	if boss.shield_hero != "":
		parts.append("Escudo contra %s: troque de herói" % boss.shield_hero)
	var placas := int(boss.plates["l"] > 0.0) + int(boss.plates["r"] > 0.0)
	if placas > 0:
		parts.append("Placas: %d (Feixe corta)" % placas)
	_info.text = "   ·   ".join(parts)


class Bar extends Control:
	var value := 1.0
	var phase_color := Color(0.3, 0.75, 1.0)
	var _shown := 1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		# Rastro branco que desce devagar até a vida atual.
		_shown = move_toward(_shown, value, delta * 0.25) if _shown > value else value
		queue_redraw()

	func _draw() -> void:
		var k := size.y * 0.8
		var b := 3.0
		var full := PackedVector2Array([Vector2(k, 0), Vector2(size.x, 0), Vector2(size.x - k, size.y), Vector2(0, size.y)])
		var sh := PackedVector2Array()
		for p in full:
			sh.append(p + Vector2(4, 4))
		draw_colored_polygon(sh, UIStyle.INK)
		draw_colored_polygon(full, UIStyle.EMPTY)
		var w := size.x - k
		for pair in [[_shown, Color(1, 1, 1, 0.85)], [value, phase_color]]:
			var f: float = clampf(pair[0], 0.0, 1.0)
			if f * w > 1.0:
				var x := w * f
				draw_colored_polygon(PackedVector2Array([Vector2(k + b, b), Vector2(k + x - b, b), Vector2(x - b, size.y - b), Vector2(b, size.y - b)]), pair[1])
		# Marcas das trocas de fase (66% e 33%).
		for m in [0.66, 0.33]:
			var x := w * float(m)
			draw_line(Vector2(k + x, 0), Vector2(x, size.y), UIStyle.INK, 4.0)
		draw_polyline(PackedVector2Array([full[0], full[1], full[2], full[3], full[0]]), UIStyle.INK, 3.0)
