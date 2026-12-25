extends EstadoIA

# PERSEGUIR del lanzador: en vez de ir pegado al jugador, busca quedar a media
# distancia y con línea de tiro.
#
#  - jugador lejos (más de distancia_maxima) o tapado -> se acerca por la malla
#  - jugador demasiado cerca (menos de distancia_minima) -> retrocede, despacio
#  - a buena distancia -> se queda quieto mirándolo
#
# Transiciones:
#  - puede lanzar (espera cumplida, a distancia y con línea de tiro) -> ATACAR
#  - lleva más de `memoria` segundos sin verlo                       -> BUSCAR

enum Modo { ACERCARSE, RETROCEDER, ESPERAR }

const INTERVALO_RUTA := 0.25
const PASO_RETROCESO := 4.0 # cuánto se aleja por cada cálculo de ruta (m)

var lanzador: Lanzador:
	get:
		return agente as Lanzador

var sin_ver := 0.0
var hasta_recalcular := 0.0
var modo := Modo.ESPERAR


func entrar() -> void:
	sin_ver = 0.0
	hasta_recalcular = 0.0
	modo = Modo.ESPERAR
	lanzador.fijar_ojos(lanzador.COLOR_OJOS_PERSECUCION, 5.0)


func actualizar(delta: float) -> void:
	if lanzador.puede_ver_jugador():
		sin_ver = 0.0
	else:
		sin_ver += delta
		if sin_ver > lanzador.memoria:
			cambiar_a("Buscar")
			return

	if sin_ver == 0.0 and lanzador.puede_lanzar():
		cambiar_a("Atacar")
		return

	var distancia := lanzador.distancia_al_jugador()
	var nuevo := Modo.ESPERAR
	if distancia < lanzador.distancia_minima:
		nuevo = Modo.RETROCEDER
	elif distancia > lanzador.distancia_maxima or not lanzador.linea_de_tiro():
		nuevo = Modo.ACERCARSE
	if nuevo != modo:
		modo = nuevo
		hasta_recalcular = 0.0 # cambió de idea: nueva ruta ya

	match modo:
		Modo.ESPERAR:
			lanzador.detener(delta)
			lanzador.girar_hacia(lanzador.ultima_posicion_vista - lanzador.global_position, delta)
		Modo.ACERCARSE:
			_recalcular(delta, lanzador.ultima_posicion_vista)
			lanzador.avanzar(lanzador.velocidad_persecucion, delta)
		Modo.RETROCEDER:
			var lejos := lanzador.global_position - lanzador.ultima_posicion_vista
			lejos.y = 0.0
			var destino := lanzador.global_position + lejos.normalized() * PASO_RETROCESO
			# El punto de la malla más cercano: si tiene un muro detrás, se desliza
			# por la pared en vez de quedarse empujándola.
			var mapa := lanzador.navegacion.get_navigation_map()
			_recalcular(delta, NavigationServer3D.map_get_closest_point(mapa, destino))
			lanzador.avanzar(lanzador.velocidad_retroceso, delta)


func _recalcular(delta: float, destino: Vector3) -> void:
	hasta_recalcular -= delta
	if hasta_recalcular <= 0.0:
		hasta_recalcular = INTERVALO_RUTA
		lanzador.ir_hacia(destino)
