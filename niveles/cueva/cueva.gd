extends Node3D

# Nivel de cueva estilo mazmorra subterránea.
# Estructura preparada para enemigos aleatorios, trampas, barra de vida con diseño de cueva e inventario.
#
# Igual que el volcán: el Cáliz de Oro se recoge aquí y se lleva por el portal
# Vestíbulo hasta el monumento de los orbes, donde se coloca. La vida es el nodo
# Salud del jugador (el mismo del calor del volcán); el HUD la muestra con la
# barra de roca de la cueva.
#
# Guardianes (LAB 5): un sello protege el Cáliz mientras quede algún guardián en
# pie. Cada guardián avisa al caer (señal derrotado); el nivel lleva la cuenta,
# la muestra en el HUD y, al caer el último, empieza el combate por oleadas.
#
# Fases: SIGILO (los dos guardianes que patrullan; se puede evitarlos o
# eliminarlos a escondidas) -> OLEADAS (la entrada se cierra con una losa y el
# GestorOleadas lanza 3 oleadas que siempre ven al jugador; cada una deja un
# cristal de vida) -> LIBRE (el sello se rompe y la entrada se abre).
# Si el jugador muere durante las oleadas, el reintento empieza en la oleada 1.

enum Estado { INICIO, JUGANDO, PAUSA, DERROTA }
enum Fase { SIGILO, OLEADAS, LIBRE }

const ID_NIVEL := "cueva"
const AUTO_INICIO := &"volcan_inicio_directo"
const ORBE_LLEVADO := &"volcan_orbe_llevado"
const DANO_TRAMPA := 25.0
# Marca para que "Reintentar" tras morir en las oleadas no repita el sigilo.
const PUNTO_CONTROL := &"cueva_punto_control_oleadas"
const ESPERA_PRIMERA_OLEADA := 2.0
const ALTURA_CIERRE := 2.1 # la losa tapa el portal (su centro, en y)
const SONIDO_LOSA := preload("res://assets/audio/cueva/losa.wav")
const SONIDO_OLEADA := preload("res://assets/audio/cueva/oleada_inicio.wav")
const SONIDO_OLEADA_SUPERADA := preload("res://assets/audio/cueva/oleada_superada.wav")
const SONIDO_SELLO := preload("res://assets/audio/cueva/sello_roto.wav")
const SONIDO_AMBIENTE := preload("res://assets/audio/cueva/ambiente_cueva.wav")

var estado: Estado = Estado.INICIO
var estado_antes_pausa: Estado = Estado.JUGANDO
var guardianes: Array[Node] = []
var derrotados := 0
var sellado := false
var fase: Fase = Fase.SIGILO

@onready var jugador = $Jugador
@onready var origen = $AltarRecoger
@onready var interfaz = $Interfaz
@onready var sello: Node3D = $SelloCaliz
@onready var oleadas: GestorOleadas = $GestorOleadas
@onready var cierre: Node3D = $CierreEntrada
@onready var entrada = $PuertaSpawn


func _ready() -> void:
	interfaz.configurar_nivel("cueva")
	interfaz.jugar_solicitado.connect(_jugar)
	interfaz.reinicio_solicitado.connect(reiniciar)
	interfaz.pausa_solicitada.connect(_alternar_pausa)
	interfaz.inventario_alternado.connect(_al_alternar_inventario)
	interfaz.ranura_intercambio_solicitado.connect(jugador.intercambiar_ranuras)

	# Patrón Observer: el HUD escucha a Salud y al inventario; el nivel, a Salud agotada.
	interfaz.conectar_salud(jugador.salud)
	jugador.salud.agotada.connect(_morir)
	jugador.caida.connect(func(): jugador.salud.vaciar("caida"))
	jugador.inventario_cambiado.connect(interfaz.actualizar_inventario)
	jugador.agarre_cambiado.connect(interfaz.mostrar_agarre)

	origen.interaccion_solicitada.connect(_interactuar)
	if has_node("TrampaPrueba"):
		$TrampaPrueba.body_entered.connect(_tocar_trampa)

	# Consumimos la marca si se entró por portal desde otro nivel.
	if get_tree().has_meta(ORBE_LLEVADO):
		get_tree().remove_meta(ORBE_LLEVADO)

	_iniciar_ambiente()
	jugador.agregar_objeto("espada_madera", "Espada de Madera", 1, "arma")
	jugador.equipar_espada(true)

	interfaz.actualizar_inventario(jugador.inventario)
	_conectar_oleadas()
	var desde_punto_control := get_tree().has_meta(PUNTO_CONTROL)
	if desde_punto_control:
		get_tree().remove_meta(PUNTO_CONTROL)
	_preparar_guardianes(desde_punto_control)
	_establecer_reliquia("entregado" if Progreso.entregado(ID_NIVEL) else "origen")

	if get_tree().has_meta(AUTO_INICIO):
		get_tree().remove_meta(AUTO_INICIO)
		_jugar()
	else:
		jugador.bloquear()
		_menu(Estado.INICIO)


func _jugar() -> void:
	if estado == Estado.PAUSA:
		estado = estado_antes_pausa
	else:
		estado = Estado.JUGANDO
		jugador.desbloquear()
		# El intento sigue corriendo si ya venía del volcán; si no, empieza aquí.
		Progreso.iniciar_cronometro()
	get_tree().paused = false
	interfaz.cerrar_menu()
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _menu(nuevo: Estado) -> void:
	estado = nuevo
	interfaz.mostrar_menu(Estado.keys()[nuevo])
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	get_tree().paused = true


func _alternar_pausa() -> void:
	if estado == Estado.PAUSA:
		interfaz.reproducir_pausa()
		_jugar()
	elif estado == Estado.JUGANDO:
		interfaz.reproducir_pausa()
		estado_antes_pausa = estado
		_menu(Estado.PAUSA)


func _al_alternar_inventario(abierto: bool) -> void:
	if estado != Estado.JUGANDO:
		return
	if abierto:
		jugador.bloquear()
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	else:
		jugador.desbloquear()
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)


func _tocar_trampa(body: Node3D) -> void:
	if estado == Estado.JUGANDO and body == jugador:
		jugador.salud.danar(DANO_TRAMPA, "trampa")


func _morir(causa: String = "") -> void:
	if estado != Estado.JUGANDO:
		return
	interfaz.causa_derrota = causa
	interfaz.reintento = "en la oleada 1" if fase == Fase.OLEADAS else ""
	oleadas.detener()
	jugador.bloquear()
	jugador.reproducir_muerte()
	jugador.limpiar_inventario()
	_establecer_reliquia("origen")
	_menu(Estado.DERROTA)


# lugar: "origen" (en su pedestal), "espalda" (lo lleva el jugador) o
# "entregado" (ya está en el monumento: el pedestal queda vacío).
func _establecer_reliquia(lugar: String) -> void:
	origen.establecer_objeto(lugar == "origen")
	jugador.equipar_orbe(lugar == "espalda", ID_NIVEL)
	jugador.objeto_llevado = "Cáliz de Oro" if lugar == "espalda" else ""
	origen.habilitado = lugar == "origen"
	origen.actualizar_etiqueta()
	interfaz.mostrar_objetivo("sellado" if lugar == "origen" and sellado else lugar)


func _preparar_guardianes(saltar_sigilo := false) -> void:
	guardianes = get_tree().get_nodes_in_group("guardianes")
	# Si el Cáliz ya está en el monumento no hay nada que proteger.
	sellado = not guardianes.is_empty() and not Progreso.entregado(ID_NIVEL)
	if saltar_sigilo and sellado:
		# Reintento tras morir en las oleadas: los del sigilo ya no están.
		for guardian in guardianes:
			guardian.queue_free()
		guardianes.clear()
		_comenzar_oleadas.call_deferred()
	for guardian in guardianes:
		guardian.derrotado.connect(_on_guardian_derrotado)
	origen.sellado = sellado
	sello.visible = sellado
	if sellado:
		# El sello late suavemente para llamar la atención sobre el pedestal.
		var luz: OmniLight3D = sello.get_node("Luz")
		var latido := create_tween().set_loops()
		latido.tween_property(luz, "light_energy", 3.5, 0.9).set_trans(Tween.TRANS_SINE)
		latido.tween_property(luz, "light_energy", 1.6, 0.9).set_trans(Tween.TRANS_SINE)
	interfaz.mostrar_guardianes(0, guardianes.size())


func _on_guardian_derrotado(_guardian: Node) -> void:
	derrotados += 1
	interfaz.mostrar_guardianes(derrotados, guardianes.size())
	if sellado and fase == Fase.SIGILO and derrotados >= guardianes.size():
		_comenzar_oleadas()


# --- Oleadas -------------------------------------------------------------------

func _conectar_oleadas() -> void:
	oleadas.oleada_iniciada.connect(_on_oleada_iniciada)
	oleadas.enemigos_cambiados.connect(func(caidos: int, total: int):
		interfaz.mostrar_oleada(oleadas.numero_actual(), oleadas.oleadas.size(), caidos, total))
	oleadas.oleada_superada.connect(_on_oleada_superada)
	oleadas.oleadas_terminadas.connect(_on_oleadas_terminadas)


func _comenzar_oleadas() -> void:
	fase = Fase.OLEADAS
	_cerrar_entrada()
	interfaz.mostrar_objetivo("oleadas")
	interfaz.mostrar_aviso("¡La entrada se cerró!", Color(1.0, 0.45, 0.3))
	await get_tree().create_timer(ESPERA_PRIMERA_OLEADA, false).timeout
	if fase == Fase.OLEADAS and estado != Estado.DERROTA:
		oleadas.comenzar()


func _on_oleada_iniciada(numero: int, total: int) -> void:
	interfaz.mostrar_aviso("OLEADA %d / %d" % [numero, total])
	_sonar(SONIDO_OLEADA, -6.0)
	interfaz.mostrar_objetivo("oleadas")


func _on_oleada_superada(numero: int, total: int) -> void:
	interfaz.mostrar_aviso("¡Oleada %d superada!" % numero, Color(0.85, 0.6, 1.0))
	# En la última suena el sello al romperse (no los dos encima).
	if numero < total:
		_sonar(SONIDO_OLEADA_SUPERADA, -5.0)
	interfaz.mostrar_objetivo("cristal")
	# El sello se resquebraja: destella con cada oleada superada.
	var luz: OmniLight3D = sello.get_node("Luz")
	var grieta := create_tween()
	grieta.tween_property(luz, "light_energy", 8.0, 0.1)
	grieta.tween_property(luz, "light_energy", 2.0, 0.5)


func _on_oleadas_terminadas() -> void:
	# Aquí entrará el jefe (siguiente etapa): por ahora, ganar la última oleada
	# rompe el sello y reabre la entrada.
	fase = Fase.LIBRE
	_romper_sello()
	_abrir_entrada()


# La losa sube desde el suelo y tapa el portal: no se puede huir de la pelea.
func _cerrar_entrada() -> void:
	entrada.cerrar("Cerrado: sobrevive a las oleadas")
	var tween := create_tween()
	tween.tween_property(cierre, "position:y", ALTURA_CIERRE, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	jugador.sacudir_camara(0.12, 0.6)
	_sonar(SONIDO_LOSA, -3.0)


func _abrir_entrada() -> void:
	entrada.abrir()
	var tween := create_tween()
	tween.tween_interval(0.8)
	tween.tween_callback(_sonar.bind(SONIDO_LOSA, -8.0))
	tween.tween_property(cierre, "position:y", -2.3, 1.2).set_trans(Tween.TRANS_SINE)


func _romper_sello() -> void:
	_sonar(SONIDO_SELLO, -3.0)
	sellado = false
	origen.sellado = false
	origen.actualizar_etiqueta()
	if origen.tiene_objeto:
		interfaz.mostrar_objetivo("sello_roto")
	# El sello se expande y se desvanece.
	var malla: MeshInstance3D = sello.get_node("Barrera")
	var material := malla.get_surface_override_material(0) as StandardMaterial3D
	var fin := create_tween().set_parallel()
	fin.tween_property(sello, "scale", Vector3(1.6, 1.3, 1.6), 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	fin.tween_property(material, "albedo_color:a", 0.0, 0.7)
	fin.tween_property(sello.get_node("Luz"), "light_energy", 0.0, 0.7)
	fin.chain().tween_callback(sello.hide)


func _interactuar(altar: Node3D, actor: CharacterBody3D) -> void:
	if estado != Estado.JUGANDO or actor != jugador or not jugador.puede_interactuar():
		return
	if sellado:
		return
	if altar == origen and origen.tiene_objeto and not jugador.tiene_objeto("caliz_oro"):
		jugador.agregar_objeto("caliz_oro", "Cáliz de Oro", 1, "reliquia")
		_establecer_reliquia("espalda")
		jugador.play_grab()
		jugador.reproducir_orbe()


func reiniciar() -> void:
	get_tree().set_meta(AUTO_INICIO, true)
	if fase == Fase.OLEADAS:
		get_tree().set_meta(PUNTO_CONTROL, true)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var error := get_tree().reload_current_scene()
	if error != OK:
		get_tree().remove_meta(AUTO_INICIO)
		if get_tree().has_meta(PUNTO_CONTROL):
			get_tree().remove_meta(PUNTO_CONTROL)
		push_error("No se pudo reiniciar la cueva: " + error_string(error))
		_menu(Estado.DERROTA)


# --- Sonido ---------------------------------------------------------------------

# Sonidos del nivel (no posicionales): avisos de oleada, la losa, el sello.
func _sonar(sonido: AudioStream, volumen_db := -3.0) -> void:
	var reproductor := AudioStreamPlayer.new()
	reproductor.stream = sonido
	reproductor.volume_db = volumen_db
	reproductor.bus = &"SFX"
	add_child(reproductor)
	reproductor.play()
	reproductor.finished.connect(reproductor.queue_free)


# Ambiente de la cueva: un bucle grave y muy bajo, por debajo de la música.
func _iniciar_ambiente() -> void:
	var ambiente := AudioStreamPlayer.new()
	ambiente.name = "Ambiente"
	ambiente.stream = SONIDO_AMBIENTE
	ambiente.volume_db = -14.0
	ambiente.bus = &"Ambiente"
	add_child(ambiente)
	ambiente.finished.connect(ambiente.play) # vuelve a empezar al terminar
	ambiente.play()
