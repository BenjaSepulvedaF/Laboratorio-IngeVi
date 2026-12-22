extends EstadoIA

# BUSCAR: perdió al jugador. Camina hasta el último lugar donde lo vio y allí
# mira a un lado y a otro durante unos segundos. Si lo vuelve a ver lo persigue
# de inmediato (ya estaba alerta); si no, se rinde y vuelve a su ruta.
#
# Transiciones:
#  - lo ve                                -> PERSEGUIR
#  - pasa tiempo_busqueda sin encontrarlo  -> PATRULLAR

const VELOCIDAD_BUSQUEDA := 2.6
const GIRO_BUSQUEDA := 1.8 # rad/s al mirar alrededor

var guardian: Guardian:
	get:
		return agente as Guardian

var llego := false
var restante := 0.0
var sentido := 1.0


func entrar() -> void:
	llego = false
	restante = guardian.tiempo_busqueda
	sentido = 1.0
	guardian.fijar_ojos(guardian.COLOR_OJOS_BUSQUEDA, 3.0)
	guardian.ir_hacia(guardian.ultima_posicion_vista)


func actualizar(delta: float) -> void:
	if guardian.puede_ver_jugador():
		cambiar_a("Perseguir")
		return
	if not llego:
		# NavigationAgent3D avisa cuando ya no queda camino (llegó o no se puede acercar más).
		if guardian.cerca_de(guardian.ultima_posicion_vista) or guardian.navegacion.is_navigation_finished():
			llego = true
		else:
			guardian.avanzar(VELOCIDAD_BUSQUEDA, delta)
			return
	# Mira a un lado y a otro: cambia de sentido a mitad de la búsqueda.
	guardian.detener(delta)
	guardian.rotation.y += GIRO_BUSQUEDA * sentido * delta
	restante -= delta
	if restante < guardian.tiempo_busqueda * 0.5:
		sentido = -1.0
	if restante <= 0.0:
		cambiar_a("Patrullar")
