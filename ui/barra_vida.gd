extends Control

# Barra de vida con diseño adaptable según el nivel ("cueva" o "volcan")
# y feedback visual reactivo ante daño o curación (patrón Observer).

var tema := "volcan"
var vida_actual := 100
var vida_maxima := 100
var flash_intensidad := 0.0
var flash_color := Color(1.0, 0.25, 0.2)
var desplazamiento_sacudida := Vector2.ZERO
var tween_reaccion: Tween
var etiqueta_valor: Label


func _ready() -> void:
	custom_minimum_size = Vector2(330, 56)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = custom_minimum_size * 0.5

	etiqueta_valor = Label.new()
	etiqueta_valor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	etiqueta_valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta_valor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta_valor.add_theme_font_size_override("font_size", 14)
	etiqueta_valor.add_theme_color_override("font_color", Color(0.98, 0.95, 0.9))
	etiqueta_valor.add_theme_color_override("font_outline_color", Color(0.04, 0.03, 0.05, 0.98))
	etiqueta_valor.add_theme_constant_override("outline_size", 4)
	etiqueta_valor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(etiqueta_valor)
	_actualizar_texto()


# Se suscribe al componente Salud del jugador (la misma señal que usa la barra
# de calor del volcán): la barra solo se redibuja cuando la salud avisa.
func conectar(salud: Salud) -> void:
	salud.cambiada.connect(_on_salud_cambiada)
	actualizar_vida(ceili(salud.actual), int(salud.maximo), 0)


func _on_salud_cambiada(actual: float, maximo: float, diferencia: float) -> void:
	# Las variaciones menores a 1 punto no disparan el destello ni la sacudida.
	var aviso := 0 if absf(diferencia) < 1.0 else int(signf(diferencia) * maxf(1.0, absf(diferencia)))
	actualizar_vida(ceili(actual), int(maximo), aviso)


func establecer_tema(nuevo_tema: String) -> void:
	tema = nuevo_tema
	queue_redraw()


func actualizar_vida(actual: int, maximo: int, delta_vida: int = 0) -> void:
	vida_actual = maxi(0, actual)
	vida_maxima = maxi(1, maximo)
	_actualizar_texto()
	if delta_vida != 0:
		_reproducir_feedback(delta_vida)
	queue_redraw()


func _actualizar_texto() -> void:
	if etiqueta_valor != null:
		etiqueta_valor.text = "VIDA  %d / %d" % [vida_actual, vida_maxima]


func _reproducir_feedback(delta_vida: int) -> void:
	if tween_reaccion:
		tween_reaccion.kill()
	flash_color = Color(1.0, 0.2, 0.15) if delta_vida < 0 else Color(0.35, 1.0, 0.55)
	flash_intensidad = 1.0
	scale = Vector2(1.07, 1.1)
	tween_reaccion = create_tween()
	tween_reaccion.set_parallel(true)
	tween_reaccion.tween_property(self, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween_reaccion.tween_method(func(v: float) -> void:
		flash_intensidad = v
		queue_redraw()
	, 1.0, 0.0, 0.35)
	if delta_vida < 0:
		tween_reaccion.tween_method(func(v: float) -> void:
			desplazamiento_sacudida = Vector2(sin(v * PI * 6.0) * 5.0 * (1.0 - v), 0.0)
			queue_redraw()
		, 0.0, 1.0, 0.28)
	else:
		desplazamiento_sacudida = Vector2.ZERO


func _draw() -> void:
	var off := desplazamiento_sacudida
	var rect_base := Rect2(off + Vector2(18, 13), size - Vector2(36, 26))
	var proporcion := clampf(float(vida_actual) / float(vida_maxima), 0.0, 1.0)

	if tema == "cueva":
		_dibujar_marco_cueva(off, rect_base, proporcion)
	else:
		_dibujar_marco_volcan(off, rect_base, proporcion)


func _dibujar_marco_cueva(off: Vector2, rect_base: Rect2, proporcion: float) -> void:
	var w := size.x
	var h := size.y

	# Silueta principal de roca irregular (marco de cueva).
	var poligono_roca := PackedVector2Array([
		off + Vector2(14, 5),
		off + Vector2(w * 0.14, 2),
		off + Vector2(w * 0.24, 6),
		off + Vector2(w * 0.36, 1),
		off + Vector2(w * 0.50, 4),
		off + Vector2(w * 0.64, 1),
		off + Vector2(w * 0.77, 5),
		off + Vector2(w * 0.88, 2),
		off + Vector2(w - 14, 6),
		off + Vector2(w - 3, 14),
		off + Vector2(w, h * 0.38),
		off + Vector2(w - 4, h * 0.54),
		off + Vector2(w - 1, h * 0.76),
		off + Vector2(w - 12, h - 5),
		off + Vector2(w * 0.85, h - 2),
		off + Vector2(w * 0.72, h - 6),
		off + Vector2(w * 0.58, h - 1),
		off + Vector2(w * 0.43, h - 5),
		off + Vector2(w * 0.29, h - 1),
		off + Vector2(w * 0.16, h - 5),
		off + Vector2(12, h - 4),
		off + Vector2(2, h - 13),
		off + Vector2(4, h * 0.62),
		off + Vector2(0, h * 0.42),
		off + Vector2(3, 14),
	])

	# Sombra proyectada debajo de la piedra.
	var sombra := PackedVector2Array()
	for p in poligono_roca:
		sombra.append(p + Vector2(2, 3))
	draw_colored_polygon(sombra, Color(0.02, 0.02, 0.03, 0.65))

	# Base de piedra oscura y bisel superior iluminado.
	draw_colored_polygon(poligono_roca, Color(0.19, 0.2, 0.24, 0.98))
	draw_polyline(PackedVector2Array([
		poligono_roca[0], poligono_roca[1], poligono_roca[2], poligono_roca[3],
		poligono_roca[4], poligono_roca[5], poligono_roca[6], poligono_roca[7], poligono_roca[8],
	]), Color(0.45, 0.48, 0.55, 0.85), 2.0, true)

	# Bloques / facetas rocosas laterales para dar volumen de caverna.
	var bloque_izq := PackedVector2Array([
		off + Vector2(4, 15), off + Vector2(17, 7), off + Vector2(21, h * 0.5),
		off + Vector2(16, h - 7), off + Vector2(5, h - 14), off + Vector2(1, h * 0.45),
	])
	var bloque_der := PackedVector2Array([
		off + Vector2(w - 4, 15), off + Vector2(w - 17, 7), off + Vector2(w - 21, h * 0.5),
		off + Vector2(w - 16, h - 7), off + Vector2(w - 5, h - 14), off + Vector2(w - 1, h * 0.45),
	])
	draw_colored_polygon(bloque_izq, Color(0.26, 0.28, 0.33, 0.98))
	draw_colored_polygon(bloque_der, Color(0.24, 0.26, 0.31, 0.98))

	# Parches sutiles de musgo de cueva sobre algunas aristas.
	draw_colored_polygon(PackedVector2Array([
		off + Vector2(w * 0.14, 3), off + Vector2(w * 0.23, 6), off + Vector2(w * 0.19, 11), off + Vector2(w * 0.12, 9),
	]), Color(0.18, 0.33, 0.2, 0.85))
	draw_colored_polygon(PackedVector2Array([
		off + Vector2(w * 0.72, h - 6), off + Vector2(w * 0.82, h - 4), off + Vector2(w * 0.79, h - 11), off + Vector2(w * 0.7, h - 10),
	]), Color(0.16, 0.3, 0.18, 0.85))

	# Contorno exterior rocoso.
	var borde := poligono_roca.duplicate()
	borde.append(poligono_roca[0])
	draw_polyline(borde, Color(0.08, 0.08, 0.1, 0.98), 2.0, true)

	# Grietas en la roca.
	draw_polyline(PackedVector2Array([off + Vector2(w * 0.36, 2), off + Vector2(w * 0.38, 8), off + Vector2(w * 0.35, 12)]), Color(0.08, 0.09, 0.11, 0.9), 1.5)
	draw_polyline(PackedVector2Array([off + Vector2(w * 0.58, h - 2), off + Vector2(w * 0.56, h - 8), off + Vector2(w * 0.59, h - 12)]), Color(0.08, 0.09, 0.11, 0.9), 1.5)

	# Cavidad interior profunda donde va la vida.
	draw_rect(rect_base, Color(0.05, 0.05, 0.07, 0.98))
	draw_rect(Rect2(rect_base.position, Vector2(rect_base.size.x, 3.0)), Color(0.01, 0.01, 0.02, 0.85))

	# Relleno de vida rubí con brillo superior y marcas de cuartos (25%, 50%, 75%).
	if proporcion > 0.0:
		var ancho_fill := rect_base.size.x * proporcion
		var rect_fill := Rect2(rect_base.position, Vector2(ancho_fill, rect_base.size.y))
		var color_fill := Color(0.75, 0.12, 0.17).lerp(flash_color, flash_intensidad * 0.75)
		draw_rect(rect_fill, color_fill)
		draw_rect(Rect2(rect_fill.position, Vector2(ancho_fill, 5.0)), color_fill.lightened(0.3))
		draw_rect(Rect2(rect_fill.position + Vector2(0, rect_fill.size.y - 4.0), Vector2(ancho_fill, 4.0)), color_fill.darkened(0.35))

	for frac: float in [0.25, 0.5, 0.75]:
		var mx: float = rect_base.position.x + rect_base.size.x * frac
		draw_line(Vector2(mx, rect_base.position.y + 2.0), Vector2(mx, rect_base.end.y - 2.0), Color(0.07, 0.06, 0.08, 0.5), 1.5)

	# Estalactitas colgando del borde superior y estalagmitas en el inferior.
	for dato in [
		[0.18, 7.0, 5.0],
		[0.34, 9.0, 4.5],
		[0.52, 6.5, 4.0],
		[0.68, 8.5, 5.0],
		[0.83, 6.0, 4.0],
	]:
		var sx: float = rect_base.position.x + rect_base.size.x * float(dato[0])
		var alto_pico: float = float(dato[1])
		var ancho_pico: float = float(dato[2])
		draw_colored_polygon(PackedVector2Array([
			Vector2(sx - ancho_pico, rect_base.position.y - 1.0),
			Vector2(sx + ancho_pico, rect_base.position.y - 1.0),
			Vector2(sx, rect_base.position.y + alto_pico),
		]), Color(0.28, 0.3, 0.36, 0.96))

	for dato_inf in [
		[0.27, 5.5, 4.0],
		[0.61, 6.0, 4.5],
		[0.77, 5.0, 3.5],
	]:
		var ix: float = rect_base.position.x + rect_base.size.x * float(dato_inf[0])
		var alto_inf: float = float(dato_inf[1])
		var ancho_inf: float = float(dato_inf[2])
		draw_colored_polygon(PackedVector2Array([
			Vector2(ix - ancho_inf, rect_base.end.y + 1.0),
			Vector2(ix + ancho_inf, rect_base.end.y + 1.0),
			Vector2(ix, rect_base.end.y - alto_inf),
		]), Color(0.24, 0.26, 0.31, 0.96))

	# Pequeños cristales luminosos incrustados en los bloques laterales de roca.
	var cristal_izq := PackedVector2Array([
		off + Vector2(6, h * 0.5 - 8), off + Vector2(13, h * 0.5 - 2),
		off + Vector2(10, h * 0.5 + 8), off + Vector2(4, h * 0.5 + 2),
	])
	var cristal_der := PackedVector2Array([
		off + Vector2(w - 6, h * 0.5 - 8), off + Vector2(w - 13, h * 0.5 - 2),
		off + Vector2(w - 10, h * 0.5 + 8), off + Vector2(w - 4, h * 0.5 + 2),
	])
	draw_colored_polygon(cristal_izq, Color(0.95, 0.68, 0.22, 0.95))
	draw_colored_polygon(cristal_der, Color(0.95, 0.68, 0.22, 0.95))

	if flash_intensidad > 0.01:
		draw_rect(rect_base, Color(flash_color.r, flash_color.g, flash_color.b, flash_intensidad * 0.45), false, 2.5)


func _dibujar_marco_volcan(off: Vector2, rect_base: Rect2, proporcion: float) -> void:
	var marco := Rect2(off + Vector2(2, 4), size - Vector2(4, 8))
	draw_rect(marco, Color(0.11, 0.07, 0.08, 0.94))
	draw_rect(marco, Color(0.85, 0.38, 0.15, 0.9), false, 2.0)
	draw_rect(rect_base, Color(0.05, 0.03, 0.04, 0.95))
	if proporcion > 0.0:
		var ancho_fill := rect_base.size.x * proporcion
		var rect_fill := Rect2(rect_base.position, Vector2(ancho_fill, rect_base.size.y))
		var color_fill := Color(0.92, 0.28, 0.12).lerp(flash_color, flash_intensidad * 0.75)
		draw_rect(rect_fill, color_fill)
		draw_rect(Rect2(rect_fill.position, Vector2(ancho_fill, 4.0)), color_fill.lightened(0.25))
