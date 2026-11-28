extends "res://tests/test_partida.gd"


func _ejecutar() -> void:
	calor_activo = false
	await cargar()
	await recoger()
	for i in range(1, 33):
		var apoyo = mundo.get_node("Parkour/Apoyo%02d" % i)
		for direccion in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			# Las plataformas inestables caen al agarrarlas; aquí solo se revisan sus
			# caras, así que se reponen antes de cada una (el derrumbe lo prueba test_inestables).
			if apoyo.is_in_group("inestables"):
				apoyo.restablecer()
				await pasos(2)
			await colocar_junto_borde(apoyo, direccion)
			comprobar(jugador.estado == jugador.Estado.COLGADO, "Cara agarrable de " + apoyo.name + " " + str(direccion))
			comprobar(jugador.objeto_llevado != "" and jugador.visual.orbe_espalda.visible, "Colgarse conserva el orbe")
			if jugador.estado != jugador.Estado.COLGADO:
				continue
			Input.action_press("saltar")
			await pasos(42)
			Input.action_release("saltar")
			comprobar(jugador.estado == jugador.Estado.NORMAL and jugador.is_on_floor(), "Escalada en " + apoyo.name + " " + str(direccion))

	var apoyo = mundo.get_node("Parkour/Apoyo01")
	await colocar_junto_borde(apoyo, Vector3.RIGHT)
	await tecla(KEY_V)
	comprobar(jugador.first_person and not jugador.visual.is_visible_in_tree(), "Cámara en primera persona al colgarse")
	await pasos(650)
	comprobar(jugador.estado == jugador.Estado.COLGADO, "El agarre no tiene límite de tiempo")
	Input.action_press("saltar")
	await pasos(42)
	Input.action_release("saltar")
	comprobar(jugador.is_on_floor() and jugador.first_person, "Escalada en primera persona")
	await tecla(KEY_V)

	# Girar la cámara colgado y subir: la vista no debe cambiar de dirección.
	await colocar_junto_borde(apoyo, Vector3.RIGHT)
	jugador._girar_camara(Vector2(0.8, 0))
	var vista_colgado: Vector3 = jugador.camera_pivot.global_basis.z
	Input.action_press("saltar")
	await pasos(42)
	Input.action_release("saltar")
	var vista_arriba: Vector3 = jugador.camera_pivot.global_basis.z
	comprobar(jugador.is_on_floor() and vista_colgado.dot(vista_arriba) > 0.999, "Subir conserva la dirección de la cámara")
	await colocar_junto_borde(apoyo, Vector3.RIGHT)
	jugador._girar_camara(Vector2(-0.6, 0))
	vista_colgado = jugador.camera_pivot.global_basis.z
	Input.action_press("mover_atras")
	await pasos(2)
	Input.action_release("mover_atras")
	comprobar(jugador.estado == jugador.Estado.NORMAL and vista_colgado.dot(jugador.camera_pivot.global_basis.z) > 0.999, "Soltarse conserva la dirección de la cámara")

	# El marco del portal Inicio es sólido: no se atraviesan los pilares.
	var puerta: Area3D = mundo.get_node("PuertaSpawn")
	# Sin esto, si el pilar fallara el jugador cruzaría el portal y cambiaría de escena.
	puerta.monitoring = false
	for lado in [-1.0, 1.0]:
		jugador.desbloquear()
		var pilar: Vector3 = puerta.global_basis * Vector3(lado * 1.25, 0, 0)
		var normal_puerta: Vector3 = -puerta.global_basis.z # lado de la isla
		jugador.global_position = puerta.global_position + pilar + normal_puerta * 1.5 + Vector3.UP * (jugador.ALTURA_MEDIA + 0.05)
		jugador.look_at(jugador.global_position - normal_puerta, Vector3.UP)
		jugador.velocity = Vector3.ZERO
		await pasos(5)
		Input.action_press("mover_adelante")
		await pasos(60)
		Input.action_release("mover_adelante")
		var avance: float = (jugador.global_position - puerta.global_position).dot(normal_puerta)
		comprobar(avance > 0.5 and mundo.estado != mundo.Estado.INICIO, "El pilar %s del portal no se atraviesa (%.2f)" % ["izquierdo" if lado < 0 else "derecho", avance])
	puerta.monitoring = true

	for diagonal in [Vector3(1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(-1, 0, -1)]:
		jugador.desbloquear()
		jugador.bloqueo_agarre = 0
		jugador.global_position = apoyo.global_position + diagonal * 1.8
		jugador.global_position.y = 2.2
		jugador.velocity = Vector3(0, -0.2, 0)
		await pasos(3)
		comprobar(jugador.estado == jugador.Estado.COLGADO, "Agarre en esquina " + str(diagonal))
		if jugador.estado == jugador.Estado.COLGADO:
			comprobar(jugador._espacio_libre(jugador.global_position), "La esquina no incrusta la cápsula")

	jugador.desbloquear()
	jugador.bloqueo_agarre = 0
	jugador.global_position = Vector3(2.8, 2.2, -7)
	jugador.velocity = Vector3(0, -0.2, 0)
	await pasos(3)
	comprobar(jugador.estado == jugador.Estado.NORMAL, "Un borde lejano no atrae al jugador")

	# Un pedestal no pertenece a la máscara/grupo de superficies agarrables.
	jugador.global_position = mundo.origen.global_position + Vector3(1, 1.1, 0)
	jugador.velocity = Vector3(0, -0.2, 0)
	await pasos(3)
	comprobar(jugador.estado == jugador.Estado.NORMAL, "El pedestal no es agarrable")
	jugador.global_position = Vector3(300, -9, 300)
	await pasos(3)
	comprobar(mundo.estado == mundo.Estado.DERROTA, "Fuera del área de lava funciona el límite inferior")
	await tecla(KEY_ESCAPE)
	comprobar(paused and mundo.estado == mundo.Estado.DERROTA, "Esc no reanuda una derrota")
	print("BORDES: %d comprobaciones; %d fallos" % [comprobaciones, fallos])
	paused = false
	quit(1 if fallos else 0)
