extends EstadoIA

# PATRULLAR: recorre en bucle los puntos de su ruta, esperando un momento en
# cada uno. Es el estado inicial: el guardián se mueve solo, sin que el jugador
# haga nada. Si ve al jugador pasa a ALERTA.

# Avisa al llegar a cada punto de la ruta (sonido de pasos, pruebas…).
signal punto_alcanzado(indice: int)

var guardian: Guardian:
	get:
		return agente as Guardian

# Punto de la ruta hacia el que va.
var indice := 0
# Tiempo que le queda esperando en el punto actual (0 = está caminando).
var espera := 0.0
# true entre entrar() y salir(): permite comprobar el ciclo OnEnter/OnExit.
var activo := false


func entrar() -> void:
	activo = true
	espera = 0.0
	guardian.fijar_ojos(guardian.COLOR_OJOS_PATRULLA)
	if guardian.puntos_ruta.is_empty():
		return
	# Al volver a patrullar (por ejemplo, tras perder al jugador) retoma la ruta
	# desde el punto más cercano en vez de cruzar toda la sala.
	indice = guardian.punto_mas_cercano()
	guardian.ir_hacia(guardian.puntos_ruta[indice])


func salir() -> void:
	activo = false
	espera = 0.0


func actualizar(delta: float) -> void:
	# Transición: si ve al jugador, deja la ruta y se pone en alerta.
	if guardian.puede_ver_jugador():
		cambiar_a("Alerta")
		return
	if guardian.puntos_ruta.is_empty():
		guardian.detener(delta)
		return
	if espera > 0.0:
		guardian.detener(delta)
		espera -= delta
		if espera <= 0.0:
			_siguiente_punto()
		return
	if guardian.cerca_de(guardian.puntos_ruta[indice]):
		espera = guardian.espera_en_punto
		punto_alcanzado.emit(indice)
		return
	guardian.avanzar(guardian.velocidad_patrulla, delta)


func _siguiente_punto() -> void:
	indice = (indice + 1) % guardian.puntos_ruta.size()
	guardian.ir_hacia(guardian.puntos_ruta[indice])
