extends SceneTree

# Pruebas del guardián de la cueva (LAB 5): máquina de estados con OnEnter/OnExit,
# navegación sobre la malla horneada, patrulla autónoma rodeando los pilares,
# percepción (rango, cono, línea de visión, sigilo), el ciclo
# Patrullar -> Alerta -> Perseguir -> Atacar -> Buscar -> Patrullar y el combate
# en los dos sentidos (golpe con aviso del guardián y espada del jugador).

const CUEVA := "res://niveles/cueva/cueva.tscn"
const PILARES := [Vector2(-5.5, 8), Vector2(5.5, 8), Vector2(-5.5, -6), Vector2(5.5, -6)]
const RADIO_PILAR := 0.85

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func comprobar(condicion: bool, mensaje: String) -> void:
	comprobaciones += 1
	if not condicion:
		fallos += 1
		push_error("PRUEBA GUARDIÁN: " + mensaje)


func pasos(cantidad: int) -> void:
	for i in range(cantidad):
		await physics_frame
		await process_frame


func _ejecutar() -> void:
	set_meta("volcan_inicio_directo", true)
	var cueva: Node = (load(CUEVA) as PackedScene).instantiate()
	root.add_child(cueva)
	current_scene = cueva
	await pasos(3)

	# La malla de navegación está horneada y guardada en la escena.
	var region := cueva.get_node("NavigationRegion3D") as NavigationRegion3D
	comprobar(region.navigation_mesh.get_polygon_count() > 0, "La cueva tiene la malla de navegación horneada")

	var guardianes := get_nodes_in_group("guardianes")
	comprobar(guardianes.size() == 2, "La cueva tiene dos guardianes (%d)" % guardianes.size())
	for g in guardianes:
		comprobar(g.maquina.nombre_actual() == "Patrullar", g.name + " empieza patrullando")
		comprobar(g.puntos_ruta.size() == 4, g.name + " tiene su ruta de 4 puntos")
		comprobar(g.salud.actual == g.salud.maximo, g.name + " tiene su propio componente Salud")

	# Ciclo OnEnter/OnExit: al cambiar de estado se sale del anterior y se entra al nuevo.
	var guardian = guardianes[0]
	var patrullar = guardian.maquina.get_node("Patrullar")
	var quieto := EstadoIA.new()
	quieto.name = "Quieto"
	guardian.maquina.add_child(quieto)
	quieto.agente = guardian
	quieto.maquina = guardian.maquina
	var transiciones: Array[String] = []
	guardian.maquina.estado_cambiado.connect(func(de: String, a: String): transiciones.append(de + ">" + a))
	comprobar(patrullar.activo, "Patrullar está activo (entró con OnEnter)")
	guardian.maquina.cambiar_a("Quieto")
	comprobar(not patrullar.activo and guardian.maquina.actual == quieto, "Cambiar de estado ejecuta OnExit de Patrullar")
	guardian.maquina.cambiar_a("Patrullar")
	comprobar(patrullar.activo, "Volver a Patrullar ejecuta su OnEnter")
	comprobar(transiciones == ["Patrullar>Quieto", "Quieto>Patrullar"], "La máquina avisa cada transición (%s)" % str(transiciones))
	guardian.maquina.cambiar_a("NoExiste")
	comprobar(guardian.maquina.nombre_actual() == "Patrullar", "Un estado inexistente no rompe la máquina")
	quieto.queue_free()
	await pasos(2)

	# Durante la prueba de patrulla nadie debe ver al jugador (aparece cerca de la ruta 1).
	for g in guardianes:
		g.rango_vision = 0.0
		g.rango_cercania = 0.0

	# Patrulla autónoma: en 30 s cada guardián recorre su ruta completa sin que el
	# jugador haga nada, rodeando los pilares (nunca los atraviesa ni sale de la sala).
	var llegadas := {}
	var choca_pilar := {}
	var fuera := {}
	for g in guardianes:
		llegadas[g] = 0
		choca_pilar[g] = false
		fuera[g] = false
		g.maquina.get_node("Patrullar").punto_alcanzado.connect(func(_i): llegadas[g] += 1)
	var inicio := {}
	for g in guardianes:
		inicio[g] = g.global_position
	for i in range(30 * Engine.physics_ticks_per_second):
		await physics_frame
		for g in guardianes:
			var p := Vector2(g.global_position.x, g.global_position.z)
			for pilar in PILARES:
				if p.distance_to(pilar) < RADIO_PILAR + 0.3:
					choca_pilar[g] = true
			if absf(p.x) > 12.0 or absf(p.y) > 22.0 or g.global_position.y < -1.0:
				fuera[g] = true
	for g in guardianes:
		var patrulla = g.maquina.get_node("Patrullar")
		comprobar(g.global_position.distance_to(inicio[g]) > 0.5 or llegadas[g] > 0, g.name + " se mueve solo")
		comprobar(llegadas[g] >= 4, g.name + " recorre su ruta completa en 30 s (%d puntos alcanzados)" % llegadas[g])
		comprobar(not choca_pilar[g], g.name + " rodea los pilares en vez de atravesarlos")
		comprobar(not fuera[g], g.name + " no sale de la sala ni cae")
		comprobar(patrulla.activo and g.maquina.nombre_actual() == "Patrullar", g.name + " sigue patrullando sin el jugador cerca")

	# Un camino real alrededor de un pilar: la ruta directa del Punto1 al Punto2 lo
	# cruza, así que el camino calculado tiene esquinas (no es una línea recta).
	var camino := NavigationServer3D.map_get_path(region.get_navigation_map(), Vector3(-5.5, 0, 11), Vector3(-5.5, 0, 1), true)
	comprobar(camino.size() > 2, "El camino de navegación rodea el pilar (%d puntos)" % camino.size())

	for g in guardianes:
		g.rango_vision = 10.0
		g.rango_cercania = 2.5
	await _probar_percepcion(cueva, guardianes)
	await _probar_persecucion(cueva, guardianes)

	print("PRUEBA GUARDIÁN: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	paused = false
	quit(1 if fallos else 0)


func _colocar(guardian: Node3D, posicion: Vector3, angulo := 0.0) -> void:
	guardian.global_position = posicion
	guardian.rotation.y = angulo # 0 = mira hacia -z
	guardian.velocity = Vector3.ZERO


func _ve(guardian, jugador: CharacterBody3D, posicion: Vector3, agachado := false) -> bool:
	jugador.global_position = posicion
	jugador.agachado = agachado
	return guardian.puede_ver_jugador()


# Percepción pura: se congelan guardianes y jugador y se consulta puede_ver_jugador().
func _probar_percepcion(cueva: Node, guardianes: Array) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	var g = guardianes[0]
	for otro in guardianes:
		otro.set_physics_process(false)
	jugador.set_physics_process(false)
	_colocar(g, Vector3(0, 0, 0))
	comprobar(_ve(g, jugador, Vector3(0, 1, -6)), "Ve al jugador de frente a 6 m")
	comprobar(not _ve(g, jugador, Vector3(0, 1, -12)), "No lo ve fuera del rango (12 m > 10 m)")
	comprobar(not _ve(g, jugador, Vector3(6, 1, 0)), "No lo ve fuera del cono de visión (a 90° del frente)")
	comprobar(_ve(g, jugador, Vector3(2.5, 1, -5)), "Lo ve dentro del cono (a 27° del frente)")
	comprobar(_ve(g, jugador, Vector3(0, 1, 2)), "Lo nota muy cerca aunque esté a su espalda")
	comprobar(not _ve(g, jugador, Vector3(0, 1, 5)), "No lo ve a su espalda si está lejos")
	comprobar(not _ve(g, jugador, Vector3(0, 1, -7), true), "Agachado a 7 m pasa desapercibido (sigilo)")
	comprobar(_ve(g, jugador, Vector3(0, 1, -7), false), "De pie a 7 m sí lo ve")
	# Línea de visión: el Pilar3 (x -5.5, z -6) queda entre ambos.
	_colocar(g, Vector3(-5.5, 0, -1))
	comprobar(not _ve(g, jugador, Vector3(-5.5, 1, -10)), "Un pilar en medio tapa la vista (raycast)")
	_colocar(g, Vector3(-3.5, 0, -1))
	comprobar(_ve(g, jugador, Vector3(-3.5, 1, -10)), "Sin el pilar en medio, a la misma distancia, sí lo ve")
	comprobar(g.ultima_posicion_vista.distance_to(Vector3(-3.5, 1, -10)) < 0.01, "Recuerda dónde lo vio por última vez")
	jugador.salud.agotada_ya = true
	comprobar(not _ve(g, jugador, Vector3(-3.5, 1, -6)), "Si el jugador ya perdió, deja de verlo")
	jugador.salud.agotada_ya = false
	jugador.agachado = false
	jugador.set_physics_process(true)
	for otro in guardianes:
		otro.set_physics_process(true)


# Ciclo completo con física: detecta, avisa, persigue, lo pierde, busca y vuelve.
func _probar_persecucion(cueva: Node, guardianes: Array) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	var g = guardianes[0]
	# El otro guardián se aparta para no interferir.
	guardianes[1].process_mode = Node.PROCESS_MODE_DISABLED
	g.maquina.cambiar_a("Patrullar")
	_colocar(g, Vector3(0, 0, 0))
	jugador.global_position = Vector3(0, 1, -7)
	jugador.velocity = Vector3.ZERO
	var transiciones: Array[String] = []
	g.maquina.estado_cambiado.connect(func(_de: String, a: String): transiciones.append(a))
	var detectado := [0]
	g.jugador_detectado.connect(func(_g): detectado[0] += 1)

	await physics_frame
	await physics_frame
	comprobar(g.maquina.nombre_actual() == "Alerta", "Al verlo pasa de Patrullar a Alerta (%s)" % g.maquina.nombre_actual())
	comprobar(g.exclamacion.visible, "En alerta muestra el \"!\" sobre la cabeza")
	comprobar(detectado[0] == 1, "Emite jugador_detectado una vez")
	var material := g.ojos.get_surface_override_material(0) as StandardMaterial3D
	comprobar(material.emission.is_equal_approx(g.COLOR_OJOS_ALERTA), "En alerta los ojos se ponen amarillos")
	var desplazamiento_alerta := 0.0
	var inicio: Vector3 = g.global_position
	for i in range(int(0.5 * Engine.physics_ticks_per_second)):
		await physics_frame
		desplazamiento_alerta = maxf(desplazamiento_alerta, g.global_position.distance_to(inicio))
	comprobar(g.maquina.nombre_actual() == "Alerta" and desplazamiento_alerta < 0.2, "Durante la alerta se queda quieto dándole tiempo al jugador")
	for i in range(int(0.4 * Engine.physics_ticks_per_second)):
		await physics_frame
	comprobar(g.maquina.nombre_actual() == "Perseguir", "Pasada la alerta lo persigue (%s)" % g.maquina.nombre_actual())
	comprobar(not g.exclamacion.visible, "Al salir de Alerta se oculta el \"!\" (OnExit)")
	comprobar(material.emission.is_equal_approx(g.COLOR_OJOS_PERSECUCION), "Persiguiendo los ojos se ponen rojos")

	var rapidez_maxima := 0.0
	var minima := INF
	for i in range(3 * Engine.physics_ticks_per_second):
		await physics_frame
		rapidez_maxima = maxf(rapidez_maxima, Vector2(g.velocity.x, g.velocity.z).length())
		minima = minf(minima, g.distancia_al_jugador())
	comprobar(minima <= g.distancia_ataque + 0.05, "Alcanza al jugador quieto (llega a %.2f m)" % minima)
	comprobar(minima > 0.8, "No se mete dentro del jugador (%.2f m)" % minima)
	comprobar(transiciones.has("Atacar"), "Al alcanzarlo pasa a Atacar")
	comprobar(jugador.salud.actual < jugador.salud.maximo, "El ataque le quita vida al jugador (%.0f)" % jugador.salud.actual)
	comprobar(rapidez_maxima <= g.velocidad_persecucion + 0.05 and rapidez_maxima < jugador.SPEED,
			"Es más lento que el jugador: se le puede escapar (%.2f m/s)" % rapidez_maxima)

	# El jugador "escapa": desaparece de su vista (lejos, cerca de la entrada).
	var vista: Vector3 = g.ultima_posicion_vista
	jugador.global_position = Vector3(0, 1, 20)
	jugador.velocity = Vector3.ZERO
	var llego_a_buscar := false
	var t := 0
	while g.maquina.nombre_actual() != "Patrullar" and t < 12 * Engine.physics_ticks_per_second:
		await physics_frame
		t += 1
		if g.maquina.nombre_actual() == "Buscar" and Vector2(g.global_position.x - vista.x, g.global_position.z - vista.z).length() < 1.5:
			llego_a_buscar = true
	var segundos := float(t) / Engine.physics_ticks_per_second
	comprobar(transiciones.has("Buscar"), "Al perderlo de vista pasa a Buscar")
	comprobar(llego_a_buscar, "Busca en el último lugar donde lo vio")
	comprobar(g.maquina.nombre_actual() == "Patrullar", "Si no lo encuentra vuelve a patrullar (%.1f s)" % segundos)
	comprobar(segundos > g.memoria + g.tiempo_busqueda - 0.2, "No se rinde de inmediato: recuerda y busca antes de volver (%.1f s)" % segundos)
	comprobar(transiciones.slice(0, 3) == ["Alerta", "Perseguir", "Atacar"] and transiciones.slice(-2) == ["Buscar", "Patrullar"],
			"Ciclo completo de estados: %s" % str(transiciones))
	jugador.salud.llenar()
	await _probar_ataque_guardian(cueva, g)
	await _probar_espada(cueva, g)
	await _probar_combate_base(cueva, guardianes)
	await _probar_muerte(cueva, guardianes)
	await _probar_derrota(cueva, g)


func _segundos(s: float) -> void:
	for i in range(int(s * Engine.physics_ticks_per_second)):
		await physics_frame


# Ataque del guardián: aviso visible, daño solo en el golpe y se puede esquivar.
func _probar_ataque_guardian(cueva: Node, g) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	var atacar = g.maquina.get_node("Atacar")
	var golpes: Array[bool] = []
	atacar.golpe_lanzado.connect(func(acerto: bool): golpes.append(acerto))
	jugador.set_physics_process(false) # quieto: solo importa dónde está
	_colocar(g, Vector3(0, 0, 0))
	jugador.global_position = Vector3(0, 1, -1.3)
	g.maquina.cambiar_a("Buscar")
	g.maquina.cambiar_a("Atacar")
	var vida: float = jugador.salud.actual
	await _segundos(g.tiempo_anticipacion * 0.8)
	comprobar(g.brazo_der.rotation_degrees.x > 90.0, "Antes de golpear levanta los brazos (aviso: %.0f°)" % g.brazo_der.rotation_degrees.x)
	comprobar(jugador.salud.actual == vida and golpes.is_empty(), "Durante el aviso todavía no hace daño")
	await _segundos(g.tiempo_anticipacion * 0.4)
	comprobar(golpes == [true], "El golpe alcanza al jugador que no se movió")
	comprobar(is_equal_approx(jugador.salud.actual, vida - g.dano_ataque), "El golpe quita %.0f de vida (%.0f -> %.0f)" % [g.dano_ataque, vida, jugador.salud.actual])
	# Casi al final de la recuperación (después vuelve a atacar si sigue cerca).
	await _segundos(0.14 + g.tiempo_recuperacion * 0.85)
	comprobar(g.maquina.get_node("Atacar").fase == 2 and g.brazo_der.rotation_degrees.x < 20.0,
			"Tras el golpe queda expuesto bajando los brazos (%.0f°)" % g.brazo_der.rotation_degrees.x)

	# Esquivar: alejarse durante el aviso hace que el golpe falle.
	golpes.clear()
	jugador.global_position = Vector3(0, 1, -1.3)
	g.maquina.cambiar_a("Buscar")
	g.maquina.cambiar_a("Atacar")
	vida = jugador.salud.actual
	await _segundos(g.tiempo_anticipacion * 0.5)
	jugador.global_position = Vector3(0, 1, -4)
	await _segundos(g.tiempo_anticipacion * 0.7)
	comprobar(golpes == [false], "Si el jugador se aleja durante el aviso, el golpe falla")
	comprobar(jugador.salud.actual == vida, "Esquivar no cuesta vida")
	jugador.set_physics_process(true)
	jugador.salud.llenar()


# Espada del jugador: daña solo a lo que tiene delante y al alcance.
func _probar_espada(cueva: Node, g) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	g.set_physics_process(false) # el guardián se queda quieto para medir
	g.maquina.cambiar_a("Patrullar")
	jugador.global_position = Vector3(0, 1, 0)
	jugador.rotation.y = 0.0 # mira hacia -z
	jugador.velocity = Vector3.ZERO
	var conectados: Array = []
	var destello := [false]
	jugador.golpe_conectado.connect(func(o):
		conectados.append(o)
		destello[0] = g.get_node("Visual/Torso").material_overlay != null)
	var vida: float = g.salud.actual

	_colocar(g, Vector3(0, 0, -1.5), PI)
	comprobar(jugador.atacar(), "El jugador puede atacar con la espada equipada")
	await _segundos(0.35)
	comprobar(conectados == [g], "La espada alcanza al guardián que tiene delante")
	comprobar(is_equal_approx(g.salud.actual, vida - jugador.DANO_ESPADA), "El espadazo le quita %.0f de vida (%.0f -> %.0f)" % [jugador.DANO_ESPADA, vida, g.salud.actual])
	comprobar(destello[0], "Al recibir el golpe el guardián destella")
	comprobar(g.empuje.z < -1.0, "El golpe lo empuja hacia atrás (lejos del jugador)")
	comprobar(g.maquina.nombre_actual() == "Perseguir", "Si lo golpean patrullando, se gira a perseguir al agresor")
	comprobar(g.get_node("Visual/Torso").material_overlay == null, "El destello dura solo un instante")

	vida = g.salud.actual
	_colocar(g, Vector3(0, 0, 1.5))
	jugador.atacar()
	await _segundos(0.35)
	comprobar(g.salud.actual == vida, "La espada no alcanza al guardián que está a la espalda")
	_colocar(g, Vector3(0, 0, -4))
	jugador.atacar()
	await _segundos(0.35)
	comprobar(g.salud.actual == vida, "La espada no alcanza al guardián que está lejos")

	# El empuje lo mueve de verdad al recibir el golpe.
	_colocar(g, Vector3(0, 0, -1.5), PI)
	g.invulnerable_restante = 0.0 # con la física detenida el contador no avanzó
	g.set_physics_process(true)
	jugador.atacar()
	await _segundos(0.35)
	comprobar(g.global_position.z < -1.6, "Retrocede al recibir el espadazo (z = %.2f)" % g.global_position.z)
	comprobar(g.salud.actual < vida, "Los espadazos se acumulan en su Salud (%.0f/%.0f)" % [g.salud.actual, g.salud.maximo])


# Si el guardián deja al jugador sin vida, la cueva muestra la derrota con su causa.
func _probar_derrota(cueva: Node, g) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	jugador.set_physics_process(false)
	jugador.salud.danar(jugador.salud.actual - 10.0)
	_colocar(g, Vector3(0, 0, 0))
	jugador.global_position = Vector3(0, 1, -1.3)
	g.maquina.cambiar_a("Buscar")
	g.maquina.cambiar_a("Atacar")
	await _segundos(g.tiempo_anticipacion + 0.3)
	comprobar(jugador.salud.agotada_ya, "El golpe del guardián puede derrotar al jugador")
	comprobar(cueva.interfaz.titulo.text == "Un guardián te derrotó", "La derrota dice quién lo venció (%s)" % cueva.interfaz.titulo.text)
	comprobar(not g.puede_ver_jugador(), "Con el jugador derrotado, el guardián deja de verlo")


# Muerte: sin salud pasa a Muerto, se desmorona, deja de estorbar y avisa al nivel.
func _probar_muerte(cueva: Node, guardianes: Array) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	var g = guardianes[1] # el que no se ha tocado
	g.process_mode = Node.PROCESS_MODE_INHERIT
	g.set_physics_process(true)
	var avisos := [0]
	g.derrotado.connect(func(_x): avisos[0] += 1)
	_colocar(g, Vector3(0, 0, -1.5), PI)
	jugador.global_position = Vector3(0, 1, 0)
	jugador.rotation.y = 0.0
	g.salud.llenar()
	g.invulnerable_restante = 0.0
	g.salud.danar(g.salud.maximo - jugador.DANO_ESPADA) # a un espadazo de caer
	g.maquina.cambiar_a("Patrullar")
	await _segundos(0.3) # que termine cualquier tajo anterior
	jugador.atacar()
	await _segundos(0.35)
	comprobar(g.salud.agotada_ya and g.maquina.nombre_actual() == "Muerto", "El último espadazo lo deja en Muerto (%s)" % g.maquina.nombre_actual())
	comprobar(avisos[0] == 1, "Avisa al nivel con la señal derrotado")
	comprobar(cueva.derrotados >= 1 and cueva.interfaz.contador_guardianes.text.contains("%d / 2" % cueva.derrotados), "La cueva suma el derrotado al contador del HUD")
	comprobar(not g.is_in_group("enemigos") and g.collision_layer == 0, "Ya no es blanco ni obstáculo")
	var material := g.ojos.get_surface_override_material(0) as StandardMaterial3D
	comprobar(material.emission_energy_multiplier == 0.0, "Sus ojos se apagan")
	var posicion: Vector3 = g.global_position
	await _segundos(0.6)
	comprobar(g.get_node("Visual/Cabeza").position.y < 0.5, "Se desmorona: la cabeza cae al suelo")
	jugador.atacar()
	await _segundos(0.35)
	comprobar(avisos[0] == 1 and g.maquina.nombre_actual() == "Muerto", "Golpearlo muerto no hace nada (sin transiciones de salida)")
	g.maquina.cambiar_a("Muerto")
	await _segundos(3.5)
	comprobar(not g.visual.visible, "Los restos se hunden y desaparecen")
	comprobar(g.global_position.distance_to(posicion) < 0.05, "Muerto no se mueve")


# Combate base: invulnerabilidad tras cada golpe, un solo objetivo por tajo,
# hitstop, rodada con invulnerabilidad y separación entre guardianes.
func _probar_combate_base(cueva: Node, guardianes: Array) -> void:
	var jugador := cueva.get_node("Jugador") as CharacterBody3D
	var a = guardianes[0]
	var b = guardianes[1]
	for g in guardianes:
		g.process_mode = Node.PROCESS_MODE_INHERIT
		g.set_physics_process(true)
		g.salud.llenar()
		g.invulnerable_restante = 0.0
		_quieto(g)
	jugador.salud.llenar()
	jugador.global_position = Vector3(0, 1, 0)
	jugador.rotation.y = 0.0
	jugador.velocity = Vector3.ZERO
	_colocar(b, Vector3(8, 0, 8))

	# 1) Spam: dos tajos seguidos, solo el primero hace daño.
	_colocar(a, Vector3(0, 0, -1.5), PI)
	var escala := [1.0]
	var conexion := func(_o): escala[0] = Engine.time_scale
	jugador.golpe_conectado.connect(conexion)
	var vida: float = a.salud.actual
	jugador.atacar()
	await _segundos(0.3)
	comprobar(escala[0] < 0.5, "Al acertar el juego se congela un instante (hitstop, escala %.2f)" % escala[0])
	await _segundos(0.1)
	comprobar(is_equal_approx(Engine.time_scale, 1.0), "Tras el hitstop el tiempo vuelve a la normalidad")
	jugador.atacar()
	await _segundos(0.3)
	comprobar(is_equal_approx(a.salud.actual, vida - jugador.DANO_ESPADA), "Spam: el segundo tajo seguido no hace daño (invulnerable)")
	await _segundos(0.3)
	jugador.atacar()
	await _segundos(0.3)
	comprobar(is_equal_approx(a.salud.actual, vida - 2 * jugador.DANO_ESPADA), "Pasada la invulnerabilidad, el golpe vuelve a contar")
	jugador.golpe_conectado.disconnect(conexion)

	# 2) Un solo objetivo: con dos delante, solo recibe el más centrado.
	await _segundos(0.6)
	_colocar(a, Vector3(0.9, 0, -1.4), PI)
	_colocar(b, Vector3(0, 0, -1.6), PI)
	var vida_a: float = a.salud.actual
	var vida_b: float = b.salud.actual
	jugador.atacar()
	await _segundos(0.3)
	comprobar(b.salud.actual < vida_b and a.salud.actual == vida_a, "La espada golpea a un solo enemigo: el más centrado")
	_quieto(a)
	_quieto(b)

	# 3) Rodada: avanza rápido, es invulnerable al principio y tiene espera.
	_colocar(a, Vector3(8, 0, 8))
	_colocar(b, Vector3(-8, 0, 8))
	await _segundos(0.4)
	jugador.global_position = Vector3(0, 1, 6)
	jugador.velocity = Vector3.ZERO
	await _segundos(0.2)
	jugador.atacar()
	var inicio := jugador.global_position
	Input.action_press("rodar")
	await physics_frame
	await physics_frame
	Input.action_release("rodar")
	comprobar(jugador.rodando and jugador.invulnerable, "Al rodar es invulnerable al principio")
	comprobar(not jugador.atacando, "Rodar cancela el tajo (siempre se puede escapar)")
	await _segundos(0.45)
	var recorrido: float = Vector2(jugador.global_position.x - inicio.x, jugador.global_position.z - inicio.z).length()
	comprobar(not jugador.rodando and recorrido > 2.5, "La rodada lo desplaza rápido (%.2f m)" % recorrido)
	comprobar(jugador.global_position.z < inicio.z, "Sin dirección, rueda hacia delante")
	comprobar(jugador.visual.rotation.is_zero_approx(), "Al terminar, el modelo vuelve a su postura")
	Input.action_press("rodar")
	await physics_frame
	await physics_frame
	Input.action_release("rodar")
	comprobar(not jugador.rodando, "No se pueden encadenar rodadas (hay espera)")
	await _segundos(0.5)
	Input.action_press("rodar")
	await physics_frame
	await physics_frame
	Input.action_release("rodar")
	comprobar(jugador.rodando, "Pasada la espera puede volver a rodar")
	await _segundos(0.5)

	# 4) El golpe del guardián no daña durante la invulnerabilidad de la rodada.
	jugador.set_physics_process(false)
	_colocar(a, Vector3(0, 0, 0))
	jugador.global_position = Vector3(0, 1, -1.3)
	a.maquina.cambiar_a("Buscar")
	a.maquina.cambiar_a("Atacar")
	vida = jugador.salud.actual
	await _segundos(a.tiempo_anticipacion - 0.1)
	jugador.rodando = true
	jugador.tiempo_rodada = 0.0
	await _segundos(0.15)
	comprobar(jugador.salud.actual == vida, "Rodar en el momento justo atraviesa el golpe sin daño")
	jugador.rodando = false
	jugador.set_physics_process(true)

	# 5) Separación: dos guardianes en el mismo lugar se reparten al perseguir.
	a.maquina.cambiar_a("Patrullar")
	_colocar(a, Vector3(0, 0, -6))
	_colocar(b, Vector3(0.05, 0, -6.05))
	jugador.global_position = Vector3(0, 1, 3)
	jugador.velocity = Vector3.ZERO
	a.maquina.cambiar_a("Perseguir")
	b.maquina.cambiar_a("Perseguir")
	a.ultima_posicion_vista = jugador.global_position
	b.ultima_posicion_vista = jugador.global_position
	await _segundos(1.0)
	var entre: float = Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
	comprobar(entre > 1.3, "Los guardianes se separan al perseguir (%.2f m entre ellos)" % entre)
	_quieto(a)
	_quieto(b)
	_colocar(a, Vector3(-8, 0, -15))
	_colocar(b, Vector3(8, 0, -15))
	a.maquina.cambiar_a("Patrullar")
	b.maquina.cambiar_a("Patrullar")
	jugador.salud.llenar()


# Estado de prueba que no hace nada: el guardián queda quieto pero su física
# sigue corriendo (los contadores, como la invulnerabilidad, avanzan).
func _quieto(g) -> void:
	if not g.maquina.has_node("Quieto"):
		var quieto := EstadoIA.new()
		quieto.name = "Quieto"
		quieto.agente = g
		quieto.maquina = g.maquina
		g.maquina.add_child(quieto)
	g.velocity = Vector3.ZERO
	g.maquina.cambiar_a("Quieto")
