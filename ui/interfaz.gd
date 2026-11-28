extends CanvasLayer

signal jugar_solicitado
signal reinicio_solicitado
signal pausa_solicitada

const SONIDO_CLICK = preload("res://assets/audio/click_menu.wav")
const SONIDO_PAUSA = preload("res://assets/audio/pausa.wav")
const SONIDO_VICTORIA = preload("res://assets/audio/victoria.wav")
const BARRA_VIDA = preload("res://ui/barra_vida.gd")
const RANURAS_INVENTARIO := 4

var fondo: ColorRect
var titulo: Label
var acento_menu: Label
var descripcion: Label
var boton_principal: Button
var encabezado_nivel: Label
var objetivo: Label
var ayuda_borde: Label
var ayuda_controles: Label
var hud: MarginContainer
var barra_vida: Control
var contenedor_inventario: VBoxContainer
var ranuras_inventario: Array[PanelContainer] = []
var estilos_ranuras: Array[StyleBoxFlat] = []
var etiquetas_inventario: Array[Label] = []
var estilos_panel: StyleBoxFlat
var tema_actual := "volcan"
var menu_actual := "INICIO"
var sonido_pausa: AudioStreamPlayer
var sonido_victoria: AudioStreamPlayer


func _ready() -> void:
	# Always: la interfaz (y sus sonidos) funciona con el juego en pausa.
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	_construir()
	sonido_pausa = _reproductor(SONIDO_PAUSA)
	sonido_victoria = _reproductor(SONIDO_VICTORIA)


func _reproductor(sonido: AudioStream) -> AudioStreamPlayer:
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = sonido
	reproductor.volume_db = -3.0
	reproductor.bus = &"SFX"
	add_child(reproductor)
	return reproductor


func reproducir_pausa() -> void:
	sonido_pausa.play()


func _texto(contenido: String, tamano: int, color: Color) -> Label:
	var texto := Label.new()
	texto.text = contenido
	texto.add_theme_font_size_override("font_size", tamano)
	texto.add_theme_color_override("font_color", color)
	return texto


func _construir() -> void:
	hud = MarginContainer.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_theme_constant_override("margin_left", 28)
	hud.add_theme_constant_override("margin_top", 24)
	hud.add_theme_constant_override("margin_right", 28)
	hud.add_theme_constant_override("margin_bottom", 24)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(columna)
	var fila_superior := HBoxContainer.new()
	fila_superior.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_child(fila_superior)
	var bloque_objetivo := VBoxContainer.new()
	bloque_objetivo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bloque_objetivo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila_superior.add_child(bloque_objetivo)
	encabezado_nivel = _texto("EL CORAZÓN DEL VOLCÁN", 14, Color(1, 0.7, 0.35))
	bloque_objetivo.add_child(encabezado_nivel)
	objetivo = _texto("Recorre las plataformas y recupera el orbe.", 18, Color(0.95, 0.93, 0.88))
	bloque_objetivo.add_child(objetivo)
	barra_vida = BARRA_VIDA.new()
	fila_superior.add_child(barra_vida)
	var espacio := Control.new()
	espacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	espacio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_child(espacio)
	ayuda_borde = _texto("", 23, Color(0.5, 0.95, 1))
	ayuda_borde.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda_borde.visible = false
	columna.add_child(ayuda_borde)
	_construir_inventario(columna)
	ayuda_controles = _texto("", 14, Color(0.9, 0.87, 0.8))
	columna.add_child(ayuda_controles)
	_actualizar_ayudas()
	Dispositivo.cambiado.connect(func(_mando): _actualizar_ayudas())
	fondo = ColorRect.new()
	fondo.color = Color(0.025, 0.018, 0.025, 0.82)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.add_child(centro)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(530, 0)
	estilos_panel = StyleBoxFlat.new()
	estilos_panel.bg_color = Color(0.075, 0.065, 0.08, 0.97)
	estilos_panel.border_color = Color(0.8, 0.38, 0.16, 0.8)
	estilos_panel.set_border_width_all(1)
	estilos_panel.set_corner_radius_all(14)
	estilos_panel.content_margin_left = 38
	estilos_panel.content_margin_right = 38
	estilos_panel.content_margin_top = 32
	estilos_panel.content_margin_bottom = 32
	panel.add_theme_stylebox_override("panel", estilos_panel)
	centro.add_child(panel)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 18)
	panel.add_child(caja)
	acento_menu = _texto("P A R K O U R   V O L C Á N I C O", 14, Color(1, 0.66, 0.3))
	acento_menu.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(acento_menu)
	titulo = _texto("", 36, Color(1, 0.96, 0.88))
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo)
	descripcion = _texto("", 17, Color(0.78, 0.77, 0.79))
	descripcion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(descripcion)
	boton_principal = Button.new()
	boton_principal.custom_minimum_size = Vector2(0, 48)
	boton_principal.add_theme_font_size_override("font_size", 19)
	boton_principal.pressed.connect(_principal)
	caja.add_child(boton_principal)
	var salir := Button.new()
	salir.text = "Salir"
	salir.custom_minimum_size = Vector2(0, 42)
	salir.pressed.connect(func(): get_tree().quit())
	caja.add_child(salir)


func _construir_inventario(padre: Control) -> void:
	contenedor_inventario = VBoxContainer.new()
	contenedor_inventario.add_theme_constant_override("separation", 4)
	contenedor_inventario.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(contenedor_inventario)
	var etiqueta := _texto("INVENTARIO", 12, Color(0.82, 0.8, 0.75))
	contenedor_inventario.add_child(etiqueta)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenedor_inventario.add_child(fila)
	for i in range(RANURAS_INVENTARIO):
		var ranura := PanelContainer.new()
		ranura.custom_minimum_size = Vector2(124, 40)
		ranura.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var estilo := StyleBoxFlat.new()
		estilo.bg_color = Color(0.09, 0.08, 0.1, 0.85)
		estilo.border_color = Color(0.42, 0.4, 0.45, 0.8)
		estilo.set_border_width_all(2)
		estilo.set_corner_radius_all(6)
		estilo.content_margin_left = 8
		estilo.content_margin_right = 8
		estilo.content_margin_top = 4
		estilo.content_margin_bottom = 4
		ranura.add_theme_stylebox_override("panel", estilo)
		var texto_ranura := _texto("—", 13, Color(0.55, 0.55, 0.58))
		texto_ranura.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		texto_ranura.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ranura.add_child(texto_ranura)
		fila.add_child(ranura)
		ranuras_inventario.append(ranura)
		estilos_ranuras.append(estilo)
		etiquetas_inventario.append(texto_ranura)


func configurar_nivel(tema: String) -> void:
	tema_actual = tema
	if tema == "vestibulo":
		barra_vida.visible = false
		contenedor_inventario.visible = true
		encabezado_nivel.text = "VESTÍBULO CENTRAL"
		encabezado_nivel.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	elif tema == "cueva":
		barra_vida.visible = true
		barra_vida.establecer_tema("cueva")
		contenedor_inventario.visible = true
		encabezado_nivel.text = "LA CUEVA DEL CÁLIZ"
		encabezado_nivel.add_theme_color_override("font_color", Color(0.85, 0.72, 0.38))
		acento_menu.text = "M A Z M O R R A   S U B T E R R Á N E A"
		acento_menu.add_theme_color_override("font_color", Color(0.85, 0.72, 0.38))
		estilos_panel.border_color = Color(0.52, 0.56, 0.62, 0.9)
		for estilo in estilos_ranuras:
			estilo.bg_color = Color(0.11, 0.12, 0.14, 0.9)
			estilo.border_color = Color(0.46, 0.49, 0.54, 0.9)
	else:
		barra_vida.visible = true
		barra_vida.establecer_tema("volcan")
		contenedor_inventario.visible = true
		encabezado_nivel.text = "EL CORAZÓN DEL VOLCÁN"
		encabezado_nivel.add_theme_color_override("font_color", Color(1, 0.7, 0.35))
		acento_menu.text = "P A R K O U R   V O L C Á N I C O"
		acento_menu.add_theme_color_override("font_color", Color(1, 0.66, 0.3))
		estilos_panel.border_color = Color(0.8, 0.38, 0.16, 0.8)


func actualizar_vida(actual: int, maximo: int, delta_vida: int = 0) -> void:
	barra_vida.actualizar_vida(actual, maximo, delta_vida)


func actualizar_inventario(objetos: Array[Dictionary]) -> void:
	for i in range(RANURAS_INVENTARIO):
		var ranura := ranuras_inventario[i]
		var estilo := estilos_ranuras[i]
		var etiqueta := etiquetas_inventario[i]
		if i < objetos.size():
			var item: Dictionary = objetos[i]
			var cantidad := int(item.get("cantidad", 1))
			var nombre := str(item.get("nombre", "Objeto"))
			etiqueta.text = nombre if cantidad == 1 else "%s x%d" % [nombre, cantidad]
			etiqueta.add_theme_color_override("font_color", Color(1.0, 0.9, 0.55))
			estilo.border_color = Color(0.92, 0.75, 0.28, 0.95)
			ranura.pivot_offset = ranura.size * 0.5
			ranura.scale = Vector2(1.08, 1.08)
			var tw := ranura.create_tween()
			tw.tween_property(ranura, "scale", Vector2.ONE, 0.2)
		else:
			etiqueta.text = "—"
			etiqueta.add_theme_color_override("font_color", Color(0.55, 0.55, 0.58))
			estilo.border_color = Color(0.46, 0.49, 0.54, 0.9) if tema_actual == "cueva" else Color(0.42, 0.4, 0.45, 0.8)


# Los textos de ayuda muestran solo los botones del dispositivo en uso.
func _actualizar_ayudas() -> void:
	ayuda_borde.text = Dispositivo.texto("Espacio: subir · S: soltarse", "Botón A: subir · Abajo: soltarse")
	ayuda_controles.text = Dispositivo.texto(
		"WASD / Flechas: mover   ·   Espacio: saltar   ·   Shift: agacharse   ·   E: interactuar   ·   V: cámara   ·   Esc: pausa",
		"Stick izq.: mover   ·   Stick der.: cámara   ·   A: saltar   ·   B: agacharse   ·   X: interactuar   ·   Y: vista   ·   Start: pausa")


func mostrar_menu(estado: String) -> void:
	menu_actual = estado
	fondo.show()
	hud.hide()
	var es_cueva := tema_actual == "cueva"
	match estado:
		"INICIO":
			if es_cueva:
				titulo.text = "La Cueva del Cáliz"
				descripcion.text = "Explora la mazmorra, esquiva trampas y enemigos,\nrecupera el Cáliz de Oro y colócalo en el altar.\n\nSi pierdes toda tu vida, volverás a empezar."
			else:
				titulo.text = "El corazón del volcán"
				descripcion.text = "Cruza la lava, recupera el orbe\ny devuélvelo al altar de origen.\n\nSi caes, tendrás que empezar de nuevo."
			boton_principal.text = "Jugar"
		"PAUSA":
			titulo.text = "Pausa"
			descripcion.text = "La mazmorra puede esperar." if es_cueva else "El volcán puede esperar."
			boton_principal.text = "Continuar"
		"DERROTA":
			titulo.text = "Has caído"
			if es_cueva:
				descripcion.text = "El Cáliz de Oro ha vuelto a su pedestal.\nEl siguiente intento comienza desde la entrada."
			else:
				descripcion.text = "El orbe ha vuelto a su pedestal.\nEl siguiente intento comienza desde el principio."
			boton_principal.text = "Reintentar"
		"VICTORIA":
			if es_cueva:
				titulo.text = "Cáliz consagrado"
				descripcion.text = "Has recuperado el Cáliz de Oro de la mazmorra.\nNivel completado."
			else:
				titulo.text = "Orbe colocado"
				descripcion.text = "Has recuperado el corazón del volcán.\nRecorrido completado."
			boton_principal.text = "Reiniciar escenario"
			sonido_victoria.play()
	boton_principal.grab_focus()


func cerrar_menu() -> void:
	fondo.hide()
	hud.show()
	boton_principal.release_focus()


func mostrar_objetivo(lugar: String) -> void:
	match lugar:
		"espalda":
			objetivo.text = "Cáliz recuperado · Llévalo al altar de salida." if tema_actual == "cueva" else "Orbe recuperado · Regresa al altar de origen."
		"transito":
			objetivo.text = "Colocando el Cáliz de Oro…" if tema_actual == "cueva" else "Colocando el orbe…"
		"destino":
			objetivo.text = "Cáliz consagrado · Mazmorra completada." if tema_actual == "cueva" else "Orbe colocado · Recorrido completado."
		"vestibulo":
			objetivo.text = "Cruza un portal para entrar al Parkour o a la Cueva."
		_:
			objetivo.text = "Explora la cueva y recupera el Cáliz de Oro." if tema_actual == "cueva" else "Recorre las plataformas y recupera el orbe."


func mostrar_agarre(activo: bool) -> void:
	ayuda_borde.visible = activo


func _principal() -> void:
	# Suelto: "Reintentar" y "Reiniciar escenario" recargan la escena y lo cortarían.
	SonidoSuelto.reproducir(get_tree(), SONIDO_CLICK)
	if menu_actual == "DERROTA" or menu_actual == "VICTORIA":
		reinicio_solicitado.emit()
	else:
		jugar_solicitado.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pausa"):
		pausa_solicitada.emit()
		get_viewport().set_input_as_handled()
