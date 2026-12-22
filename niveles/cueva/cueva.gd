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
# la muestra en el HUD y, al caer el último, rompe el sello.

enum Estado { INICIO, JUGANDO, PAUSA, DERROTA }

const ID_NIVEL := "cueva"
const AUTO_INICIO := &"volcan_inicio_directo"
const ORBE_LLEVADO := &"volcan_orbe_llevado"
const DANO_TRAMPA := 25.0

var estado: Estado = Estado.INICIO
var estado_antes_pausa: Estado = Estado.JUGANDO
var guardianes: Array[Node] = []
var derrotados := 0
var sellado := false

@onready var jugador = $Jugador
@onready var origen = $AltarRecoger
@onready var interfaz = $Interfaz
@onready var sello: Node3D = $SelloCaliz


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
	_preparar_guardianes()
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
	interfaz.mostrar_objetivo("sellado" if lugar == "origen" and sellado else lugar)


func _preparar_guardianes() -> void:
	guardianes = get_tree().get_nodes_in_group("guardianes")
	for guardian in guardianes:
		guardian.derrotado.connect(_on_guardian_derrotado)
	# Si el Cáliz ya está en el monumento no hay nada que proteger.
	sellado = not guardianes.is_empty() and not Progreso.entregado(ID_NIVEL)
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
	if sellado and derrotados >= guardianes.size():
		_romper_sello()


func _romper_sello() -> void:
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
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var error := get_tree().reload_current_scene()
	if error != OK:
		get_tree().remove_meta(AUTO_INICIO)
		push_error("No se pudo reiniciar la cueva: " + error_string(error))
		_menu(Estado.DERROTA)
