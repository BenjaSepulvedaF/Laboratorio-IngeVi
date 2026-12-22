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
	comprobar(not cueva.sellado and interfaz.objetivo.text.contains("sello se rompió"), "Al caer el último guardián el sello se rompe")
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

	print("PRUEBA CUEVA: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	paused = false
	quit(1 if fallos else 0)
