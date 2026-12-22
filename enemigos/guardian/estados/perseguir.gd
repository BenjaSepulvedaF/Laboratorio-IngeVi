extends EstadoIA

# PERSEGUIR: va tras el jugador por la malla de navegación (rodeando pilares),
# más lento que él: corriendo se le puede escapar. Al llegar junto al jugador
# pasa a atacar.
#
# Si deja de verlo no se rinde de inmediato: durante unos segundos ("memoria")
# sigue hacia el último lugar donde lo vio.
#
# Transiciones:
#  - lo ve y está a distancia_ataque           -> ATACAR
#  - lleva más de `memoria` segundos sin verlo -> BUSCAR

# Cada cuánto recalcula el camino hacia el jugador. Recalcularlo en cada cuadro
# es caro e innecesario: el jugador no se mueve tanto en 0,2 s.
const INTERVALO_RUTA := 0.2

var guardian: Guardian:
	get:
		return agente as Guardian

var sin_ver := 0.0
var hasta_recalcular := 0.0


func entrar() -> void:
	sin_ver = 0.0
	hasta_recalcular = 0.0
	guardian.fijar_ojos(guardian.COLOR_OJOS_PERSECUCION, 5.0)


func actualizar(delta: float) -> void:
	if guardian.puede_ver_jugador():
		sin_ver = 0.0
	else:
		sin_ver += delta
		if sin_ver > guardian.memoria:
			cambiar_a("Buscar")
			return

	if sin_ver == 0.0 and guardian.distancia_al_jugador() <= guardian.distancia_ataque:
		cambiar_a("Atacar")
		return

	hasta_recalcular -= delta
	if hasta_recalcular <= 0.0:
		hasta_recalcular = INTERVALO_RUTA
		guardian.ir_hacia(guardian.ultima_posicion_vista)
	guardian.avanzar(guardian.velocidad_persecucion, delta)
