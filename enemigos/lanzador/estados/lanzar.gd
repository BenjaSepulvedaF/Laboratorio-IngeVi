extends EstadoIA

# ATACAR del lanzador: arroja una roca de magma en tres fases.
#  1. CARGA: se detiene, sube los brazos y la roca crece y brilla sobre su
#     cabeza mientras gira hacia el jugador. Es el aviso (tiempo_carga).
#  2. LANZAMIENTO: baja los brazos y la roca sale en línea recta hacia donde
#     estaba el jugador en ese instante: moverse de lado o rodar la esquiva.
#  3. RECUPERACIÓN: un momento expuesto antes de volver a moverse.
#
# Un espadazo durante la carga lo interrumpe (Lanzador.recibir_golpe).
#
# Transición: al terminar (o si lo interrumpen) -> PERSEGUIR.

enum Fase { CARGA, LANZAMIENTO, RECUPERACION }

const SONIDO_CARGA := preload("res://assets/audio/cueva/lanzador_carga.wav")
const SONIDO_LANZA := preload("res://assets/audio/cueva/lanzador_lanza.wav")

const DURACION_LANZAMIENTO := 0.12
const DURACION_RECUPERACION := 0.45
const BRAZOS_ARRIBA := 170.0
const BRAZOS_LANZAMIENTO := 70.0

## Avisa al soltar la roca (pruebas, sonido).
signal proyectil_lanzado(roca: RocaMagma)

var lanzador: Lanzador:
	get:
		return agente as Lanzador

var fase := Fase.CARGA
var tiempo := 0.0
# Crepitar del magma mientras carga: se corta al lanzar o si lo interrumpen.
var sonido_carga: AudioStreamPlayer3D


func entrar() -> void:
	fase = Fase.CARGA
	tiempo = lanzador.tiempo_carga
	lanzador.roca_mano.visible = true
	lanzador.roca_mano.scale = Vector3.ONE * 0.2
	sonido_carga = lanzador.sonar(SONIDO_CARGA, -4.0)


func salir() -> void:
	lanzador.pose_brazos(0.0)
	lanzador.roca_mano.visible = false
	SonidoSuelto.cortar(sonido_carga)
	# También si lo interrumpieron: no puede volver a cargar de inmediato.
	lanzador.espera_lanzamiento = lanzador.espera_entre_lanzamientos


func actualizar(delta: float) -> void:
	lanzador.detener(delta)
	tiempo -= delta
	match fase:
		Fase.CARGA:
			if lanzador.jugador:
				lanzador.girar_hacia(lanzador.jugador.global_position - lanzador.global_position, delta)
			var avance := 1.0 - maxf(tiempo, 0.0) / lanzador.tiempo_carga
			lanzador.pose_brazos(BRAZOS_ARRIBA * ease(avance, 0.5))
			lanzador.roca_mano.scale = Vector3.ONE * lerpf(0.2, 1.0, avance)
			lanzador.fijar_ojos(lanzador.COLOR_OJOS_PERSECUCION, lerpf(5.0, 14.0, avance))
			if tiempo <= 0.0:
				_lanzar()
				fase = Fase.LANZAMIENTO
				tiempo = DURACION_LANZAMIENTO
		Fase.LANZAMIENTO:
			var avance := 1.0 - maxf(tiempo, 0.0) / DURACION_LANZAMIENTO
			lanzador.pose_brazos(lerpf(BRAZOS_ARRIBA, BRAZOS_LANZAMIENTO, avance))
			if tiempo <= 0.0:
				fase = Fase.RECUPERACION
				tiempo = DURACION_RECUPERACION
				lanzador.fijar_ojos(lanzador.COLOR_OJOS_PERSECUCION, 5.0)
		Fase.RECUPERACION:
			var avance := 1.0 - maxf(tiempo, 0.0) / DURACION_RECUPERACION
			lanzador.pose_brazos(lerpf(BRAZOS_LANZAMIENTO, 0.0, avance))
			if tiempo <= 0.0:
				cambiar_a("Perseguir")


func _lanzar() -> void:
	var origen := lanzador.punto_lanzamiento()
	lanzador.roca_mano.visible = false
	SonidoSuelto.cortar(sonido_carga)
	lanzador.sonar(SONIDO_LANZA, -2.0)
	if lanzador.jugador == null:
		return
	var roca := RocaMagma.new()
	roca.direccion = (lanzador.pecho_jugador() - origen).normalized()
	roca.velocidad = lanzador.velocidad_proyectil
	roca.dano = lanzador.dano_proyectil
	roca.excluir = [lanzador.get_rid()]
	lanzador.get_parent().add_child(roca)
	roca.global_position = origen
	proyectil_lanzado.emit(roca)
