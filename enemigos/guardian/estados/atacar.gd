extends EstadoIA

# ATACAR: golpe de piedra en tres fases, pensado para que sea justo:
#  1. ANTICIPACIÓN: se detiene, levanta los brazos y sus ojos brillan más.
#     Es el aviso: el jugador tiene tiempo_anticipacion segundos para alejarse.
#  2. GOLPE: baja los brazos de golpe. Solo en ese instante se comprueba si el
#     jugador sigue al alcance y delante; si es así, recibe daño y un empujón.
#  3. RECUPERACIÓN: queda expuesto unos instantes (la ventana para contraatacar)
#     mientras baja los brazos.
#
# Transiciones:
#  - al terminar, si el jugador sigue cerca y a la vista -> otro ataque
#  - si no                                             -> PERSEGUIR

enum Fase { ANTICIPACION, GOLPE, RECUPERACION }

const DURACION_GOLPE := 0.14
const BRAZOS_ARRIBA := 165.0 # grados (ver Guardian.pose_brazos)
const BRAZOS_GOLPE := 60.0

## Avisa en el instante del golpe si alcanzó al jugador (sonido, pruebas).
signal golpe_lanzado(acerto: bool)

var guardian: Guardian:
	get:
		return agente as Guardian

var fase := Fase.ANTICIPACION
var tiempo := 0.0
# Zumbido de carga mientras levanta los brazos: se corta en el golpe.
var sonido_aviso: AudioStreamPlayer3D


func entrar() -> void:
	_anticipar()


func salir() -> void:
	guardian.pose_brazos(0.0)
	SonidoSuelto.cortar(sonido_aviso)


func actualizar(delta: float) -> void:
	guardian.detener(delta)
	tiempo -= delta
	match fase:
		Fase.ANTICIPACION:
			# Sigue girando hacia el jugador mientras levanta los brazos: no se le
			# esquiva rodeándolo, sino alejándose a tiempo.
			if guardian.jugador:
				guardian.girar_hacia(guardian.jugador.global_position - guardian.global_position, delta)
			var avance := 1.0 - maxf(tiempo, 0.0) / guardian.tiempo_anticipacion
			guardian.pose_brazos(BRAZOS_ARRIBA * ease(avance, 0.5))
			guardian.fijar_ojos(guardian.COLOR_OJOS_PERSECUCION, lerpf(5.0, 14.0, avance))
			if tiempo <= 0.0:
				fase = Fase.GOLPE
				tiempo = DURACION_GOLPE
				_golpear()
		Fase.GOLPE:
			var avance := 1.0 - maxf(tiempo, 0.0) / DURACION_GOLPE
			guardian.pose_brazos(lerpf(BRAZOS_ARRIBA, BRAZOS_GOLPE, avance))
			if tiempo <= 0.0:
				fase = Fase.RECUPERACION
				tiempo = guardian.tiempo_recuperacion
				guardian.fijar_ojos(guardian.COLOR_OJOS_PERSECUCION, 5.0)
		Fase.RECUPERACION:
			var avance := 1.0 - maxf(tiempo, 0.0) / guardian.tiempo_recuperacion
			guardian.pose_brazos(lerpf(BRAZOS_GOLPE, 0.0, avance))
			if tiempo <= 0.0:
				if guardian.puede_ver_jugador() and guardian.distancia_al_jugador() <= guardian.distancia_ataque:
					_anticipar()
				else:
					cambiar_a("Perseguir")


func _anticipar() -> void:
	fase = Fase.ANTICIPACION
	tiempo = guardian.tiempo_anticipacion
	SonidoSuelto.cortar(sonido_aviso)
	sonido_aviso = guardian.sonar(guardian.SONIDO_AVISO, -4.0)


func _golpear() -> void:
	SonidoSuelto.cortar(sonido_aviso)
	var jugador := guardian.jugador
	# Rodar en el momento justo lo atraviesa: el jugador es invulnerable.
	var acerto: bool = guardian.jugador_en_alcance() and not jugador.get("invulnerable")
	if acerto:
		# El daño pasa por el mismo componente Salud que el calor y las trampas:
		# la barra de vida del HUD reacciona sola por su señal.
		jugador.salud.danar(guardian.dano_ataque, "guardian")
		guardian.sonar(guardian.SONIDO_GOLPE, 0.0)
		var hacia := jugador.global_position - guardian.global_position
		hacia.y = 0.0
		if hacia.length() > 0.01:
			jugador.aplicar_empuje(hacia.normalized() * guardian.empuje_ataque, 0.2)
		if jugador.has_method("sacudir_camara"):
			jugador.sacudir_camara(0.18, 0.3)
	golpe_lanzado.emit(acerto)
