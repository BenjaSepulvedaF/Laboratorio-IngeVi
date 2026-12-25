extends SceneTree

var fallos := 0
var comprobaciones := 0


func _initialize() -> void:
	call_deferred("_ejecutar")


func comprobar(condicion: bool, mensaje: String) -> void:
	comprobaciones += 1
	if not condicion:
		fallos += 1
		push_error("PRUEBA CUEVA: " + mensaje)


func pasos(cantidad: int) -> void:
	for i in range(cantidad):
		await physics_frame
		await process_frame


func tecla(codigo: Key) -> void:
	var evento := InputEventKey.new()
	evento.keycode = codigo
	evento.pressed = true
	Input.parse_input_event(evento)
	await pasos(1)
	evento = InputEventKey.new()
	evento.keycode = codigo
	evento.pressed = false
	Input.parse_input_event(evento)
	await pasos(1)


func _cargar_escena(ruta: String) -> Node:
	paused = false
	if is_instance_valid(current_scene):
		current_scene.free()
	var escena: Node = (load(ruta) as PackedScene).instantiate()
	root.add_child(escena)
	current_scene = escena
	await pasos(3)
	return escena


func _matar_oleada(gestor) -> void:
	# Espera a que aparezcan todos y los derrota (la pelea en sí se prueba en test_guardian).
	for i in range(240):
		if gestor.vivos.size() >= gestor.total:
			break
		await pasos(1)
	for guardian in gestor.vivos.duplicate():
		guardian.salud.vaciar("espada")
	await pasos(2)


func _contar_lanzadores(gestor) -> int:
	return gestor.vivos.filter(func(g): return g is Lanzador).size()


func _primer_guardian(gestor):
	for g in gestor.vivos:
		if not g is Lanzador:
			return g
	return null


func _lanzadores_lejos(gestor, jugador) -> bool:
	var lejos_lanzador := INF
	var lejos_guardian := 0.0
	for g in gestor.vivos:
		var d: float = g.global_position.distance_to(jugador.global_position)
		if g is Lanzador:
			lejos_lanzador = minf(lejos_lanzador, d)
		else:
			lejos_guardian = maxf(lejos_guardian, d)
	return lejos_lanzador >= lejos_guardian - 1.5


func _probar_oleadas(cueva) -> void:
	var gestor = cueva.oleadas
	var interfaz = cueva.interfaz
	var jugador = cueva.jugador
	gestor.intervalo_aparicion = 0.05
	gestor.pausa_entre_oleadas = 0.3
	comprobar(cueva.fase == cueva.Fase.OLEADAS and cueva.sellado, "Al caer los guardianes del sigilo empiezan las oleadas (el sello sigue)")
	comprobar(not cueva.entrada.activa and interfaz.objetivo.text.contains("entrada se cerró"), "La entrada se cierra y el objetivo lo avisa")
	var desde: Vector3 = jugador.global_position
	var minima := INF
	for i in range(400):
		for guardian in gestor.vivos:
			minima = minf(minima, guardian.global_position.distance_to(desde))
		if gestor.vivos.size() >= 3:
			break
		await pasos(1)
	comprobar(minima > 6.0, "Los de oleada no aparecen encima del jugador (%.1f m)" % minima)
	await pasos(30)
	comprobar(is_equal_approx(cueva.cierre.position.y, cueva.ALTURA_CIERRE), "La losa sube y tapa el portal")
	comprobar(gestor.numero_actual() == 1 and gestor.vivos.size() == 3, "Oleada 1: aparecen 3 guardianes (%d)" % gestor.vivos.size())
	comprobar(interfaz.contador_guardianes.text.contains("Oleada 1 / 3") and interfaz.contador_guardianes.text.ends_with("0 / 3"), "El HUD muestra la oleada y los enemigos (%s)" % interfaz.contador_guardianes.text)
	var alerta := true
	for guardian in gestor.vivos:
		alerta = alerta and guardian.siempre_alerta
	comprobar(alerta, "Los de oleada tienen siempre_alerta")
	await pasos(30)
	var alertas := 0
	for guardian in gestor.vivos:
		if guardian.maquina.nombre_actual() != "Patrullar":
			alertas += 1
	comprobar(alertas == gestor.vivos.size(), "Todos lo detectan aunque esté lejos o tapado (%d de %d)" % [alertas, gestor.vivos.size()])
	jugador.salud.llenar()
	await _matar_oleada(gestor)
	comprobar(interfaz.contador_guardianes.text.ends_with("3 / 3"), "El HUD cuenta los caídos de la oleada (3 / 3)")
	comprobar(gestor.cristales.size() == 1 and interfaz.objetivo.text.contains("cristal"), "Superar la oleada deja un cristal de vida")
	# El cristal recupera la mitad de la vida.
	jugador.salud.danar(70, "guardian")
	jugador.global_position = gestor.cristales[0].global_position
	jugador.velocity = Vector3.ZERO
	await pasos(4)
	comprobar(is_equal_approx(jugador.salud.actual, 80) and gestor.cristales.is_empty(), "El cristal recupera media vida (%.0f)" % jugador.salud.actual)
	jugador.global_position = cueva.origen.global_position + Vector3(0, 1.0, 1.4)
	await pasos(60)
	comprobar(gestor.numero_actual() == 2 and gestor.vivos.size() == 4, "Oleada 2: 4 enemigos (%d)" % gestor.vivos.size())
	comprobar(_contar_lanzadores(gestor) == 2, "Oleada 2: 2 de ellos son lanzadores (%d)" % _contar_lanzadores(gestor))
	var cuerpo_a_cuerpo = _primer_guardian(gestor)
	comprobar(cuerpo_a_cuerpo != null and is_equal_approx(cuerpo_a_cuerpo.velocidad_persecucion, 4.4), "Oleada 2: los guardianes persiguen más rápido")
	comprobar(_lanzadores_lejos(gestor, jugador), "Los lanzadores aparecen en los lugares más lejanos")
	jugador.salud.llenar()
	await _matar_oleada(gestor)
	await pasos(60)
	comprobar(gestor.numero_actual() == 3 and gestor.vivos.size() == 5, "Oleada 3: 5 enemigos (%d)" % gestor.vivos.size())
	comprobar(_contar_lanzadores(gestor) == 2, "Oleada 3: 3 guardianes y 2 lanzadores")
	cuerpo_a_cuerpo = _primer_guardian(gestor)
	comprobar(cuerpo_a_cuerpo != null and is_equal_approx(cuerpo_a_cuerpo.salud.maximo, 90.0) and is_equal_approx(cuerpo_a_cuerpo.tiempo_anticipacion, 0.45), "Oleada 3: guardianes con más vida y menos aviso")
	var lanzador = gestor.vivos.filter(func(g): return g is Lanzador)
	comprobar(not lanzador.is_empty() and is_equal_approx(lanzador[0].salud.maximo, 50.0), "Los lanzadores conservan sus propios valores")
	comprobar(cueva.sellado and not cueva.entrada.activa, "Durante las oleadas el sello y el cierre siguen")
	jugador.salud.llenar()
	await _matar_oleada(gestor)
	comprobar(cueva.fase == cueva.Fase.LIBRE and cueva.entrada.activa, "Tras la oleada 3 la entrada se reabre")
	comprobar(gestor.cristales.size() == 2, "Cada oleada deja su cristal (quedan 2 sin recoger)")
	await pasos(300)
	comprobar(cueva.cierre.position.y < -2.0, "La losa vuelve a bajar")
	var restos := 0
	for guardian in get_nodes_in_group("guardianes"):
		if guardian.get_parent() == cueva and guardian.siempre_alerta:
			restos += 1
	comprobar(restos == 0, "Los guardianes caídos se borran al terminar de hundirse (%d)" % restos)


func _ejecutar() -> void:
	# 1. Verificar portales en el Spawn.
	var spawn := await _cargar_escena("res://niveles/spawn/spawn.tscn")
	comprobar(spawn.has_node("Puerta") and spawn.get_node("Puerta").escena == "res://niveles/mundo/mundo.tscn", "Spawn mantiene puerta a Parkour")
	comprobar(spawn.has_node("PuertaCueva") and spawn.get_node("PuertaCueva").escena == "res://niveles/cueva/cueva.tscn", "Spawn tiene puerta a Cueva")
	comprobar(not spawn.interfaz.barra_vida.visible and not spawn.interfaz.barra_salud.visible, "Vestíbulo oculta las barras de vida")

	# 2. Cargar Cueva y verificar tema de barra de vida e inventario.
	set_meta("volcan_inicio_directo", true)
	var cueva := await _cargar_escena("res://niveles/cueva/cueva.tscn")
	var jugador = cueva.jugador
	var interfaz = cueva.interfaz
	comprobar(cueva.estado == cueva.Estado.JUGANDO, "Cueva inicia en JUGANDO con auto inicio")
	comprobar(interfaz.tema_actual == "cueva", "Interfaz configurada con tema cueva")
	comprobar(interfaz.barra_vida.visible and interfaz.barra_vida.tema == "cueva", "Barra de vida visible con diseño de cueva")
	comprobar(not interfaz.barra_salud.visible, "La cueva no muestra la barra de calor del volcán")
	comprobar(interfaz.barra_vida.vida_actual == 100, "Vida inicial 100 en barra de vida")

	# 3. Verificar daño por señales (Observer) y curación: la vida es el nodo Salud.
	jugador.salud.danar(25)
	await pasos(2)
	comprobar(is_equal_approx(jugador.salud.actual, 75) and interfaz.barra_vida.vida_actual == 75, "Daño actualiza barra de vida por señal")
	jugador.salud.curar(10)
	await pasos(2)
	comprobar(is_equal_approx(jugador.salud.actual, 85) and interfaz.barra_vida.vida_actual == 85, "Curación actualiza barra de vida por señal")
	# La trampa de prueba quita vida a través de Salud.
	jugador.global_position = cueva.get_node("TrampaPrueba").global_position + Vector3(0, 1.1, 0)
	jugador.velocity = Vector3.ZERO
	await pasos(6)
	comprobar(is_equal_approx(jugador.salud.actual, 60), "La trampa quita 25 de vida (%.0f)" % jugador.salud.actual)
	jugador.global_position = Vector3(0, 1.5, 17)
	await pasos(4)

	# 4. Verificar espada inicial de madera y ataques alternados (izq->der y der->izq).
	comprobar(jugador.tiene_objeto("espada_madera"), "Jugador parte con Espada de Madera en la cueva")
	comprobar(jugador.espada_equipada and jugador.visual.espada_mano.visible, "Espada de Madera equipada y visible en la mano")
	comprobar(interfaz.etiquetas_inventario[0].text == "Espada de Madera", "Espada de Madera visible en ranura 1 del HUD")
	var direcciones_ataque: Array[int] = []
	jugador.ataque_realizado.connect(func(dir: int) -> void: direcciones_ataque.append(dir))
	comprobar(jugador.atacar(), "Primer ataque se ejecuta")
	await pasos(22)
	comprobar(jugador.atacar(), "Segundo ataque se ejecuta tras terminar el primero")
	await pasos(22)
	comprobar(direcciones_ataque.size() == 2 and direcciones_ataque[0] == 1 and direcciones_ataque[1] == -1, "Ataques alternan de izquierda a derecha (1) y derecha a izquierda (-1)")

	# 5. Verificar inventario visible (4 ranuras) e inventario interno (16 ranuras, tecla I/Tab).
	jugador.agregar_objeto("pocion", "Poción", 2, "consumible")
	await pasos(2)
	comprobar(interfaz.botones_mochila.size() == 16, "Inventario interno tiene 16 ranuras totales")
	comprobar(interfaz.etiquetas_inventario[1].text == "Poción x2", "Inventario visible muestra Poción x2 en ranura 2")
	await tecla(KEY_I)
	await pasos(2)
	comprobar(interfaz.inventario_abierto and interfaz.fondo_inventario.visible, "Tecla I abre el inventario interno")
	comprobar(jugador.estado == jugador.Estado.BLOQUEADO, "Abrir inventario bloquea movimiento del jugador")
	# Mover Poción de ranura 1 (barra rápida) a ranura 5 (mochila interna) mediante drag & drop.
	var datos_arrastre: Variant = interfaz.botones_mochila[1]._get_drag_data(Vector2.ZERO)
	comprobar(datos_arrastre is Dictionary and datos_arrastre["origen"] == 1, "Ranura con objeto inicia arrastre")
	comprobar(interfaz.botones_mochila[5]._can_drop_data(Vector2.ZERO, datos_arrastre), "Ranura destino acepta arrastre")
	interfaz.botones_mochila[5]._drop_data(Vector2.ZERO, datos_arrastre)
	await pasos(2)
	comprobar(interfaz.etiquetas_inventario[1].text == "—", "Ranura visible 1 queda libre tras arrastrar a mochila interna")
	comprobar(interfaz.botones_mochila[5].text == "6. Poción x2", "Ranura interna 6 muestra Poción x2 tras soltar")
	await tecla(KEY_I)
	await pasos(2)
	comprobar(not interfaz.inventario_abierto and jugador.estado == jugador.Estado.NORMAL, "Tecla I cierra inventario y desbloquea jugador")
	jugador.quitar_objeto("pocion", 2)
	await pasos(2)

	# 6. Recoger el Cáliz de Oro y llevarlo al monumento del vestíbulo.
	root.get_node("Progreso").reiniciar()
	jugador.global_position = cueva.origen.global_position + Vector3(0, 1.0, 1.4)
	jugador.velocity = Vector3.ZERO
	await pasos(4)
	# Mientras quede un guardián en pie, un sello protege el Cáliz.
	comprobar(cueva.sellado and cueva.sello.visible, "El Cáliz empieza sellado")
	comprobar(interfaz.contador_guardianes.visible and interfaz.contador_guardianes.text.ends_with("0 / 2"), "El HUD cuenta los guardianes (0 / 2)")
	comprobar(cueva.origen.etiqueta.text.begins_with("Sellado"), "El pedestal avisa que está sellado")
	await tecla(KEY_E)
	await pasos(2)
	comprobar(not jugador.tiene_objeto("caliz_oro"), "Sellado: no se puede recoger el Cáliz")
	var guardianes := get_nodes_in_group("guardianes")
	guardianes[0].salud.vaciar("espada")
	await pasos(2)
	comprobar(interfaz.contador_guardianes.text.ends_with("1 / 2") and cueva.sellado, "Con un guardián derrotado el sello sigue (1 / 2)")
	guardianes[1].salud.vaciar("espada")
	await pasos(2)
	comprobar(interfaz.contador_guardianes.text.ends_with("2 / 2"), "El HUD muestra los dos guardianes derrotados")
	await _probar_oleadas(cueva)
	comprobar(not cueva.sellado and interfaz.objetivo.text.contains("sello se rompió"), "Al superar las oleadas el sello se rompe")
	await pasos(100)
	comprobar(not cueva.sello.visible, "El sello desaparece con una animación")
	await tecla(KEY_E)
	await pasos(2)
	comprobar(jugador.tiene_objeto("caliz_oro"), "Cáliz de Oro agregado al inventario del jugador")
	comprobar(interfaz.etiquetas_inventario[1].text == "Cáliz de Oro", "Inventario HUD muestra Cáliz de Oro")

	comprobar(jugador.orbe_id == "cueva" and jugador.visual.orbe_espalda.visible, "El jugador carga el Cáliz a la espalda")
	comprobar(interfaz.objetivo.text.contains("monumento"), "El objetivo pide llevar el Cáliz al monumento")
	comprobar(not cueva.has_node("AltarColocar"), "La cueva ya no tiene altar de entrega propio")
	# Cruzar el portal Vestíbulo de la cueva con el Cáliz.
	jugador.global_position = cueva.get_node("PuertaSpawn").global_position + Vector3(0, 1.2, 0)
	await pasos(15)
	comprobar(current_scene.scene_file_path == "res://niveles/spawn/spawn.tscn", "El portal de la cueva lleva al vestíbulo")
	var vestibulo := current_scene
	comprobar(vestibulo.jugador.orbe_id == "cueva", "En el vestíbulo el jugador sigue cargando el Cáliz")
	var pedestal: Node3D = vestibulo.monumento.pedestales["cueva"].nodo
	vestibulo.jugador.global_position = pedestal.global_position + Vector3(0, 1.05, 1.2)
	vestibulo.jugador.velocity = Vector3.ZERO
	await pasos(5)
	await tecla(KEY_E)
	await pasos(150)
	var progreso := root.get_node("Progreso")
	comprobar(progreso.entregado("cueva"), "El Cáliz queda colocado en el monumento")
	comprobar(not progreso.completo() and vestibulo.interfaz.menu_actual != "VICTORIA", "Con solo el Cáliz aún no se gana")
	# Con el Cáliz ya colocado, la cueva deja su pedestal vacío.
	set_meta("volcan_inicio_directo", true)
	cueva = await _cargar_escena("res://niveles/cueva/cueva.tscn")
	comprobar(not cueva.origen.tiene_objeto, "Con el Cáliz entregado, su pedestal en la cueva queda vacío")
	progreso.reiniciar()

	# 7. Verificar derrota al llegar a 0 de vida.
	set_meta("volcan_inicio_directo", true)
	cueva = await _cargar_escena("res://niveles/cueva/cueva.tscn")
	cueva.jugador.salud.danar(100)
	await pasos(3)
	comprobar(cueva.estado == cueva.Estado.DERROTA, "Vida 0 activa DERROTA en la cueva")

	# 8. Morir en las oleadas: el reintento empieza en la oleada 1, sin repetir el sigilo.
	set_meta("volcan_inicio_directo", true)
	cueva = await _cargar_escena("res://niveles/cueva/cueva.tscn")
	for guardian in get_nodes_in_group("guardianes"):
		guardian.salud.vaciar("espada")
	await pasos(3)
	comprobar(cueva.fase == cueva.Fase.OLEADAS, "Sin los guardianes del sigilo empiezan las oleadas")
	cueva.jugador.salud.vaciar("guardian")
	await pasos(3)
	comprobar(cueva.estado == cueva.Estado.DERROTA and cueva.interfaz.descripcion.text.contains("oleada 1"), "La derrota avisa que se reintenta en la oleada 1")
	cueva.reiniciar()
	await pasos(6)
	cueva = current_scene
	comprobar(cueva.fase == cueva.Fase.OLEADAS and not has_meta(cueva.PUNTO_CONTROL), "El reintento empieza directo en las oleadas")
	comprobar(cueva.guardianes.is_empty() and cueva.sellado, "El reintento no repite los guardianes del sigilo y el Cáliz sigue sellado")
	await pasos(300)
	comprobar(cueva.oleadas.numero_actual() == 1 and cueva.oleadas.vivos.size() == 3, "El reintento lanza la oleada 1 (%d enemigos)" % cueva.oleadas.vivos.size())

	print("PRUEBA CUEVA: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	paused = false
	quit(1 if fallos else 0)
