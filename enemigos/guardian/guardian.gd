class_name Guardian
extends CharacterBody3D

# Guardián de la cueva: enemigo autónomo que custodia el Cáliz de Oro.
#
# Qué hace en cada momento lo decide su máquina de estados (nodo hijo
# MaquinaEstados, con un estado por nodo). Este script no toma decisiones: solo
# ofrece las acciones que usan los estados (navegar hacia un punto, detenerse,
# girar) y guarda los parámetros configurables desde el inspector.
#
# Se mueve con NavigationAgent3D sobre la NavigationRegion3D del nivel, así que
# rodea los pilares y muros en vez de caminar en línea recta.

@export_group("Patrulla")
## Nodo cuyos hijos (Marker3D) son los puntos de la ruta, en orden. Se recorren en bucle.
@export var ruta: Node3D
@export var velocidad_patrulla := 2.0
## Segundos que se queda quieto en cada punto antes de seguir.
@export var espera_en_punto := 1.0

@export_group("Depuración")
## Muestra el nombre del estado actual sobre la cabeza (útil para el video).
@export var mostrar_estado := false

const GIRO := 8.0 # velocidad de giro hacia donde avanza (rad/s)
const LLEGADA := 0.6 # distancia horizontal para dar un punto por alcanzado
const COLOR_OJOS_PATRULLA := Color(1.0, 0.62, 0.18)

var puntos_ruta: Array[Vector3] = []

@onready var navegacion: NavigationAgent3D = $NavigationAgent3D
@onready var maquina: MaquinaEstados = $MaquinaEstados
@onready var salud: Salud = $Salud
@onready var etiqueta_estado: Label3D = $EtiquetaEstado
@onready var ojos: MeshInstance3D = $Visual/Cabeza/Ojos


func _ready() -> void:
	add_to_group("guardianes")
	if ruta:
		for punto in ruta.get_children():
			if punto is Node3D:
				puntos_ruta.append(punto.global_position)
	etiqueta_estado.visible = mostrar_estado
	maquina.estado_cambiado.connect(_on_estado_cambiado)
	# El servidor de navegación carga la malla del nivel al terminar un cuadro de
	# física. Si la FSM pidiera un destino antes, el agente no encontraría camino
	# (y no lo volvería a buscar), así que arranca cuando el mapa está listo.
	set_physics_process(false)
	while NavigationServer3D.map_get_iteration_id(navegacion.get_navigation_map()) == 0:
		await get_tree().physics_frame
	maquina.iniciar(self)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	maquina.actualizar(delta)


# --- Acciones que usan los estados ------------------------------------------

## Fija el destino de la navegación: el agente calcula el camino por la malla.
func ir_hacia(destino: Vector3) -> void:
	navegacion.set_target_position(destino)


## Avanza un paso por el camino calculado, a la velocidad indicada (m/s).
func avanzar(velocidad: float, delta: float) -> void:
	var siguiente := navegacion.get_next_path_position()
	var direccion := siguiente - global_position
	direccion.y = 0.0
	if direccion.length() > 0.05:
		direccion = direccion.normalized()
		velocity.x = direccion.x * velocidad
		velocity.z = direccion.z * velocidad
		girar_hacia(direccion, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	_mover(delta)


## Frena hasta quedar quieto (sin dejar de aplicar la gravedad).
func detener(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	_mover(delta)


## Gira suavemente para mirar en la dirección dada (solo en el plano).
func girar_hacia(direccion: Vector3, delta: float) -> void:
	direccion.y = 0.0
	if direccion.length() < 0.01:
		return
	var objetivo := atan2(-direccion.x, -direccion.z)
	rotation.y = lerp_angle(rotation.y, objetivo, minf(1.0, GIRO * delta))


## ¿Está a distancia de llegada de este punto? (solo cuenta el plano horizontal)
func cerca_de(punto: Vector3) -> bool:
	var diferencia := punto - global_position
	diferencia.y = 0.0
	return diferencia.length() < LLEGADA


## Índice del punto de la ruta más cercano: al volver a patrullar sigue desde ahí.
func punto_mas_cercano() -> int:
	var mejor := 0
	for i in puntos_ruta.size():
		if global_position.distance_to(puntos_ruta[i]) < global_position.distance_to(puntos_ruta[mejor]):
			mejor = i
	return mejor


## El color de los ojos muestra el estado de un vistazo.
func fijar_ojos(color: Color, energia := 2.5) -> void:
	var material := ojos.get_surface_override_material(0) as StandardMaterial3D
	material.albedo_color = color
	material.emission = color
	material.emission_energy_multiplier = energia


func _mover(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()


func _on_estado_cambiado(_anterior: String, nuevo: String) -> void:
	etiqueta_estado.text = nuevo
