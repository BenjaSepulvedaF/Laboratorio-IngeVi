extends EstadoIA

# MUERTO: estado final, sin transiciones de salida. Se entra cuando la Salud del
# guardián se agota (lo conecta Guardian._ready a la señal agotada).
#
# Al entrar: apaga los ojos, deja de chocar con el jugador y de recibir golpes,
# y se desmorona: cada pieza de piedra cae al suelo por su lado y, al rato, los
# restos se hunden. Avisa con Guardian.derrotado para que el nivel lleve la cuenta.

const DURACION_CAIDA := 0.45
const ESPERA_RESTOS := 2.0
const DURACION_HUNDIRSE := 1.2

var guardian: Guardian:
	get:
		return agente as Guardian


func entrar() -> void:
	guardian.velocity = Vector3.ZERO
	guardian.empuje = Vector3.ZERO
	guardian.fijar_ojos(Color(0.12, 0.04, 0.02), 0.0)
	guardian.mostrar_exclamacion(false)
	# Ya no es un obstáculo ni un blanco: el jugador puede pasar por encima.
	guardian.remove_from_group("enemigos")
	guardian.collision_layer = 0
	guardian.navegacion.avoidance_enabled = false
	_desmoronar()
	guardian.sonar(guardian.SONIDO_DESMORONA, 0.0)
	guardian.derrotado.emit(guardian)


func actualizar(_delta: float) -> void:
	pass # quieto para siempre (ni siquiera aplica gravedad: no se mueve)


func _desmoronar() -> void:
	var caida := guardian.create_tween().set_parallel()
	for pieza in guardian.visual.get_children():
		if not pieza is Node3D:
			continue
		# Cada pieza cae hacia fuera desde donde estaba, con un giro al azar.
		var fuera: Vector3 = pieza.position * Vector3(1.6, 0.0, 1.6)
		fuera += Vector3(randf_range(-0.45, 0.45), 0.0, randf_range(-0.45, 0.45))
		fuera.y = randf_range(0.12, 0.25)
		var giro := Vector3(randf_range(-80, 80), randf_range(-180, 180), randf_range(-80, 80))
		caida.tween_property(pieza, "position", fuera, DURACION_CAIDA) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		caida.tween_property(pieza, "rotation_degrees", giro, DURACION_CAIDA)
	# Después de un momento, los restos se hunden en el suelo y desaparecen.
	var restos := guardian.create_tween()
	restos.tween_interval(DURACION_CAIDA + ESPERA_RESTOS)
	restos.tween_property(guardian.visual, "position:y", -0.6, DURACION_HUNDIRSE)
	restos.tween_callback(guardian.visual.hide)
