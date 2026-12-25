class_name Lanzador
extends Guardian

# Lanzador: enemigo a distancia de la cueva. Es un Guardian (hereda la
# navegación, la percepción, la salud, el destello, la separación y la muerte)
# con otra forma de pelear: se mantiene lejos y arroja rocas de magma.
#
# Usa la misma máquina de estados y los mismos nombres de estado que el
# guardián, pero dos nodos llevan otro script (ver lanzador.tscn):
#  - "Perseguir" -> mantener_distancia.gd: se acerca si está lejos o tapado,
#    retrocede si el jugador se le echa encima y, si puede, pasa a lanzar.
#  - "Atacar"    -> lanzar.gd: carga la roca sobre la cabeza (el aviso) y la arroja.
# Como los estados piden las transiciones por nombre, Patrullar, Alerta, Buscar
# y Muerto sirven sin cambios.
#
# Contra él: acercarse rápido (camina lento al retroceder) y golpearlo mientras
# carga, que le corta el lanzamiento; o rodar a través de la roca.

@export_group("Lanzamiento")
## Más cerca que esto, retrocede para ganar distancia (m).
@export var distancia_minima := 5.0
## Más lejos que esto, se acerca antes de lanzar (m).
@export var distancia_maxima := 12.0
## Velocidad al retroceder: menor que la del jugador, se le puede alcanzar.
@export var velocidad_retroceso := 3.0
## Segundos con la roca en alto antes de lanzarla: la ventana para reaccionar.
@export var tiempo_carga := 0.8
## Segundos mínimos entre un lanzamiento y el siguiente.
@export var espera_entre_lanzamientos := 1.8
@export var dano_proyectil := 15.0
## Velocidad de la roca (m/s). A 12 m/s tarda ~0,7 s en cruzar 8 m.
@export var velocidad_proyectil := 12.0

var espera_lanzamiento := 0.0

@onready var roca_mano: MeshInstance3D = $Visual/Roca


func _physics_process(delta: float) -> void:
	espera_lanzamiento = maxf(0.0, espera_lanzamiento - delta)
	super(delta)


## Desde dónde sale la roca (entre las manos, sobre la cabeza).
func punto_lanzamiento() -> Vector3:
	return roca_mano.global_position


## ¿Puede acertarle desde aquí? (nada entre la roca y el jugador)
func linea_de_tiro() -> bool:
	return hay_linea_hasta_jugador(punto_lanzamiento())


## ¿Está listo para lanzar ahora mismo?
func puede_lanzar() -> bool:
	return espera_lanzamiento <= 0.0 and distancia_al_jugador() <= distancia_maxima and linea_de_tiro()


## Igual que el guardián, pero un golpe mientras carga le corta el lanzamiento:
## premia ir a por él en vez de quedarse lejos esquivando.
func recibir_golpe(dano: float, desde: Vector3) -> bool:
	if not super(dano, desde):
		return false
	if not salud.agotada_ya and maquina.nombre_actual() == "Atacar":
		maquina.cambiar_a("Perseguir")
	return true
