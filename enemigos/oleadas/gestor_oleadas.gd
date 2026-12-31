class_name GestorOleadas
extends Node

# Combate por oleadas de la cueva (LAB 5).
#
# Hace aparecer los enemigos de cada oleada, cuenta los que caen y, cuando no
# queda ninguno, deja un cristal de vida y lanza la siguiente tras una pausa.
# No sabe nada del nivel: solo avisa con señales (patrón Observer). La cueva las
# escucha para cerrar la entrada, actualizar el HUD y romper el sello.
#
# Los enemigos de oleada siempre ven al jugador (Guardian.siempre_alerta): ya no
# es sigilo, es una pelea.

## Empieza la oleada `numero` (1, 2, 3…) de `total`.
signal oleada_iniciada(numero: int, total: int)
## Cambió la cuenta de la oleada actual (también al empezarla, con 0).
signal enemigos_cambiados(derrotados: int, total: int)
## Cayó el último enemigo de la oleada `numero`.
signal oleada_superada(numero: int, total: int)
## Se superaron todas las oleadas.
signal oleadas_terminadas

const COLOR_CRISTAL := Color(0.78, 0.45, 1.0) # amatista: el cristal de la cueva
const COLOR_APARICION := Color(1.0, 0.45, 0.15)
const SEGUNDOS_RESTOS := 3.5 # el guardián caído se borra al terminar de hundirse
const SONIDO_CRISTAL := preload("res://assets/audio/cueva/cristal_cura.wav")

## Las oleadas en orden. Cada una es un recurso Oleada editable aquí mismo.
@export var oleadas: Array[Oleada] = []
@export var escena_guardian: PackedScene
@export var escena_lanzador: PackedScene
## Nodo cuyos hijos (Marker3D) son los lugares donde pueden aparecer enemigos.
@export var puntos_aparicion: Node3D
## Nodo cuyos hijos (Marker3D) marcan dónde aparece el cristal de cada oleada.
@export var puntos_cristal: Node3D
## Dónde se agregan los enemigos y cristales (por defecto, el nivel).
@export var contenedor: Node3D
## Segundos de respiro entre una oleada y la siguiente.
@export var pausa_entre_oleadas := 4.0
## Segundos entre la aparición de un enemigo y el siguiente.
@export var intervalo_aparicion := 0.45
## Fracción de la vida máxima que recupera el cristal de cada oleada.
@export_range(0.0, 1.0) var recuperacion_cristal := 0.5

var indice := -1 # oleada actual (0 = la primera); -1 = no empezó
var derrotados := 0
var total := 0
var activo := false
var vivos: Array[Guardian] = []
var cristales: Array[Cristal] = []


func _ready() -> void:
	if contenedor == null:
		contenedor = get_parent() as Node3D


## Empieza el combate por la oleada `desde` (0 = la primera).
func comenzar(desde := 0) -> void:
	if oleadas.is_empty() or activo:
		return
	activo = true
	_iniciar_oleada(desde)


## Corta el combate (por ejemplo, si el jugador muere): no aparece nada más.
func detener() -> void:
	activo = false


func numero_actual() -> int:
	return indice + 1


func _iniciar_oleada(i: int) -> void:
	indice = i
	derrotados = 0
	var oleada := oleadas[i]
	total = oleada.total()
	oleada_iniciada.emit(numero_actual(), oleadas.size())
	enemigos_cambiados.emit(0, total)
	var lugares := _elegir_lugares(total)
	# Los lanzadores toman los lugares más lejanos: desde ahí disparan mientras
	# los guardianes van a por el jugador.
	var desde := _posicion_jugador()
	lugares.sort_custom(func(a: Vector3, b: Vector3): return a.distance_to(desde) > b.distance_to(desde))
	for k in lugares.size():
		# Temporizador que se detiene con la pausa: nada aparece con el menú abierto.
		await get_tree().create_timer(intervalo_aparicion, false).timeout
		if not activo or indice != i:
			return
		_aparecer(oleada, lugares[k], k < oleada.lanzadores)


func _aparecer(oleada: Oleada, lugar: Vector3, es_lanzador: bool) -> void:
	var escena := escena_lanzador if es_lanzador and escena_lanzador else escena_guardian
	var guardian := escena.instantiate() as Guardian
	guardian.siempre_alerta = true
	if not guardian is Lanzador:
		guardian.velocidad_persecucion = oleada.velocidad_persecucion
		guardian.tiempo_anticipacion = oleada.tiempo_anticipacion
		guardian.dano_ataque = oleada.dano_ataque
		# Antes de agregarlo: Salud llena la barra con el máximo al entrar al árbol.
		guardian.get_node("Salud").maximo = oleada.salud
	guardian.position = lugar
	contenedor.add_child(guardian)
	guardian.derrotado.connect(_on_derrotado)
	vivos.append(guardian)
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	if jugador:
		var hacia := jugador.global_position - lugar
		guardian.rotation.y = atan2(-hacia.x, -hacia.z)
	guardian.emerger()
	_destello(lugar)


func _on_derrotado(guardian: Guardian) -> void:
	vivos.erase(guardian)
	get_tree().create_timer(SEGUNDOS_RESTOS, false).timeout.connect(guardian.queue_free)
	if not activo:
		return
	derrotados += 1
	enemigos_cambiados.emit(derrotados, total)
	if derrotados >= total:
		_oleada_completa()


func _oleada_completa() -> void:
	var i := indice
	oleada_superada.emit(numero_actual(), oleadas.size())
	_crear_cristal(i)
	if i + 1 >= oleadas.size():
		activo = false
		oleadas_terminadas.emit()
		return
	await get_tree().create_timer(pausa_entre_oleadas, false).timeout
	if activo and indice == i:
		_iniciar_oleada(i + 1)


# Los lugares más lejanos al jugador, mezclados: los enemigos no aparecen encima
# de él y tampoco siempre en el mismo orden.
func _elegir_lugares(cantidad: int) -> Array[Vector3]:
	var lugares: Array[Vector3] = []
	if puntos_aparicion:
		for punto in puntos_aparicion.get_children():
			if punto is Node3D:
				lugares.append(punto.global_position)
	if lugares.is_empty():
		lugares.append(Vector3.ZERO)
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	if jugador:
		var desde := jugador.global_position
		lugares.sort_custom(func(a: Vector3, b: Vector3): return a.distance_to(desde) > b.distance_to(desde))
	var lejanos := lugares.slice(0, maxi(cantidad, ceili(lugares.size() * 0.75)))
	lejanos.shuffle()
	var elegidos: Array[Vector3] = []
	for k in cantidad:
		# Si hay más enemigos que lugares, el que repite sale un poco corrido.
		var extra := Vector3(1.2, 0.0, 0.0).rotated(Vector3.UP, k) if k >= lejanos.size() else Vector3.ZERO
		elegidos.append(lejanos[k % lejanos.size()] + extra)
	return elegidos


func _posicion_jugador() -> Vector3:
	var jugador := get_tree().get_first_node_in_group("jugador") as Node3D
	return jugador.global_position if jugador else Vector3.ZERO


func _crear_cristal(i: int) -> void:
	var cristal := Cristal.new()
	cristal.color = COLOR_CRISTAL
	cristal.recuperacion = recuperacion_cristal
	cristal.sonido_recoger = SONIDO_CRISTAL
	cristal.tono_recoger = 1.0
	var lugar := Vector3(0, 0.9, 0)
	if puntos_cristal and puntos_cristal.get_child_count() > 0:
		lugar = (puntos_cristal.get_child(i % puntos_cristal.get_child_count()) as Node3D).global_position
	cristal.position = lugar
	contenedor.add_child(cristal)
	cristal.recogido.connect(func(c: Cristal): cristales.erase(c))
	cristales.append(cristal)
	_destello(lugar, COLOR_CRISTAL)


# Un fogonazo de luz donde aparece algo: se ve de lejos y avisa de dónde viene.
func _destello(lugar: Vector3, color := COLOR_APARICION) -> void:
	var luz := OmniLight3D.new()
	luz.light_color = color
	luz.light_energy = 6.0
	luz.omni_range = 6.0
	luz.position = lugar + Vector3.UP
	contenedor.add_child(luz)
	var tween := luz.create_tween()
	tween.tween_property(luz, "light_energy", 0.0, 0.8)
	tween.tween_callback(luz.queue_free)
