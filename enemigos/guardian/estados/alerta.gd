extends EstadoIA

# ALERTA: acaba de descubrir al jugador. Se detiene, se gira hacia él, los ojos
# se ponen amarillos y aparece un "!" sobre su cabeza. Es un aviso: le da al
# jugador un instante para reaccionar (huir o esconderse) antes de la persecución.
#
# Transiciones:
#  - pasado tiempo_alerta y todavía lo ve  -> PERSEGUIR
#  - lo pierde de vista durante la alerta  -> BUSCAR (va a donde lo vio)

var guardian: Guardian:
	get:
		return agente as Guardian

var restante := 0.0


func entrar() -> void:
	restante = guardian.tiempo_alerta
	guardian.fijar_ojos(guardian.COLOR_OJOS_ALERTA, 4.0)
	guardian.mostrar_exclamacion(true)
	# En las oleadas aparecen varios a la vez: más bajo para que no tape todo.
	guardian.sonar(guardian.SONIDO_DETECTA, -12.0 if guardian.siempre_alerta else -5.0)
	guardian.jugador_detectado.emit(guardian)


func salir() -> void:
	guardian.mostrar_exclamacion(false)


func actualizar(delta: float) -> void:
	guardian.detener(delta)
	if not guardian.puede_ver_jugador():
		cambiar_a("Buscar")
		return
	guardian.girar_hacia(guardian.ultima_posicion_vista - guardian.global_position, delta)
	restante -= delta
	if restante <= 0.0:
		cambiar_a("Perseguir")
