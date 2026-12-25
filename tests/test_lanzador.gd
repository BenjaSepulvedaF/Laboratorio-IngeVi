extends SceneTree

# Pruebas del lanzador (LAB 5): enemigo a distancia que hereda de Guardian y
# reutiliza su máquina de estados cambiando solo dos estados. Se mantiene a
# distancia, busca línea de tiro, avisa antes de lanzar, la roca daña al jugador
# y se esquiva rodando, y un espadazo durante la carga lo interrumpe.

const CUEVA := "res://niveles/cueva/cueva.tscn"
const LANZADOR := "res://enemigos/lanzador/lanzador.tscn"

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func comprobar(condicion: bool, mensaje: String) -> void:
	comprobaciones += 1
	if not condicion:
		fallos += 1
		push_error("PRUEBA LANZADOR: " + mensaje)


func pasos(cantidad: int) -> void:
	for i in range(cantidad):
		await physics_frame
		await process_frame


func _segundos(s: float) -> void:
	for i in range(int(s * Engine.physics_ticks_per_second)):
		await physics_frame


# Espera hasta que se cumpla la condición (o se acabe el tiempo). Devuelve los segundos.
func _esperar(condicion: Callable, maximo: float) -> float:
	var t := 0.0
	var paso := 1.0 / Engine.physics_ticks_per_second
	while t < maximo and not condicion.call():
		await physics_frame
		t += paso
	return t


func _colocar(nodo: Node3D, posicion: Vector3) -> void:
	nodo.global_position = posicion
	if nodo is CharacterBody3D:
		nodo.velocity = Vector3.ZERO


func _ejecutar() -> void:
	set_meta("volcan_inicio_directo", true)
	var cueva: Node = (load(CUEVA) as PackedScene).instantiate()
	root.add_child(cueva)
	current_scene = cueva
	await pasos(3)
	# Sin los guardianes del sigilo (queue_free no avisa derrotado: no empiezan oleadas).
	for g in get_nodes_in_group("guardianes"):
		g.queue_free()
	var jugador = cueva.jugador
	jugador.set_physics_process(false) # quieto: solo importa dónde está

	var l: Lanzador = (load(LANZADOR) as PackedScene).instantiate()
	l.siempre_alerta = true
	cueva.add_child(l)
	_colocar(l, Vector3(0, 0, -8))
	jugador.global_position = Vector3(0, 1, 0)
	await pasos(4)

	# 1. Herencia y reutilización de la FSM.
	comprobar(l is Guardian, "El lanzador es un Guardian (herencia)")
	comprobar(l.is_in_group("enemigos") and l.is_in_group("guardianes"), "Está en los grupos de enemigos: la espada lo daña y la separación lo considera")
	comprobar(l.salud.maximo == 50.0, "Tiene menos vida que el guardián (%.0f)" % l.salud.maximo)
	var perseguir = l.maquina.get_node("Perseguir")
	var atacar = l.maquina.get_node("Atacar")
	comprobar(perseguir.get_script().resource_path.ends_with("mantener_distancia.gd"), "Su estado Perseguir usa mantener_distancia.gd")
	comprobar(atacar.get_script().resource_path.ends_with("lanzar.gd"), "Su estado Atacar usa lanzar.gd")
	comprobar(l.maquina.get_node("Alerta").get_script() == load("res://enemigos/guardian/estados/alerta.gd"), "Reutiliza sin cambios la Alerta del guardián")
	comprobar(not l.roca_mano.visible, "No muestra la roca mientras no carga")
	comprobar(RocaMagma.MASCARA & 8 == 0, "La roca no choca con enemigos (sin fuego amigo)")

	# 2. Ve al jugador, se alerta y carga el lanzamiento con aviso.
	var rocas: Array[RocaMagma] = []
	atacar.proyectil_lanzado.connect(func(r: RocaMagma): rocas.append(r))
	var t_atacar := await _esperar(func(): return l.maquina.nombre_actual() == "Atacar", 3.0)
	comprobar(t_atacar < 3.0, "A 8 m y con línea de tiro pasa a lanzar (%.2f s)" % t_atacar)
	await pasos(2)
	comprobar(l.roca_mano.visible and rocas.is_empty(), "Al cargar muestra la roca sobre la cabeza y aún no la suelta")
	var t_carga := await _esperar(func(): return not rocas.is_empty(), 2.0)
	comprobar(t_carga >= l.tiempo_carga - 0.1, "La roca sale tras el aviso de carga (%.2f s)" % t_carga)
	comprobar(not l.roca_mano.visible, "Al soltarla deja de verse en las manos")

	# 3. La roca vuela hacia el jugador y le hace daño.
	var vida: float = jugador.salud.actual
	var golpes: Array[bool] = []
	if not rocas.is_empty():
		rocas[0].impacto.connect(func(j: bool): golpes.append(j))
	await _esperar(func(): return not golpes.is_empty(), 2.0)
	comprobar(golpes == [true], "La roca golpea al jugador (%s)" % str(golpes))
	comprobar(is_equal_approx(jugador.salud.actual, vida - l.dano_proyectil), "La roca quita %.0f de vida (%.0f -> %.0f)" % [l.dano_proyectil, vida, jugador.salud.actual])

	# 4. Espera entre lanzamientos.
	rocas.clear()
	await _segundos(1.0)
	comprobar(rocas.is_empty(), "No vuelve a lanzar antes de la espera")
	await _esperar(func(): return not rocas.is_empty(), 4.0)
	comprobar(not rocas.is_empty(), "Pasada la espera vuelve a lanzar")

	# 5. Rodando, la roca lo atraviesa sin daño y sigue hasta romperse en el muro.
	jugador.rodando = true
	jugador.tiempo_rodada = 0.0
	vida = jugador.salud.actual
	golpes.clear()
	if not rocas.is_empty():
		rocas[0].impacto.connect(func(j: bool): golpes.append(j))
	await _esperar(func(): return not golpes.is_empty(), 3.0)
	comprobar(is_equal_approx(jugador.salud.actual, vida), "Rodando, la roca no hace daño")
	comprobar(golpes == [false], "La roca sigue de largo y se rompe contra el mundo (%s)" % str(golpes))
	jugador.rodando = false
	await pasos(40)
	comprobar(get_nodes_in_group("proyectiles").is_empty(), "La roca rota se borra")

	# 6. Si el jugador se le acerca, retrocede (más lento que el jugador).
	l.espera_lanzamiento = 99.0
	l.maquina.cambiar_a("Perseguir")
	_colocar(l, Vector3(0, 0, -2))
	jugador.global_position = Vector3(0, 1, 0.5)
	await _segundos(0.3)
	comprobar(perseguir.modo == perseguir.Modo.RETROCEDER, "Con el jugador encima, retrocede")
	await _segundos(2.0)
	comprobar(l.distancia_al_jugador() > 4.5, "Se aleja hasta ganar distancia (%.1f m)" % l.distancia_al_jugador())
	await _segundos(1.0)
	comprobar(perseguir.modo == perseguir.Modo.ESPERAR, "A buena distancia se queda quieto")

	# 7. Tapado por un pilar no lanza: se mueve hasta tener línea de tiro.
	_colocar(l, Vector3(-5.5, 0, -11))
	jugador.global_position = Vector3(-5.5, 1, -1.5)
	l.espera_lanzamiento = 0.0
	await _segundos(0.1)
	comprobar(not l.linea_de_tiro(), "Con el pilar en medio no tiene línea de tiro")
	comprobar(l.maquina.nombre_actual() == "Perseguir" and perseguir.modo == perseguir.Modo.ACERCARSE, "Tapado, se mueve en vez de lanzar")
	var inicio: Vector3 = l.global_position
	rocas.clear()
	await _esperar(func(): return not rocas.is_empty(), 6.0)
	comprobar(not rocas.is_empty(), "Rodea el pilar y lanza al tener línea de tiro")
	comprobar(l.global_position.distance_to(inicio) > 0.8, "Se movió para conseguir el tiro")
	await pasos(60)

	# 8. Un espadazo durante la carga la interrumpe.
	await _esperar(func(): return l.maquina.nombre_actual() == "Perseguir", 2.0)
	_colocar(l, Vector3(0, 0, -7))
	jugador.global_position = Vector3(0, 1, 0)
	l.espera_lanzamiento = 0.0
	l.invulnerable_restante = 0.0
	rocas.clear()
	await _esperar(func(): return l.maquina.nombre_actual() == "Atacar", 2.0)
	await _segundos(0.3)
	comprobar(l.roca_mano.visible, "Está cargando")
	comprobar(l.recibir_golpe(15.0, jugador.global_position), "El espadazo cuenta")
	comprobar(l.maquina.nombre_actual() == "Perseguir" and not l.roca_mano.visible, "El golpe le corta la carga")
	comprobar(l.espera_lanzamiento > 1.0, "Tras la interrupción no puede volver a cargar de inmediato")
	await _segundos(1.0)
	comprobar(rocas.is_empty(), "La roca interrumpida nunca sale")

	# 9. Derrota del jugador por una roca.
	jugador.salud.danar(jugador.salud.actual - 5.0)
	l.espera_lanzamiento = 0.0
	await _esperar(func(): return cueva.estado == cueva.Estado.DERROTA, 5.0)
	comprobar(cueva.estado == cueva.Estado.DERROTA and cueva.interfaz.titulo.text.contains("roca de magma"), "Una roca puede derrotar al jugador (%s)" % cueva.interfaz.titulo.text)
	paused = false

	# 10. Muere como un guardián.
	var caidos: Array = []
	l.derrotado.connect(func(g): caidos.append(g))
	l.salud.vaciar("espada")
	await pasos(2)
	comprobar(l.maquina.nombre_actual() == "Muerto" and caidos == [l], "Sin salud pasa a Muerto y avisa derrotado")
	comprobar(not l.is_in_group("enemigos") and not l.roca_mano.visible, "Muerto ya no es blanco y no lleva roca")

	print("PRUEBA LANZADOR: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	quit(1 if fallos else 0)
