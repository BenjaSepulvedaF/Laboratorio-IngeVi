class_name EstadoIA
extends Node

# Base de todos los estados de una máquina de estados finitos (FSM).
#
# Cada estado es un nodo hijo de una MaquinaEstados y sigue el patrón
# OnEnter / OnExit:
#  - entrar(): lo que ocurre al llegar al estado (fijar velocidad, color, destino…).
#  - actualizar(delta): la lógica continua mientras el estado está activo; aquí
#    se deciden las transiciones llamando a cambiar_a("OtroEstado").
#  - salir(): lo que se limpia al abandonarlo (temporizadores, efectos…).
#
# Un estado no conoce a los demás por referencia: solo pide la transición por
# nombre. Así agregar o quitar estados no obliga a tocar el resto.

# El personaje que controla la máquina (por ejemplo, un Guardian).
var agente: Node
var maquina: MaquinaEstados


func entrar() -> void:
	pass


func salir() -> void:
	pass


func actualizar(_delta: float) -> void:
	pass


func cambiar_a(nombre: String) -> void:
	maquina.cambiar_a(nombre)
