extends Node3D

# Nivel de cueva estilo mazmorra subterránea.
# Estructura preparada para enemigos aleatorios, trampas, barra de vida con diseño de cueva e inventario.
#
# Igual que el volcán: el Cáliz de Oro se recoge aquí y se lleva por el portal
# Vestíbulo hasta el monumento de los orbes, donde se coloca. La vida es el nodo
# Salud del jugador (el mismo del calor del volcán); el HUD la muestra con la
# barra de roca de la cueva.

enum Estado { INICIO, JUGANDO, PAUSA, DERROTA }

const ID_NIVEL := "cueva"
const AUTO_INICIO := &"volcan_inicio_directo"
const ORBE_LLEVADO := &"volcan_orbe_llevado"
const DANO_TRAMPA := 25.0

var estado: Estado = Estado.INICIO
var estado_antes_pausa: Estado = Estado.JUGANDO

@onready var jugador = $Jugador
@onready var origen = $AltarRecoger
@onready var interfaz = $Interfaz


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

	jugador.agregar_objeto("espada_madera", "Espada de Madera", 1, "arma")
	jugador.equipar_espada(true)

	interfaz.actualizar_inventario(jugador.inventario)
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
	interfaz.mostrar_objetivo(lugar)


func _interactuar(altar: Node3D, actor: CharacterBody3D) -> void:
	if estado != Estado.JUGANDO or actor != jugador or not jugador.puede_interactuar():
		return
	if altar == origen and origen.tiene_objeto and not jugador.tiene_objeto("caliz_oro"):
		jugador.agregar_objeto("caliz_oro", "Cáliz de Oro", 1, "reliquia")
		_establecer_reliquia("espalda")
		jugador.play_grab()
		jugador.reproducir_orbe()


func reiniciar() -> void:
	get_tree().set_meta(AUTO_INICIO, true)
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var error := get_tree().reload_current_scene()
	if error != OK:
		get_tree().remove_meta(AUTO_INICIO)
		push_error("No se pudo reiniciar la cueva: " + error_string(error))
		_menu(Estado.DERROTA)
