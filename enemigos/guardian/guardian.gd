class_name Guardian
extends CharacterBody3D

# Guardián de la cueva: enemigo autónomo que custodia el Cáliz de Oro.
#
# Qué hace en cada momento lo decide su máquina de estados (nodo hijo
# MaquinaEstados, con un estado por nodo). Este script no toma decisiones: solo
# ofrece las acciones que usan los estados (navegar hacia un punto, detenerse,
# girar) y guarda los parámetros configurables desde el inspector.
#
# Se mueve con NavigationAgent3D sobre la NavigationRegion3D del nivel, así que
# rodea los pilares y muros en vez de caminar en línea recta.
#
# Percepción (puede_ver_jugador): el jugador se detecta solo si cumple las tres
# condiciones a la vez: está dentro del rango, dentro del cono de visión (o muy
# cerca, aunque esté a la espalda) y no hay una pared o pilar en medio
# (raycast). Agacharse reduce el rango: permite pasar a escondidas.

@export_group("Patrulla")
## Nodo cuyos hijos (Marker3D) son los puntos de la ruta, en orden. Se recorren en bucle.
@export var ruta: Node3D
@export var velocidad_patrulla := 2.0
## Segundos que se queda quieto en cada punto antes de seguir.
@export var espera_en_punto := 1.0

@export_group("Detección")
## Distancia máxima a la que ve al jugador (m).
@export var rango_vision := 10.0
## Apertura total del cono de visión, en grados (90 = 45° a cada lado).
@export_range(10.0, 360.0) var angulo_vision := 90.0
## A esta distancia lo nota aunque esté fuera del cono (lo "oye"), si nada los separa.
@export var rango_cercania := 2.5
## El rango se multiplica por esto si el jugador va agachado (sigilo).
@export_range(0.1, 1.0) var factor_agachado := 0.55

@export_group("Persecución")
## Segundos que se queda quieto mirando al jugador antes de perseguirlo.
@export var tiempo_alerta := 0.7
## Algo más lenta que el jugador (5 m/s): escapar es posible, pero cuesta.
@export var velocidad_persecucion := 4.2
## Segundos que sigue persiguiendo sin verlo antes de pasar a buscarlo.
@export var memoria := 1.5
## Segundos que busca mirando alrededor en el último lugar donde lo vio.
@export var tiempo_busqueda := 3.0

@export_group("Ataque")
## A esta distancia del jugador deja de perseguir y empieza a atacar (m).
@export var distancia_ataque := 1.6
## Alcance real del golpe: si el jugador se aleja más durante el aviso, falla (m).
@export var alcance_ataque := 2.1
@export var dano_ataque := 20.0
## Aviso antes del golpe (brazos en alto): la ventana para esquivar.
@export var tiempo_anticipacion := 0.55
## Pausa después del golpe: la ventana para contraatacar.
@export var tiempo_recuperacion := 0.7
## Fuerza con la que el golpe empuja al jugador.
@export var empuje_ataque := 14.0
## Tras recibir un espadazo, los siguientes no hacen daño durante este tiempo:
## hacer clic sin parar no sirve, hay que espaciar los golpes.
@export var invulnerabilidad := 0.5

@export_group("Oleadas")
## Siempre ve al jugador, esté donde esté (enemigos de oleada: ya no hay sigilo).
@export var siempre_alerta := false

@export_group("Depuración")
## Muestra el nombre del estado actual sobre la cabeza (útil para el video).
@export var mostrar_estado := false

const GIRO := 8.0 # velocidad de giro hacia donde avanza (rad/s)

# Sonidos (3D: se oyen desde donde está el guardián). Los usan los estados.
const SONIDO_DETECTA := preload("res://assets/audio/cueva/guardian_detecta.wav")
const SONIDO_AVISO := preload("res://assets/audio/cueva/guardian_aviso.wav")
const SONIDO_GOLPE := preload("res://assets/audio/cueva/guardian_golpe.wav")
const SONIDO_GOLPEADO := preload("res://assets/audio/cueva/guardian_golpeado.wav")
const SONIDO_DESMORONA := preload("res://assets/audio/cueva/guardian_desmorona.wav")
const LLEGADA := 0.6 # distancia horizontal para dar un punto por alcanzado
const COLOR_OJOS_PATRULLA := Color(1.0, 0.62, 0.18)
const COLOR_OJOS_ALERTA := Color(1.0, 0.92, 0.2)
const COLOR_OJOS_PERSECUCION := Color(1.0, 0.08, 0.04)
const COLOR_OJOS_BUSQUEDA := Color(1.0, 0.4, 0.08)
const ALTURA_OJOS := 1.75 # desde los pies del guardián
const MASCARA_OBSTACULOS := 1 # capa del mundo: suelo, muros y pilares
const HOMBRO := Vector3(0.68, 1.475, 0.0) # pivote de los brazos (lado derecho)
const LARGO_BRAZO := 0.95
const EMPUJE_RECIBIDO := 5.0 # m/s con que retrocede al recibir un espadazo
# Separación: dentro de esta distancia, los guardianes se apartan entre sí al
# caminar (como en una bandada), para rodear al jugador en vez de amontonarse.
const DISTANCIA_SEPARACION := 1.8
const FUERZA_SEPARACION := 1.4

## Avisa cuando descubre al jugador (sonidos, otros guardianes, pruebas).
signal jugador_detectado(guardian: Guardian)
## Avisa cuando recibe un golpe del jugador.
signal golpeado(dano: float)
## Avisa una sola vez, al quedarse sin salud (el nivel cuenta los derrotados).
signal derrotado(guardian: Guardian)

var puntos_ruta: Array[Vector3] = []
var jugador: CharacterBody3D
# Dónde vio al jugador por última vez: ahí lo va a buscar si lo pierde.
var ultima_posicion_vista := Vector3.ZERO
# Velocidad extra que no deciden los estados (retroceso al recibir un golpe). Se
# suma al moverse y se apaga sola, sin que el estado activo tenga que saberlo.
var empuje := Vector3.ZERO
var invulnerable_restante := 0.0
var material_destello: StandardMaterial3D
var tween_destello: Tween

@onready var navegacion: NavigationAgent3D = $NavigationAgent3D
@onready var maquina: MaquinaEstados = $MaquinaEstados
@onready var salud: Salud = $Salud
@onready var etiqueta_estado: Label3D = $EtiquetaEstado
@onready var ojos: MeshInstance3D = $Visual/Cabeza/Ojos
@onready var exclamacion: Label3D = $Exclamacion
@onready var visual: Node3D = $Visual
@onready var brazo_izq: MeshInstance3D = $Visual/BrazoIzq
@onready var brazo_der: MeshInstance3D = $Visual/BrazoDer


func _ready() -> void:
	add_to_group("guardianes")
	add_to_group("enemigos") # la espada del jugador daña a todo lo de este grupo
	material_destello = StandardMaterial3D.new()
	material_destello.albedo_color = Color(1, 1, 1, 0.75)
	material_destello.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material_destello.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if ruta:
		for punto in ruta.get_children():
			if punto is Node3D:
				puntos_ruta.append(punto.global_position)
	exclamacion.visible = false
	etiqueta_estado.visible = mostrar_estado
	maquina.estado_cambiado.connect(_on_estado_cambiado)
	# Sin salud pasa a MUERTO desde cualquier estado.
	salud.agotada.connect(func(_causa): maquina.cambiar_a("Muerto"))
	# El servidor de navegación carga la malla del nivel al terminar un cuadro de
	# física. Si la FSM pidiera un destino antes, el agente no encontraría camino
	# (y no lo volvería a buscar), así que arranca cuando el mapa está listo.
	set_physics_process(false)
	while NavigationServer3D.map_get_iteration_id(navegacion.get_navigation_map()) == 0:
		await get_tree().physics_frame
	maquina.iniciar(self)
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	invulnerable_restante = maxf(0.0, invulnerable_restante - delta)
	maquina.actualizar(delta)


# --- Acciones que usan los estados ------------------------------------------

## Fija el destino de la navegación: el agente calcula el camino por la malla.
func ir_hacia(destino: Vector3) -> void:
	navegacion.set_target_position(destino)


## Avanza un paso por el camino calculado, a la velocidad indicada (m/s).
func avanzar(velocidad: float, delta: float) -> void:
	var siguiente := navegacion.get_next_path_position()
	var direccion := siguiente - global_position
	direccion.y = 0.0
	if direccion.length() > 0.05:
		direccion = (direccion.normalized() + separacion()).normalized()
		velocity.x = direccion.x * velocidad
		velocity.z = direccion.z * velocidad
		girar_hacia(direccion, delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	_mover(delta)


## Suma de "empujones" que lo alejan de los guardianes cercanos: más fuerte
## cuanto más cerca están. Se combina con la dirección del camino al avanzar.
func separacion() -> Vector3:
	var total := Vector3.ZERO
	for otro in get_tree().get_nodes_in_group("enemigos"):
		if otro == self:
			continue
		var lejos: Vector3 = global_position - otro.global_position
		lejos.y = 0.0
		var distancia := lejos.length()
		if distancia < 0.01:
			lejos = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) # justo encima: cualquier lado
			distancia = 0.01
		if distancia < DISTANCIA_SEPARACION:
			total += lejos.normalized() * (1.0 - distancia / DISTANCIA_SEPARACION) * FUERZA_SEPARACION
	return total


## Frena hasta quedar quieto (sin dejar de aplicar la gravedad).
func detener(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 12.0 * delta)
	velocity.z = move_toward(velocity.z, 0.0, 12.0 * delta)
	_mover(delta)


## Gira suavemente para mirar en la dirección dada (solo en el plano).
func girar_hacia(direccion: Vector3, delta: float) -> void:
	direccion.y = 0.0
	if direccion.length() < 0.01:
		return
	var objetivo := atan2(-direccion.x, -direccion.z)
	rotation.y = lerp_angle(rotation.y, objetivo, minf(1.0, GIRO * delta))


## ¿Está a distancia de llegada de este punto? (solo cuenta el plano horizontal)
func cerca_de(punto: Vector3) -> bool:
	var diferencia := punto - global_position
	diferencia.y = 0.0
	return diferencia.length() < LLEGADA


## Índice del punto de la ruta más cercano: al volver a patrullar sigue desde ahí.
func punto_mas_cercano() -> int:
	var mejor := 0
	for i in puntos_ruta.size():
		if global_position.distance_to(puntos_ruta[i]) < global_position.distance_to(puntos_ruta[mejor]):
			mejor = i
	return mejor


# --- Percepción ---------------------------------------------------------------

## ¿Ve al jugador ahora mismo? Rango + cono de visión + línea de visión.
## Si lo ve, guarda su posición en ultima_posicion_vista.
func puede_ver_jugador() -> bool:
	# Se busca aquí y no en _ready: el jugador puede estar más abajo en la escena
	# y todavía no haberse unido a su grupo cuando el guardián arranca.
	if jugador == null or not is_instance_valid(jugador):
		jugador = get_tree().get_first_node_in_group("jugador") as CharacterBody3D
	if jugador == null:
		return false
	var salud_jugador: Salud = jugador.get("salud")
	if salud_jugador and salud_jugador.agotada_ya:
		return false # ya perdió: no tiene sentido seguir persiguiéndolo
	if siempre_alerta:
		ultima_posicion_vista = jugador.global_position
		return true
	var ojo := global_position + Vector3.UP * ALTURA_OJOS
	var hacia := pecho_jugador() - ojo
	hacia.y = 0.0
	var distancia := hacia.length()

	# 1) Rango: agachado se le ve desde más cerca.
	var rango := rango_vision
	if jugador.get("agachado"):
		rango *= factor_agachado
	if distancia > rango:
		return false

	# 2) Cono de visión: ángulo entre hacia dónde mira y hacia el jugador.
	#    Muy cerca no importa el ángulo (lo nota aunque esté a su espalda).
	if distancia > rango_cercania:
		var frente := -global_basis.z
		frente.y = 0.0
		var angulo := rad_to_deg(frente.normalized().angle_to(hacia.normalized()))
		if angulo > angulo_vision * 0.5:
			return false

	# 3) Línea de visión: muros y pilares tapan al jugador.
	if not hay_linea_hasta_jugador(ojo):
		return false

	ultima_posicion_vista = jugador.global_position
	return true


## Un rayo desde `desde` hasta el pecho del jugador que solo choca con el mundo
## (muros y pilares): si no choca con nada, no hay nada en medio.
func hay_linea_hasta_jugador(desde: Vector3) -> bool:
	if jugador == null:
		return false
	var objetivo := pecho_jugador()
	var consulta := PhysicsRayQueryParameters3D.create(desde, objetivo, MASCARA_OBSTACULOS, [get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()


func pecho_jugador() -> Vector3:
	return jugador.global_position + Vector3.UP * 0.3


## Distancia horizontal al jugador (para decidir si detenerse junto a él).
func distancia_al_jugador() -> float:
	if jugador == null:
		return INF
	var diferencia := jugador.global_position - global_position
	diferencia.y = 0.0
	return diferencia.length()


## Muestra u oculta el "!" sobre la cabeza, con un pequeño salto al aparecer.
func mostrar_exclamacion(visible_ahora: bool) -> void:
	exclamacion.visible = visible_ahora
	if visible_ahora:
		exclamacion.scale = Vector3.ONE * 0.2
		create_tween().tween_property(exclamacion, "scale", Vector3.ONE, 0.18) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## ¿El jugador está al alcance del golpe y delante de él? (lo usa Atacar)
func jugador_en_alcance() -> bool:
	if jugador == null or distancia_al_jugador() > alcance_ataque:
		return false
	var hacia := jugador.global_position - global_position
	hacia.y = 0.0
	if hacia.length() < 0.3:
		return true
	var frente := -global_basis.z
	frente.y = 0.0
	return rad_to_deg(frente.normalized().angle_to(hacia.normalized())) <= 60.0


# --- Combate -------------------------------------------------------------------

## Lo llama la espada del jugador. Resta salud, retrocede, destella en blanco y,
## si estaba distraído (patrullando o buscando), se gira a perseguir al agresor.
## Devuelve false si el golpe no cuenta (muerto o todavía invulnerable).
func recibir_golpe(dano: float, desde: Vector3) -> bool:
	if salud.agotada_ya or invulnerable_restante > 0.0:
		return false
	invulnerable_restante = invulnerabilidad
	salud.danar(dano, "espada")
	golpeado.emit(dano)
	var lejos := global_position - desde
	lejos.y = 0.0
	if lejos.length() > 0.01:
		empuje = lejos.normalized() * EMPUJE_RECIBIDO
	_destellar()
	sonar(SONIDO_GOLPEADO, -2.0)
	if salud.agotada_ya:
		return true # el golpe de gracia: ya pasó a Muerto
	if jugador:
		ultima_posicion_vista = jugador.global_position
	if maquina.nombre_actual() in ["Patrullar", "Buscar", "Alerta"]:
		maquina.cambiar_a("Perseguir")
	return true


## Reproduce un sonido desde el guardián, con una leve variación de tono para que
## varios guardianes (o el mismo sonido repetido) no suenen idénticos.
func sonar(sonido: AudioStream, volumen_db := 0.0, variacion := 0.08) -> AudioStreamPlayer3D:
	return SonidoSuelto.reproducir_3d(self, sonido, volumen_db, randf_range(1.0 - variacion, 1.0 + variacion))


## Sale del suelo: el cuerpo sube desde abajo mientras el guardián ya está en
## ALERTA (con el "!"), así se ve venir antes de que pueda atacar.
func emerger(duracion := 0.7) -> void:
	visual.position.y = -2.4
	create_tween().tween_property(visual, "position:y", 0.0, duracion) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Inclina los dos brazos hacia adelante, girando desde el hombro.
## 0° = colgando; 90° = apuntando al frente; 165° = sobre la cabeza.
func pose_brazos(grados: float) -> void:
	var giro := Basis(Vector3.RIGHT, deg_to_rad(grados))
	var centro := giro * Vector3(0.0, -LARGO_BRAZO * 0.5, 0.0)
	brazo_der.transform = Transform3D(giro, HOMBRO + centro)
	brazo_izq.transform = Transform3D(giro, Vector3(-HOMBRO.x, HOMBRO.y, HOMBRO.z) + centro)


func _destellar() -> void:
	for pieza in visual.find_children("*", "MeshInstance3D"):
		pieza.material_overlay = material_destello
	if tween_destello:
		tween_destello.kill()
	tween_destello = create_tween()
	tween_destello.tween_interval(0.12)
	tween_destello.tween_callback(func():
		for pieza in visual.find_children("*", "MeshInstance3D"):
			pieza.material_overlay = null)


## El color de los ojos muestra el estado de un vistazo.
func fijar_ojos(color: Color, energia := 2.5) -> void:
	var material := ojos.get_surface_override_material(0) as StandardMaterial3D
	material.albedo_color = color
	material.emission = color
	material.emission_energy_multiplier = energia


func _mover(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	# El empuje se suma solo durante el movimiento: la velocidad propia que
	# fijó el estado no cambia, y el empuje se va apagando.
	var propia := velocity
	velocity += empuje
	move_and_slide()
	velocity = Vector3(propia.x, velocity.y, propia.z)
	empuje = empuje.move_toward(Vector3.ZERO, 20.0 * delta)


func _on_estado_cambiado(_anterior: String, nuevo: String) -> void:
	etiqueta_estado.text = nuevo
