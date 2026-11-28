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
	comprobar(not spawn.interfaz.barra_vida.visible, "Vestíbulo oculta barra de vida")

	# 2. Cargar Cueva y verificar tema de barra de vida e inventario.
	set_meta("volcan_inicio_directo", true)
	var cueva := await _cargar_escena("res://niveles/cueva/cueva.tscn")
	var jugador = cueva.jugador
	var interfaz = cueva.interfaz
	comprobar(cueva.estado == cueva.Estado.JUGANDO, "Cueva inicia en JUGANDO con auto inicio")
	comprobar(interfaz.tema_actual == "cueva", "Interfaz configurada con tema cueva")
	comprobar(interfaz.barra_vida.visible and interfaz.barra_vida.tema == "cueva", "Barra de vida visible con diseño de cueva")
	comprobar(interfaz.barra_vida.vida_actual == 100, "Vida inicial 100 en barra de vida")

	# 3. Verificar daño por señales (Observer) y curación.
	jugador.recibir_dano(25)
	await pasos(2)
	comprobar(jugador.vida_actual == 75 and interfaz.barra_vida.vida_actual == 75, "Daño actualiza barra de vida por señal")
	jugador.curar(10)
	await pasos(2)
	comprobar(jugador.vida_actual == 85 and interfaz.barra_vida.vida_actual == 85, "Curación actualiza barra de vida por señal")

	# 4. Verificar recogida del Cáliz de Oro en inventario y entrega en altar.
	jugador.global_position = cueva.origen.global_position + Vector3(0, 1.0, 1.4)
	jugador.velocity = Vector3.ZERO
	await pasos(4)
	await tecla(KEY_E)
	await pasos(2)
	comprobar(jugador.tiene_objeto("caliz_oro"), "Cáliz de Oro agregado al inventario del jugador")
	comprobar(interfaz.etiquetas_inventario[0].text == "Cáliz de Oro", "Inventario HUD muestra Cáliz de Oro")

	jugador.global_position = cueva.destino.global_position + Vector3(0, 1.0, 1.4)
	jugador.velocity = Vector3.ZERO
	await pasos(4)
	await tecla(KEY_E)
	await pasos(100)
	comprobar(not jugador.tiene_objeto("caliz_oro"), "Cáliz de Oro se retira del inventario al entregar")
	comprobar(interfaz.etiquetas_inventario[0].text == "—", "Inventario HUD queda vacío tras entrega")
	comprobar(cueva.estado == cueva.Estado.VICTORIA, "Entrega del Cáliz completa el nivel con VICTORIA")

	# 5. Verificar derrota al llegar a 0 de vida.
	set_meta("volcan_inicio_directo", true)
	cueva = await _cargar_escena("res://niveles/cueva/cueva.tscn")
	cueva.jugador.recibir_dano(100)
	await pasos(3)
	comprobar(cueva.estado == cueva.Estado.DERROTA, "Vida 0 activa DERROTA en la cueva")

	print("PRUEBA CUEVA: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	paused = false
	quit(1 if fallos else 0)
