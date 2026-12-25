extends CanvasLayer

signal jugar_solicitado
signal reinicio_solicitado
signal pausa_solicitada
signal vestibulo_solicitado
signal titulo_terminado
signal inventario_alternado(abierto: bool)
signal ranura_intercambio_solicitado(desde: int, hasta: int)

const SONIDO_CLICK = preload("res://assets/audio/click_menu.wav")
const SONIDO_PAUSA = preload("res://assets/audio/pausa.wav")
const SONIDO_VICTORIA = preload("res://assets/audio/victoria.wav")
const BARRA_VIDA = preload("res://ui/barra_vida.gd")
const RANURA_INVENTARIO = preload("res://ui/ranura_inventario.gd")
const RANURAS_INVENTARIO := 4
const RANURAS_TOTALES := 16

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
var fondo_inventario: ColorRect
var estilo_panel_inventario: StyleBoxFlat
var botones_mochila: Array[Button] = []
var inventario_abierto := false
var ranura_seleccionada := -1
var ultimo_inventario: Array[Dictionary] = []
var estilos_panel: StyleBoxFlat
var tema_actual := "volcan"
var menu_actual := "INICIO"
var barra_salud: BarraSalud
var contador_cristales: Label
var tween_cristales: Tween
var contador_guardianes: Label
var tween_guardianes: Tween
var aviso_oleada: Label
var tween_aviso: Tween
var boton_vestibulo: Button
var tween_fondo: Tween
var cronometro: Label
var tarjeta_titulo: Control
var panel_agarre: PanelContainer
var tween_titulo: Tween
var tarjeta_capitulo: Label
var tarjeta_nombre: Label
var tarjeta_texto: Label
# La fija partida.gd antes de mostrar la derrota: "calor", "lava" o "caida".
var causa_derrota := ""
# Dónde empieza el siguiente intento en la cueva ("" = desde la entrada).
var reintento := ""
# Solo los niveles ofrecen volver al vestíbulo (en el vestíbulo no tiene sentido).
var permite_vestibulo := false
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


# Texto del HUD: con contorno oscuro para leerse sobre cualquier fondo
# (el cielo claro del vestíbulo o la lava brillante del volcán).
func _texto_hud(contenido: String, tamano: int, color: Color) -> Label:
	var texto := _texto(contenido, tamano, color)
	texto.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	texto.add_theme_constant_override("outline_size", 5)
	return texto


# Panel del HUD: fondo oscuro semitransparente con borde fino, el mismo estilo de
# los menús. Da contraste igual en todos los escenarios sin ajustar nada por nivel.
func _panel_hud(alineacion: Control.SizeFlags) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = alineacion
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.045, 0.03, 0.035, 0.74)
	estilo.border_color = Color(1, 0.55, 0.2, 0.45)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(10)
	estilo.content_margin_left = 16
	estilo.content_margin_right = 16
	estilo.content_margin_top = 10
	estilo.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", estilo)
	return panel


func _construir() -> void:
	hud = MarginContainer.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_theme_constant_override("margin_left", 24)
	hud.add_theme_constant_override("margin_top", 20)
	hud.add_theme_constant_override("margin_right", 24)
	hud.add_theme_constant_override("margin_bottom", 20)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var columna := VBoxContainer.new()
	columna.add_theme_constant_override("separation", 6)
	columna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(columna)
	# Panel de estado (arriba a la izquierda): objetivo, vida, cristales y tiempo.
	var panel_estado := _panel_hud(Control.SIZE_SHRINK_BEGIN)
	columna.add_child(panel_estado)
	var estado := VBoxContainer.new()
	estado.add_theme_constant_override("separation", 6)
	estado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel_estado.add_child(estado)
	encabezado_nivel = _texto_hud("EL CORAZÓN DEL VOLCÁN", 13, Color(1, 0.7, 0.35))
	estado.add_child(encabezado_nivel)
	objetivo = _texto_hud("Recorre las plataformas y recupera el orbe.", 18, Color(1, 0.97, 0.92))
	estado.add_child(objetivo)
	# Dos vistas de la MISMA salud (nodo Salud del jugador): la barra de calor en el
	# volcán y la barra de roca en la cueva. Solo se muestra la del nivel actual.
	barra_salud = BarraSalud.new()
	estado.add_child(barra_salud)
	barra_vida = BARRA_VIDA.new()
	barra_vida.visible = false
	estado.add_child(barra_vida)
	contador_cristales = _texto_hud("", 16, Color(0.55, 0.92, 1.0))
	contador_cristales.visible = false
	estado.add_child(contador_cristales)
	contador_guardianes = _texto_hud("", 16, Color(1.0, 0.6, 0.4))
	contador_guardianes.visible = false
	estado.add_child(contador_guardianes)
	# Cronómetro del intento: lo lleva Progreso y avisa una vez por segundo.
	cronometro = _texto_hud("", 16, Color(1, 0.97, 0.92))
	estado.add_child(cronometro)
	_on_cronometro_cambiado(Progreso.cronometro_activo)
	_on_tiempo_cambiado(int(Progreso.tiempo))
	Progreso.tiempo_cambiado.connect(_on_tiempo_cambiado)
	Progreso.cronometro_cambiado.connect(_on_cronometro_cambiado)
	var espacio := Control.new()
	espacio.size_flags_vertical = Control.SIZE_EXPAND_FILL
	espacio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columna.add_child(espacio)
	# Ayuda al colgarse (centro): solo aparece cuando hace falta.
	panel_agarre = _panel_hud(Control.SIZE_SHRINK_CENTER)
	panel_agarre.visible = false
	columna.add_child(panel_agarre)
	ayuda_borde = _texto_hud("", 22, Color(0.55, 0.95, 1))
	ayuda_borde.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ayuda_borde.visible = false
	panel_agarre.add_child(ayuda_borde)
	# Barra rápida del inventario (abajo, sobre los controles).
	_construir_inventario(columna)
	# Controles (abajo, centrados).
	var panel_controles := _panel_hud(Control.SIZE_SHRINK_CENTER)
	columna.add_child(panel_controles)
	ayuda_controles = _texto_hud("", 14, Color(0.95, 0.92, 0.86))
	panel_controles.add_child(ayuda_controles)
	_actualizar_ayudas()
	Dispositivo.cambiado.connect(func(_mando): _actualizar_ayudas())
	_construir_tarjeta_titulo()
	# Aviso grande arriba al centro ("OLEADA 2 / 3"): aparece y se desvanece solo.
	aviso_oleada = _texto_hud("", 40, Color(1.0, 0.72, 0.4))
	aviso_oleada.add_theme_constant_override("outline_size", 10)
	aviso_oleada.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Centrado, algo sobre la mitad de la pantalla: debajo del panel de estado, sin tapar la acción.
	aviso_oleada.anchor_left = 0.5
	aviso_oleada.anchor_right = 0.5
	aviso_oleada.anchor_top = 0.38
	aviso_oleada.anchor_bottom = 0.38
	aviso_oleada.grow_horizontal = Control.GROW_DIRECTION_BOTH
	aviso_oleada.grow_vertical = Control.GROW_DIRECTION_BOTH
	aviso_oleada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aviso_oleada.visible = false
	add_child(aviso_oleada)
	_construir_inventario_interno()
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
	boton_vestibulo = Button.new()
	boton_vestibulo.text = "Volver al vestíbulo"
	boton_vestibulo.custom_minimum_size = Vector2(0, 42)
	boton_vestibulo.pressed.connect(func():
		SonidoSuelto.reproducir(get_tree(), SONIDO_CLICK)
		vestibulo_solicitado.emit())
	caja.add_child(boton_vestibulo)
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
	var etiqueta := _texto("INVENTARIO  [I / Tab]", 12, Color(0.82, 0.8, 0.75))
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


func _construir_inventario_interno() -> void:
	fondo_inventario = ColorRect.new()
	fondo_inventario.color = Color(0.02, 0.02, 0.03, 0.72)
	fondo_inventario.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo_inventario.visible = false
	add_child(fondo_inventario)

	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo_inventario.add_child(centro)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	estilo_panel_inventario = StyleBoxFlat.new()
	estilo_panel_inventario.bg_color = Color(0.08, 0.08, 0.1, 0.97)
	estilo_panel_inventario.border_color = Color(0.52, 0.56, 0.62, 0.9)
	estilo_panel_inventario.set_border_width_all(2)
	estilo_panel_inventario.set_corner_radius_all(12)
	estilo_panel_inventario.content_margin_left = 28
	estilo_panel_inventario.content_margin_right = 28
	estilo_panel_inventario.content_margin_top = 24
	estilo_panel_inventario.content_margin_bottom = 24
	panel.add_theme_stylebox_override("panel", estilo_panel_inventario)
	centro.add_child(panel)

	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 12)
	panel.add_child(caja)

	var titulo_inv := _texto("MOCHILA DE AVENTURERO", 22, Color(1.0, 0.94, 0.82))
	titulo_inv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(titulo_inv)

	var subtitulo_inv := _texto("Arrastra un objeto a otra ranura o haz clic en dos para intercambiar.", 13, Color(0.75, 0.76, 0.8))
	subtitulo_inv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caja.add_child(subtitulo_inv)

	caja.add_child(_texto("BARRA RÁPIDA (VISIBLE EN HUD)", 12, Color(0.92, 0.78, 0.42)))
	var fila_rapida := HBoxContainer.new()
	fila_rapida.add_theme_constant_override("separation", 8)
	fila_rapida.alignment = BoxContainer.ALIGNMENT_CENTER
	caja.add_child(fila_rapida)
	for i in range(RANURAS_INVENTARIO):
		fila_rapida.add_child(_crear_boton_ranura(i))

	caja.add_child(_texto("INVENTARIO INTERNO (12 RANURAS)", 12, Color(0.74, 0.78, 0.86)))
	var grilla := GridContainer.new()
	grilla.columns = 4
	grilla.add_theme_constant_override("h_separation", 8)
	grilla.add_theme_constant_override("v_separation", 8)
	grilla.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	caja.add_child(grilla)
	for i in range(RANURAS_INVENTARIO, RANURAS_TOTALES):
		grilla.add_child(_crear_boton_ranura(i))

	var cerrar := Button.new()
	cerrar.text = "Cerrar [I / Tab]"
	cerrar.custom_minimum_size = Vector2(0, 40)
	cerrar.pressed.connect(func(): cerrar_inventario(true))
	caja.add_child(cerrar)


func _crear_boton_ranura(indice: int) -> Button:
	var boton: Button = RANURA_INVENTARIO.new()
	boton.configurar(indice)
	boton.pulsada.connect(_al_pulsar_ranura)
	boton.soltada_en_ranura.connect(_al_soltar_ranura)
	botones_mochila.append(boton)
	return boton


func _al_soltar_ranura(desde: int, hasta: int) -> void:
	ranura_seleccionada = -1
	ranura_intercambio_solicitado.emit(desde, hasta)
	if desde >= 0 and desde < botones_mochila.size():
		botones_mochila[desde].animar_llegada()
	if hasta >= 0 and hasta < botones_mochila.size():
		botones_mochila[hasta].animar_llegada()


func _al_pulsar_ranura(indice: int) -> void:
	if ranura_seleccionada == -1:
		ranura_seleccionada = indice
	elif ranura_seleccionada == indice:
		ranura_seleccionada = -1
	else:
		var origen := ranura_seleccionada
		ranura_seleccionada = -1
		ranura_intercambio_solicitado.emit(origen, indice)
		if origen >= 0 and origen < botones_mochila.size():
			botones_mochila[origen].animar_llegada()
		if indice >= 0 and indice < botones_mochila.size():
			botones_mochila[indice].animar_llegada()
	_refrescar_mochila()


func alternar_inventario() -> void:
	if inventario_abierto:
		cerrar_inventario(true)
	else:
		abrir_inventario()


func abrir_inventario() -> void:
	if inventario_abierto or fondo.visible:
		return
	inventario_abierto = true
	ranura_seleccionada = -1
	fondo_inventario.show()
	_refrescar_mochila()
	inventario_alternado.emit(true)


func cerrar_inventario(notificar: bool = true) -> void:
	if not inventario_abierto:
		return
	inventario_abierto = false
	ranura_seleccionada = -1
	fondo_inventario.hide()
	if notificar:
		inventario_alternado.emit(false)


func configurar_nivel(tema: String) -> void:
	tema_actual = tema
	if tema == "vestibulo":
		contenedor_inventario.visible = true
		encabezado_nivel.text = "VESTÍBULO CENTRAL"
		encabezado_nivel.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	elif tema == "cueva":
		barra_vida.establecer_tema("cueva")
		contenedor_inventario.visible = true
		encabezado_nivel.text = "LA CUEVA DEL CÁLIZ"
		encabezado_nivel.add_theme_color_override("font_color", Color(0.85, 0.72, 0.38))
		acento_menu.text = "M A Z M O R R A   S U B T E R R Á N E A"
		acento_menu.add_theme_color_override("font_color", Color(0.85, 0.72, 0.38))
		estilos_panel.border_color = Color(0.52, 0.56, 0.62, 0.9)
		estilo_panel_inventario.border_color = Color(0.52, 0.56, 0.62, 0.9)
		for estilo in estilos_ranuras:
			estilo.bg_color = Color(0.11, 0.12, 0.14, 0.9)
			estilo.border_color = Color(0.46, 0.49, 0.54, 0.9)
	else:
		barra_vida.establecer_tema("volcan")
		contenedor_inventario.visible = true
		encabezado_nivel.text = "EL CORAZÓN DEL VOLCÁN"
		encabezado_nivel.add_theme_color_override("font_color", Color(1, 0.7, 0.35))
		acento_menu.text = "P A R K O U R   V O L C Á N I C O"
		acento_menu.add_theme_color_override("font_color", Color(1, 0.66, 0.3))
		estilos_panel.border_color = Color(0.8, 0.38, 0.16, 0.8)
		estilo_panel_inventario.border_color = Color(0.8, 0.38, 0.16, 0.8)


func actualizar_inventario(objetos: Array[Dictionary]) -> void:
	ultimo_inventario = objetos.duplicate(true)
	for i in range(RANURAS_INVENTARIO):
		var ranura := ranuras_inventario[i]
		var estilo := estilos_ranuras[i]
		var etiqueta := etiquetas_inventario[i]
		var item: Dictionary = objetos[i] if i < objetos.size() else {}
		if not item.is_empty():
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
	_refrescar_mochila()


func _refrescar_mochila() -> void:
	for i in range(botones_mochila.size()):
		var boton := botones_mochila[i]
		var item: Dictionary = ultimo_inventario[i] if i < ultimo_inventario.size() else {}
		boton.actualizar(item, i == ranura_seleccionada)


# Los textos de ayuda muestran solo los botones del dispositivo en uso.
func _actualizar_ayudas() -> void:
	ayuda_borde.text = Dispositivo.texto("Espacio: subir · S: soltarse", "Botón A: subir · Abajo: soltarse")
	ayuda_controles.text = Dispositivo.texto(
		"WASD: mover  ·  Espacio: saltar  ·  Shift: agacharse  ·  Clic: atacar  ·  Q: rodar  ·  E: interactuar  ·  I/Tab: inventario  ·  V: cámara  ·  Esc: pausa",
		"Stick izq.: mover  ·  A: saltar  ·  B: agacharse  ·  RB: atacar  ·  LB: rodar  ·  X: interactuar  ·  Select: inventario  ·  Y: vista  ·  Start: pausa")


# La llama partida.gd cada vez que se recoge un cristal (no se consulta por frame).
func mostrar_cristales(recogidos: int, total: int) -> void:
	contador_cristales.visible = total > 0
	contador_cristales.text = "◆ Cristales de agua: %d / %d" % [recogidos, total]
	if recogidos == 0:
		return
	# Feedback: el contador crece y brilla un instante al sumar uno.
	if tween_cristales:
		tween_cristales.kill()
	contador_cristales.pivot_offset = contador_cristales.size * Vector2(0.0, 0.5)
	contador_cristales.scale = Vector2.ONE * 1.35
	contador_cristales.modulate = Color(1.6, 1.6, 1.6)
	tween_cristales = create_tween().set_parallel()
	tween_cristales.tween_property(contador_cristales, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK)
	tween_cristales.tween_property(contador_cristales, "modulate", Color.WHITE, 0.4)


# La llama cueva.gd cuando cae un guardián (señal Guardian.derrotado).
func mostrar_guardianes(derrotados: int, total: int) -> void:
	contador_guardianes.visible = total > 0
	contador_guardianes.text = "⚔ Guardianes derrotados: %d / %d" % [derrotados, total]
	if derrotados == 0:
		return
	# Mismo feedback que los cristales: crece y brilla un instante.
	if tween_guardianes:
		tween_guardianes.kill()
	contador_guardianes.pivot_offset = contador_guardianes.size * Vector2(0.0, 0.5)
	contador_guardianes.scale = Vector2.ONE * 1.35
	contador_guardianes.modulate = Color(1.7, 1.5, 1.3)
	tween_guardianes = create_tween().set_parallel()
	tween_guardianes.tween_property(contador_guardianes, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK)
	tween_guardianes.tween_property(contador_guardianes, "modulate", Color.WHITE, 0.4)


# Contador durante las oleadas: reemplaza al de guardianes del sigilo.
func mostrar_oleada(numero: int, total_oleadas: int, derrotados: int, total: int) -> void:
	contador_guardianes.visible = true
	contador_guardianes.text = "⚔ Oleada %d / %d  ·  Enemigos %d / %d" % [numero, total_oleadas, derrotados, total]
	if derrotados == 0:
		return
	if tween_guardianes:
		tween_guardianes.kill()
	contador_guardianes.pivot_offset = contador_guardianes.size * Vector2(0.0, 0.5)
	contador_guardianes.scale = Vector2.ONE * 1.35
	contador_guardianes.modulate = Color(1.7, 1.5, 1.3)
	tween_guardianes = create_tween().set_parallel()
	tween_guardianes.tween_property(contador_guardianes, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK)
	tween_guardianes.tween_property(contador_guardianes, "modulate", Color.WHITE, 0.4)


## Texto grande arriba al centro que aparece con un salto y se desvanece.
func mostrar_aviso(texto: String, color := Color(1.0, 0.72, 0.4), duracion := 2.2) -> void:
	aviso_oleada.text = texto
	aviso_oleada.add_theme_color_override("font_color", color)
	aviso_oleada.visible = true
	aviso_oleada.reset_size()
	aviso_oleada.position = Vector2(-aviso_oleada.size.x * 0.5, -aviso_oleada.size.y * 0.5) + aviso_oleada.get_parent_area_size() * Vector2(0.5, 0.38)
	aviso_oleada.pivot_offset = aviso_oleada.size * 0.5
	aviso_oleada.scale = Vector2.ONE * 1.6
	aviso_oleada.modulate.a = 0.0
	if tween_aviso:
		tween_aviso.kill()
	tween_aviso = create_tween()
	tween_aviso.set_parallel()
	tween_aviso.tween_property(aviso_oleada, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween_aviso.tween_property(aviso_oleada, "modulate:a", 1.0, 0.2)
	tween_aviso.chain().tween_interval(duracion)
	tween_aviso.chain().tween_property(aviso_oleada, "modulate:a", 0.0, 0.5)
	tween_aviso.chain().tween_callback(aviso_oleada.hide)


func _on_tiempo_cambiado(segundos: int) -> void:
	cronometro.text = "Tiempo  " + Progreso.formato(segundos)


func _on_cronometro_cambiado(activo: bool) -> void:
	cronometro.visible = activo


# Título del nivel (elemento narrativo): aparece al entrar, se sostiene y se
# desvanece. No bloquea el juego; avisa con titulo_terminado al desaparecer.
func _construir_tarjeta_titulo() -> void:
	tarjeta_titulo = CenterContainer.new()
	tarjeta_titulo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tarjeta_titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tarjeta_titulo.visible = false
	add_child(tarjeta_titulo)
	# Panel detrás del título, con el mismo estilo del HUD pero más amplio.
	var fondo_titulo := _panel_hud(Control.SIZE_SHRINK_CENTER)
	var estilo_titulo := fondo_titulo.get_theme_stylebox("panel") as StyleBoxFlat
	estilo_titulo.bg_color.a = 0.62
	estilo_titulo.content_margin_left = 48
	estilo_titulo.content_margin_right = 48
	estilo_titulo.content_margin_top = 26
	estilo_titulo.content_margin_bottom = 28
	tarjeta_titulo.add_child(fondo_titulo)
	var caja := VBoxContainer.new()
	caja.add_theme_constant_override("separation", 10)
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo_titulo.add_child(caja)
	tarjeta_capitulo = _texto("", 18, Color(1, 0.66, 0.3))
	tarjeta_nombre = _texto("", 52, Color(1, 0.96, 0.88))
	tarjeta_texto = _texto("", 19, Color(0.9, 0.86, 0.82))
	for etiqueta in [tarjeta_capitulo, tarjeta_nombre, tarjeta_texto]:
		etiqueta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etiqueta.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
		etiqueta.add_theme_constant_override("outline_size", 10)
		caja.add_child(etiqueta)


func mostrar_titulo(capitulo: String, nombre: String, texto: String) -> void:
	tarjeta_capitulo.text = capitulo
	tarjeta_nombre.text = nombre
	tarjeta_texto.text = texto
	tarjeta_titulo.visible = true
	tarjeta_titulo.modulate.a = 0.0
	tween_titulo = create_tween()
	# STOP: si se pausa el juego durante el título, el título también se detiene.
	tween_titulo.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	tween_titulo.tween_property(tarjeta_titulo, "modulate:a", 1.0, 0.7)
	tween_titulo.tween_interval(4.5) # tiempo para leer las dos líneas con calma
	_terminar_titulo(0.9)


# Desvanece el título y avisa. Se usa al final normal y al saltarlo.
func _terminar_titulo(duracion: float) -> void:
	tween_titulo.tween_property(tarjeta_titulo, "modulate:a", 0.0, duracion)
	tween_titulo.tween_callback(func():
		tarjeta_titulo.visible = false
		titulo_terminado.emit())


# Saltar el título (con Saltar o Interactuar): útil al volver a entrar al nivel.
func saltar_titulo() -> void:
	if not tarjeta_titulo.visible or get_tree().paused:
		return
	tween_titulo.kill()
	tween_titulo = create_tween()
	tween_titulo.set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_terminar_titulo(0.3)


# Un solo sistema de vida (Salud) con la barra que corresponde al nivel.
func conectar_salud(salud: Salud) -> void:
	if tema_actual == "cueva":
		barra_vida.conectar(salud)
		barra_vida.visible = true
	else:
		barra_salud.conectar(salud)


func mostrar_menu(estado: String) -> void:
	cerrar_inventario(false)
	menu_actual = estado
	fondo.show()
	hud.hide()
	aviso_oleada.hide()
	boton_vestibulo.visible = permite_vestibulo and estado != "INICIO"
	# Aparición con fundido: el paso del juego al menú no es un corte seco.
	if tween_fondo:
		tween_fondo.kill()
	fondo.modulate.a = 0.0
	tween_fondo = create_tween()
	tween_fondo.tween_property(fondo, "modulate:a", 1.0, 0.35)
	var es_cueva := tema_actual == "cueva"
	match estado:
		"INICIO":
			if es_cueva:
				titulo.text = "La Cueva del Cáliz"
				descripcion.text = "Explora la mazmorra, esquiva trampas y enemigos,\nrecupera el Cáliz de Oro y llévalo al monumento del vestíbulo.\n\nSi pierdes toda tu vida, volverás a empezar."
			else:
				titulo.text = "El corazón del volcán"
				descripcion.text = "Cruza la lava, recupera el orbe\ny llévalo al monumento del vestíbulo.\n\nEl calor consume tu resistencia: no te detengas.\nSi caes o te quemas, empiezas de nuevo."
			boton_principal.text = "Jugar"
		"PAUSA":
			titulo.text = "Pausa"
			descripcion.text = "La mazmorra puede esperar." if es_cueva else "El volcán puede esperar."
			boton_principal.text = "Continuar"
		"DERROTA":
			if causa_derrota == "calor":
				titulo.text = "El calor te venció"
				descripcion.text = "Tu resistencia se agotó.\nEl orbe ha vuelto a su pedestal."
			elif causa_derrota == "lanzador":
				titulo.text = "Una roca de magma te derrotó"
				descripcion.text = "El Cáliz de Oro ha vuelto a su pedestal.\nEl siguiente intento comienza %s." % (reintento if reintento != "" else "desde la entrada")
			elif causa_derrota == "guardian":
				titulo.text = "Un guardián te derrotó"
				descripcion.text = "El Cáliz de Oro ha vuelto a su pedestal.\nEl siguiente intento comienza %s." % (reintento if reintento != "" else "desde la entrada")
			elif es_cueva:
				titulo.text = "Has caído"
				descripcion.text = "El Cáliz de Oro ha vuelto a su pedestal.\nEl siguiente intento comienza %s." % (reintento if reintento != "" else "desde la entrada")
			else:
				titulo.text = "Has caído"
				descripcion.text = "El orbe ha vuelto a su pedestal.\nEl siguiente intento comienza desde el principio."
			boton_principal.text = "Reintentar"
		"VICTORIA":
			# La victoria ocurre en el vestíbulo, al colocar la última reliquia.
			titulo.text = "Monumento completo"
			descripcion.text = "El monumento vuelve a arder:\nrecuperaste el orbe del volcán y el Cáliz de Oro.\n\nTiempo: %s   ·   Mejor: %s" % [
				Progreso.formato(Progreso.tiempo_final), Progreso.formato(Progreso.mejor_tiempo)]
			boton_principal.text = "Jugar de nuevo"
			sonido_victoria.play()
	boton_principal.grab_focus()


func cerrar_menu() -> void:
	fondo.hide()
	hud.show()
	boton_principal.release_focus()


func mostrar_objetivo(lugar: String) -> void:
	match lugar:
		"espalda":
			if tema_actual == "cueva":
				objetivo.text = "Cáliz recuperado · Sal por el portal Vestíbulo y llévalo al monumento."
			else:
				objetivo.text = "Orbe recuperado · Vuelve al portal Inicio y llévalo al monumento."
		"monumento":
			objetivo.text = "Coloca la reliquia en su pedestal del monumento."
		"portal_abierto":
			objetivo.text = "Reliquia colocada · Falta recuperar la otra."
		"entregado":
			objetivo.text = "Ya colocaste esta reliquia en el monumento."
		"vestibulo":
			objetivo.text = "Cruza un portal para entrar al Parkour o a la Cueva."
		"sellado":
			objetivo.text = "Un sello protege el Cáliz · Derrota a los guardianes."
		"oleadas":
			objetivo.text = "¡La entrada se cerró! Sobrevive a las oleadas de guardianes."
		"cristal":
			objetivo.text = "Oleada superada · Recoge el cristal para recuperar vida."
		"sello_roto":
			objetivo.text = "¡El sello se rompió! Recupera el Cáliz de Oro."
		_:
			objetivo.text = "Explora la cueva y recupera el Cáliz de Oro." if tema_actual == "cueva" else "Recorre las plataformas y recupera el orbe."


func mostrar_agarre(activo: bool) -> void:
	ayuda_borde.visible = activo
	panel_agarre.visible = activo


func _principal() -> void:
	# Suelto: "Reintentar" y "Reiniciar escenario" recargan la escena y lo cortarían.
	SonidoSuelto.reproducir(get_tree(), SONIDO_CLICK)
	if menu_actual == "DERROTA" or menu_actual == "VICTORIA":
		reinicio_solicitado.emit()
	else:
		jugar_solicitado.emit()


func _unhandled_input(event: InputEvent) -> void:
	if tarjeta_titulo.visible and (event.is_action_pressed("saltar") or event.is_action_pressed("interactuar")):
		saltar_titulo()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("abrir_inventario") and not fondo.visible:
		alternar_inventario()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pausa"):
		if inventario_abierto:
			cerrar_inventario(true)
		else:
			pausa_solicitada.emit()
		get_viewport().set_input_as_handled()
