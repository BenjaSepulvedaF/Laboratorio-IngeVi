extends Button

# Ranura de inventario con soporte de arrastrar y soltar (estilo Minecraft)
# y selección por clic como respaldo para teclado/mando.

signal pulsada(indice: int)
signal soltada_en_ranura(desde: int, hasta: int)

var indice := 0
var item_actual: Dictionary = {}
var seleccionada := false
var hover_arrastre := false
var estilo_normal: StyleBoxFlat
var estilo_hover: StyleBoxFlat
var tween_pulso: Tween


func _ready() -> void:
	custom_minimum_size = Vector2(124, 52)
	pivot_offset = custom_minimum_size * 0.5
	add_theme_font_size_override("font_size", 12)

	estilo_normal = StyleBoxFlat.new()
	estilo_normal.bg_color = Color(0.11, 0.12, 0.15, 0.92)
	estilo_normal.border_color = Color(0.42, 0.44, 0.5, 0.85)
	estilo_normal.set_border_width_all(2)
	estilo_normal.set_corner_radius_all(6)

	estilo_hover = estilo_normal.duplicate()
	estilo_hover.bg_color = Color(0.17, 0.18, 0.22, 0.96)
	estilo_hover.border_color = Color(0.78, 0.72, 0.46, 0.95)

	add_theme_stylebox_override("normal", estilo_normal)
	add_theme_stylebox_override("hover", estilo_hover)
	add_theme_stylebox_override("pressed", estilo_hover)
	add_theme_stylebox_override("focus", estilo_hover)

	pressed.connect(func(): pulsada.emit(indice))


func configurar(nuevo_indice: int) -> void:
	indice = nuevo_indice
	actualizar({}, false)


func actualizar(item: Dictionary, esta_seleccionada: bool) -> void:
	item_actual = item.duplicate(true)
	seleccionada = esta_seleccionada
	var texto_item := "—"
	if not item_actual.is_empty():
		var cantidad := int(item_actual.get("cantidad", 1))
		var nombre := str(item_actual.get("nombre", "Objeto"))
		texto_item = nombre if cantidad == 1 else "%s x%d" % [nombre, cantidad]
	text = "%d. %s" % [indice + 1, texto_item]
	_refrescar_apariencia()


func animar_llegada() -> void:
	if tween_pulso:
		tween_pulso.kill()
	pivot_offset = size * 0.5
	scale = Vector2(1.14, 1.14)
	tween_pulso = create_tween()
	tween_pulso.tween_property(self, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refrescar_apariencia() -> void:
	if estilo_normal == null:
		return
	if hover_arrastre:
		estilo_normal.border_color = Color(0.45, 0.92, 0.65, 1.0)
		estilo_normal.bg_color = Color(0.14, 0.22, 0.18, 0.96)
	elif seleccionada:
		estilo_normal.border_color = Color(1.0, 0.84, 0.3, 1.0)
		estilo_normal.bg_color = Color(0.2, 0.18, 0.12, 0.96)
	elif not item_actual.is_empty():
		estilo_normal.border_color = Color(0.75, 0.64, 0.34, 0.95)
		estilo_normal.bg_color = Color(0.14, 0.14, 0.17, 0.95)
	else:
		estilo_normal.border_color = Color(0.42, 0.44, 0.5, 0.85)
		estilo_normal.bg_color = Color(0.1, 0.11, 0.14, 0.9)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_actual.is_empty():
		return null
	var vista_previa := _crear_vista_previa()
	if get_viewport() and get_viewport().gui_is_dragging():
		set_drag_preview(vista_previa)
	else:
		vista_previa.free()
	modulate = Color(1, 1, 1, 0.45)
	return {
		"origen": indice,
		"item": item_actual.duplicate(true),
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	var valido: bool = data is Dictionary and data.has("origen")
	if valido and not hover_arrastre:
		hover_arrastre = true
		_refrescar_apariencia()
		scale = Vector2(1.05, 1.05)
	return valido


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	hover_arrastre = false
	scale = Vector2.ONE
	_refrescar_apariencia()
	if not (data is Dictionary) or not data.has("origen"):
		return
	var desde := int(data["origen"])
	if desde != indice:
		soltada_en_ranura.emit(desde, indice)
		animar_llegada()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		hover_arrastre = false
		modulate = Color.WHITE
		scale = Vector2.ONE
		_refrescar_apariencia()
	elif what == NOTIFICATION_MOUSE_EXIT and hover_arrastre:
		hover_arrastre = false
		scale = Vector2.ONE
		_refrescar_apariencia()


func _crear_vista_previa() -> Control:
	var contenedor := Control.new()
	contenedor.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tarjeta := PanelContainer.new()
	tarjeta.custom_minimum_size = Vector2(128, 48)
	tarjeta.position = -tarjeta.custom_minimum_size * 0.5
	tarjeta.pivot_offset = tarjeta.custom_minimum_size * 0.5
	tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.16, 0.15, 0.2, 0.96)
	estilo.border_color = Color(1.0, 0.82, 0.32, 1.0)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	estilo.shadow_color = Color(0, 0, 0, 0.55)
	estilo.shadow_size = 8
	tarjeta.add_theme_stylebox_override("panel", estilo)

	var etiqueta := Label.new()
	var cantidad := int(item_actual.get("cantidad", 1))
	var nombre := str(item_actual.get("nombre", "Objeto"))
	etiqueta.text = nombre if cantidad == 1 else "%s x%d" % [nombre, cantidad]
	etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	etiqueta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	etiqueta.add_theme_font_size_override("font_size", 13)
	etiqueta.add_theme_color_override("font_color", Color(1.0, 0.94, 0.72))
	etiqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tarjeta.add_child(etiqueta)

	contenedor.add_child(tarjeta)

	# Animación de levantamiento suave estilo Minecraft al empezar a arrastrar.
	tarjeta.scale = Vector2(0.88, 0.88)
	tarjeta.rotation_degrees = -4.0
	var tw := tarjeta.create_tween()
	tw.set_parallel(true)
	tw.tween_property(tarjeta, "scale", Vector2(1.08, 1.08), 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(tarjeta, "rotation_degrees", 0.0, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	return contenedor
