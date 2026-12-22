extends SceneTree

# Pruebas del guardián de la cueva (LAB 5): máquina de estados con OnEnter/OnExit,
# navegación sobre la malla horneada y patrulla autónoma rodeando los pilares.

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

	print("PRUEBA GUARDIÁN: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	paused = false
	quit(1 if fallos else 0)
