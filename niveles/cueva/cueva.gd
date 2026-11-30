extends Node3D

# Nivel de cueva estilo mazmorra subterránea.
# Estructura preparada para enemigos aleatorios, trampas, barra de vida con diseño de cueva e inventario.

enum Estado { INICIO, JUGANDO, PAUSA, DERROTA, ENTREGA, VICTORIA }

const ORBE = preload("res://objetos/orbe/orbe.tscn")
const AUTO_INICIO := &"volcan_inicio_directo"
const ORBE_LLEVADO := &"volcan_orbe_llevado"

var estado: Estado = Estado.INICIO
var estado_antes_pausa: Estado = Estado.JUGANDO
var tween_entrega: Tween
var reliquia_transito: Node3D
var entrega_desde := Vector3.ZERO
var entrega_hasta := Vector3.ZERO

@onready var jugador = $Jugador
@onready var origen = $AltarRecoger
@onready var destino = $AltarColocar
@onready var interfaz = $Interfaz


func _ready() -> void:
	reliquia_transito = ORBE.instantiate()
	reliquia_transito.name = "ReliquiaEnTransito"
	reliquia_transito.flotar = false
	reliquia_transito.visible = false
	add_child(reliquia_transito)

	interfaz.configurar_nivel("cueva")
	interfaz.jugar_solicitado.connect(_jugar)
	interfaz.reinicio_solicitado.connect(reiniciar)
	interfaz.pausa_solicitada.connect(_alternar_pausa)
	interfaz.inventario_alternado.connect(_al_alternar_inventario)
	interfaz.ranura_intercambio_solicitado.connect(jugador.intercambiar_ranuras)

	jugador.vida_cambiada.connect(interfaz.actualizar_vida)
	jugador.inventario_cambiado.connect(interfaz.actualizar_inventario)
	jugador.muerto.connect(_morir)
	jugador.caida.connect(_morir)
	jugador.agarre_cambiado.connect(interfaz.mostrar_agarre)

	origen.interaccion_solicitada.connect(_interactuar)
	destino.interaccion_solicitada.connect(_interactuar)
	if has_node("TrampaPrueba"):
		$TrampaPrueba.body_entered.connect(_tocar_trampa)

	# Consumimos la marca si se entró por portal desde otro nivel.
	if get_tree().has_meta(ORBE_LLEVADO):
		get_tree().remove_meta(ORBE_LLEVADO)

	jugador.agregar_objeto("espada_madera", "Espada de Madera", 1, "arma")
	jugador.equipar_espada(true)

	interfaz.actualizar_vida(jugador.vida_actual, jugador.vida_maxima, 0)
	interfaz.actualizar_inventario(jugador.inventario)
	_establecer_reliquia("origen")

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
	elif estado == Estado.JUGANDO or estado == Estado.ENTREGA:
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
		jugador.recibir_dano(25)


func _morir() -> void:
	if estado != Estado.JUGANDO and estado != Estado.ENTREGA:
		return
	if tween_entrega:
		tween_entrega.kill()
	jugador.bloquear()
	jugador.reproducir_muerte()
	jugador.limpiar_inventario()
	_establecer_reliquia("origen")
	_menu(Estado.DERROTA)


func _establecer_reliquia(lugar: String) -> void:
	origen.establecer_objeto(lugar == "origen")
	destino.establecer_objeto(lugar == "destino", lugar == "destino")
	jugador.objeto_llevado = "Cáliz de Oro" if lugar == "espalda" else ""
	reliquia_transito.visible = lugar == "transito"
	origen.habilitado = lugar == "origen"
	destino.habilitado = lugar == "espalda"
	origen.actualizar_etiqueta()
	destino.actualizar_etiqueta()
	interfaz.mostrar_objetivo(lugar)
	if lugar == "transito":
		destino.etiqueta.text = "Consagrando el Cáliz…"


func _interactuar(altar: Node3D, actor: CharacterBody3D) -> void:
	if estado != Estado.JUGANDO or actor != jugador or not jugador.puede_interactuar():
		return
	if altar == origen and origen.tiene_objeto and not jugador.tiene_objeto("caliz_oro"):
		jugador.agregar_objeto("caliz_oro", "Cáliz de Oro", 1, "reliquia")
		_establecer_reliquia("espalda")
		jugador.play_grab()
		jugador.reproducir_orbe()
	elif altar == destino and jugador.tiene_objeto("caliz_oro") and not destino.completado:
		_entregar()


func _entregar() -> void:
	estado = Estado.ENTREGA
	entrega_desde = jugador.global_position + Vector3(0, 1.2, 0)
	entrega_hasta = destino.orbe.global_position
	jugador.quitar_objeto("caliz_oro", 1)
	jugador.bloquear()
	jugador.play_grab()
	jugador.reproducir_entrega()
	_establecer_reliquia("transito")
	_animar_entrega(0.0)
	tween_entrega = create_tween()
	tween_entrega.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween_entrega.tween_method(_animar_entrega, 0.0, 1.0, 1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween_entrega.tween_callback(_terminar_entrega)


func _animar_entrega(progreso: float) -> void:
	reliquia_transito.global_position = entrega_desde.lerp(entrega_hasta, progreso) + Vector3.UP * sin(progreso * PI) * 1.1


func _terminar_entrega() -> void:
	if estado != Estado.ENTREGA:
		return
	_establecer_reliquia("destino")
	destino.orbe.destellar()
	tween_entrega = create_tween()
	tween_entrega.tween_interval(0.4)
	tween_entrega.tween_callback(func():
		jugador.atenuar_entrega()
		_menu(Estado.VICTORIA))


func reiniciar() -> void:
	get_tree().set_meta(AUTO_INICIO, true)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var error := get_tree().reload_current_scene()
	if error != OK:
		get_tree().remove_meta(AUTO_INICIO)
		push_error("No se pudo reiniciar la cueva: " + error_string(error))
		_menu(Estado.DERROTA)
