class_name MaquinaEstados
extends Node

# Máquina de estados finitos (FSM) genérica.
#
# Sus hijos son los estados (scripts que heredan de EstadoIA). En cada momento hay
# exactamente un estado activo, y solo él se actualiza. Un cambio de estado
# siempre llama a salir() del anterior y luego a entrar() del nuevo, en ese
# orden: ningún estado queda "a medias".
#
# No decide nada por sí misma: las transiciones las piden los propios estados
# (cambiar_a) según lo que perciben. Así no hay condicionales anidados en un
# único script: cada estado lleva su propia lógica.

# Avisa cada transición (para el HUD de depuración, sonidos o pruebas).
signal estado_cambiado(anterior: String, nuevo: String)

@export var estado_inicial: EstadoIA

var actual: EstadoIA
var agente: Node


func iniciar(agente_controlado: Node) -> void:
	agente = agente_controlado
	for hijo in get_children():
		if hijo is EstadoIA:
			hijo.agente = agente
			hijo.maquina = self
	actual = estado_inicial
	actual.entrar()
	estado_cambiado.emit("", actual.name)


# La llama el agente en su _physics_process: así el orden es predecible
# (primero decide el estado, después se mueve el cuerpo).
func actualizar(delta: float) -> void:
	if actual:
		actual.actualizar(delta)


func cambiar_a(nombre: String) -> void:
	var siguiente := get_node_or_null(nombre) as EstadoIA
	if siguiente == null:
		push_error("MaquinaEstados: no existe el estado " + nombre)
		return
	if siguiente == actual:
		return
	var anterior := actual
	anterior.salir() # OnExit del estado que se abandona
	actual = siguiente
	actual.entrar() # OnEnter del nuevo estado
	estado_cambiado.emit(anterior.name, actual.name)


func nombre_actual() -> String:
	return actual.name if actual else ""
