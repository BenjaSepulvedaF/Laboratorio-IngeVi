@tool
extends Node3D

# Personaje articulado construido con primitivas (sin modelo externo).
# Cada articulación es un Node3D que rota: cuello, hombros, codos, caderas y rodillas.
# Jerarquía:
#   Visual (este nodo)
#    └ Pelvis
#       ├ Torso
#       │  ├ Cabeza
#       │  ├ BrazoIzq > AntebrazoIzq
#       │  └ BrazoDer > AntebrazoDer
#       ├ PiernaIzq > Pantorrilla izq
#       └ PiernaDer > Pantorrilla der

const COLOR_PIEL := Color(0.93, 0.74, 0.6)
const COLOR_CAMISA := Color(0.2, 0.45, 0.85)
const COLOR_PANTALON := Color(0.22, 0.2, 0.25)
const COLOR_ZAPATO := Color(0.1, 0.08, 0.06)
const COLOR_PELO := Color(0.25, 0.15, 0.08)
const ORBE = preload("res://objetos/orbe/orbe.tscn")

const TEX_ROPA_NORMAL = preload("res://assets/texturas/ropa/Fabric085_1K-JPG_NormalGL.jpg")
const TEX_ROPA_ROUGH = preload("res://assets/texturas/ropa/Fabric085_1K-JPG_Roughness.jpg")
const TEX_ROPA_AO = preload("res://assets/texturas/ropa/Fabric085_1K-JPG_AmbientOcclusion.jpg")

const TEX_CUERO_NORMAL = preload("res://assets/texturas/cuero/Leather037_1K-JPG_NormalGL.jpg")
const TEX_CUERO_ROUGH = preload("res://assets/texturas/cuero/Leather037_1K-JPG_Roughness.jpg")

const PELVIS_Y := -0.09      # hace que los pies toquen el suelo (y = -1.0 del jugador)
const FREC_PASO := 1.6       # pasos por metro recorrido, aproximado
const SUAVIZADO := 12.0      # velocidad con la que las articulaciones llegan a su objetivo

var fase := 0.0
var pelvis: Node3D
var torso: Node3D
var cabeza: Node3D
var brazo_izq: Node3D
var brazo_der: Node3D
var antebrazo_izq: Node3D
var antebrazo_der: Node3D
var pierna_izq: Node3D
var pierna_der: Node3D
var pantorrilla_izq: Node3D
var pantorrilla_der: Node3D
var orbe_espalda: Node3D
var espada_mano: Node3D


func _ready() -> void:
	# Borra piezas de una construcción previa (por ejemplo, la del editor)
	# para no duplicarlas al ejecutar el juego.
	for hijo in get_children():
		hijo.free()

	pelvis = _articulacion(self, Vector3(0, PELVIS_Y, 0))
	_pieza(pelvis, Vector3(0.42, 0.2, 0.26), Vector3.ZERO, COLOR_PANTALON, "ropa")

	torso = _articulacion(pelvis, Vector3(0, 0.1, 0))
	_pieza(torso, Vector3(0.5, 0.6, 0.28), Vector3(0, 0.3, 0), COLOR_CAMISA, "ropa")
	orbe_espalda = ORBE.instantiate()
	orbe_espalda.name = "OrbeEspalda"
	orbe_espalda.position = Vector3(0, 0.34, 0.4)
	orbe_espalda.scale = Vector3.ONE * 0.8
	orbe_espalda.visible = false
	torso.add_child(orbe_espalda)

	cabeza = _articulacion(torso, Vector3(0, 0.6, 0))
	_pieza(cabeza, Vector3(0.3, 0.3, 0.3), Vector3(0, 0.15, 0), COLOR_PIEL, "piel")
	_pieza(cabeza, Vector3(0.32, 0.1, 0.32), Vector3(0, 0.28, 0), COLOR_PELO, "pelo")

	brazo_izq = _articulacion(torso, Vector3(-0.34, 0.55, 0))
	_pieza(brazo_izq, Vector3(0.14, 0.3, 0.14), Vector3(0, -0.15, 0), COLOR_CAMISA, "ropa")
	antebrazo_izq = _articulacion(brazo_izq, Vector3(0, -0.3, 0))
	_pieza(antebrazo_izq, Vector3(0.12, 0.28, 0.12), Vector3(0, -0.14, 0), COLOR_PIEL, "piel")

	brazo_der = _articulacion(torso, Vector3(0.34, 0.55, 0))
	_pieza(brazo_der, Vector3(0.14, 0.3, 0.14), Vector3(0, -0.15, 0), COLOR_CAMISA, "ropa")
	antebrazo_der = _articulacion(brazo_der, Vector3(0, -0.3, 0))
	_pieza(antebrazo_der, Vector3(0.12, 0.28, 0.12), Vector3(0, -0.14, 0), COLOR_PIEL, "piel")
	espada_mano = _crear_espada_madera(antebrazo_der)
	espada_mano.position = Vector3(0, -0.26, -0.05)
	espada_mano.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	espada_mano.visible = false

	pierna_izq = _articulacion(pelvis, Vector3(-0.11, 0, 0))
	_pieza(pierna_izq, Vector3(0.18, 0.45, 0.18), Vector3(0, -0.225, 0), COLOR_PANTALON, "ropa")
	pantorrilla_izq = _articulacion(pierna_izq, Vector3(0, -0.45, 0))
	_pieza(pantorrilla_izq, Vector3(0.16, 0.42, 0.16), Vector3(0, -0.21, 0), COLOR_PANTALON, "ropa")
	_pieza(pantorrilla_izq, Vector3(0.2, 0.08, 0.3), Vector3(0, -0.42, 0.05), COLOR_ZAPATO, "cuero")

	pierna_der = _articulacion(pelvis, Vector3(0.11, 0, 0))
	_pieza(pierna_der, Vector3(0.18, 0.45, 0.18), Vector3(0, -0.225, 0), COLOR_PANTALON, "ropa")
	pantorrilla_der = _articulacion(pierna_der, Vector3(0, -0.45, 0))
	_pieza(pantorrilla_der, Vector3(0.16, 0.42, 0.16), Vector3(0, -0.21, 0), COLOR_PANTALON, "ropa")
	_pieza(pantorrilla_der, Vector3(0.2, 0.08, 0.3), Vector3(0, -0.42, 0.05), COLOR_ZAPATO, "cuero")


func establecer_espada(activa: bool) -> void:
	if espada_mano != null:
		espada_mano.visible = activa


func _crear_espada_madera(padre: Node3D) -> Node3D:
	var raiz := Node3D.new()
	raiz.name = "EspadaMadera"
	padre.add_child(raiz)
	# Empuñadura, pomo, guarda y hoja de madera.
	_pieza(raiz, Vector3(0.05, 0.18, 0.05), Vector3(0, 0.04, 0), Color(0.28, 0.16, 0.08), "cuero")
	_pieza(raiz, Vector3(0.07, 0.05, 0.07), Vector3(0, -0.06, 0), Color(0.35, 0.22, 0.11), "cuero")
	_pieza(raiz, Vector3(0.22, 0.045, 0.07), Vector3(0, 0.14, 0), Color(0.4, 0.25, 0.12), "cuero")
	_pieza(raiz, Vector3(0.07, 0.56, 0.03), Vector3(0, 0.44, 0), Color(0.64, 0.44, 0.23), "cuero")
	return raiz


# Llamado desde jugador.gd cada frame.
# velocidad: velocidad horizontal en m/s.
# agarre: 0..1, para la animación de recoger o colocar el objeto.
func animar(velocidad: float, en_suelo: bool, agarre: float, delta: float, pose_borde: int = 0, progreso: float = 0.0, atacando: bool = false, ataque_progreso: float = 0.0, ataque_dir: int = 1) -> void:
	if pose_borde == 3:
		_animar_agachado(delta)
		return
	if pose_borde != 0:
		_animar_borde(delta, pose_borde == 2, progreso)
		return
	var caminando := en_suelo and velocidad > 0.5
	if caminando:
		fase += delta * velocidad * FREC_PASO
	var s := sin(fase) if caminando else 0.0
	var t := clampf(SUAVIZADO * delta, 0.0, 1.0)

	# Piernas: al caminar oscilan en oposición; en el aire se recogen.
	_acercar(pierna_izq, s * 0.6 if en_suelo else 0.7, t)
	_acercar(pierna_der, -s * 0.6 if en_suelo else 0.7, t)
	_acercar(pantorrilla_izq, -0.9 * maxf(0.0, -s) if en_suelo else -1.2, t)
	_acercar(pantorrilla_der, -0.9 * maxf(0.0, s) if en_suelo else -1.2, t)

	# Brazos: opuestos a la pierna del mismo lado; en el aire se levantan.
	_acercar(brazo_izq, -s * 0.5 if en_suelo else 1.5, t)
	_acercar(antebrazo_izq, 0.3 if en_suelo else 0.6, t)
	var brazo_der_base := s * 0.5 if en_suelo else 1.5
	if atacando:
		var barrido := lerpf(-1.05 * ataque_dir, 1.05 * ataque_dir, smoothstep(0.0, 1.0, ataque_progreso))
		var arco := sin(ataque_progreso * PI)
		brazo_der.rotation.x = lerpf(brazo_der.rotation.x, 1.35, minf(1.0, t * 2.2))
		brazo_der.rotation.y = barrido
		brazo_der.rotation.z = -0.45 * ataque_dir * arco
		antebrazo_der.rotation.x = lerpf(antebrazo_der.rotation.x, 0.45, minf(1.0, t * 2.2))
		torso.rotation.y = barrido * 0.32
	else:
		_acercar(brazo_der, lerpf(brazo_der_base, 1.4, agarre), t)
		brazo_der.rotation.y = lerpf(brazo_der.rotation.y, 0.0, t)
		brazo_der.rotation.z = lerpf(brazo_der.rotation.z, 0.0, t)
		_acercar(antebrazo_der, lerpf(0.3, 1.0, agarre), t)
		torso.rotation.y = lerpf(torso.rotation.y, 0.0, t)

	# Torso y cadera: balanceo al caminar, inclinación al saltar y al agarrar.
	var inclinacion := 0.0 if en_suelo else -0.12
	torso.rotation.x = lerpf(torso.rotation.x, inclinacion + agarre * 0.3, t)
	torso.rotation.z = lerpf(torso.rotation.z, s * 0.05, t)
	var rebote := absf(s) * 0.04
	pelvis.position.y = lerpf(pelvis.position.y, PELVIS_Y + rebote, t)
	cabeza.rotation.x = lerpf(cabeza.rotation.x, 0.0, t)


func _animar_borde(delta: float, escalando: bool, progreso: float) -> void:
	fase += delta * 2.2
	var balanceo := 0.0 if escalando else sin(fase) * 0.045
	var t := clampf(SUAVIZADO * delta, 0.0, 1.0)
	var esfuerzo := sin(progreso * PI) if escalando else 0.0
	_acercar(brazo_izq, 2.85 - esfuerzo * 1.1, t)
	_acercar(brazo_der, 2.85 - esfuerzo * 1.1, t)
	_acercar(antebrazo_izq, 0.15 + esfuerzo * 0.9, t)
	_acercar(antebrazo_der, 0.15 + esfuerzo * 0.9, t)
	_acercar(pierna_izq, 0.18 + balanceo + esfuerzo * 0.9, t)
	_acercar(pierna_der, 0.08 - balanceo + esfuerzo * 0.6, t)
	_acercar(pantorrilla_izq, -0.35 - balanceo * 0.8 - esfuerzo * 0.6, t)
	_acercar(pantorrilla_der, -0.25 + balanceo * 0.8 - esfuerzo * 0.5, t)
	torso.rotation.x = lerpf(torso.rotation.x, -0.08 + esfuerzo * 0.25, t)
	torso.rotation.z = lerpf(torso.rotation.z, balanceo * 0.35, t)
	cabeza.rotation.x = lerpf(cabeza.rotation.x, -0.2, t)
	pelvis.position.y = lerpf(pelvis.position.y, PELVIS_Y + absf(balanceo) * 0.2, t)


# Agachado y aferrado al suelo. Con el muslo a 1.3 rad y la pantorrilla a -2.2 rad,
# la pierna mide ~0.41 m de alto, así que la pelvis baja a -0.59 para que los pies
# sigan tocando el suelo (y = -1.0 del jugador).
func _animar_agachado(delta: float) -> void:
	var t := clampf(SUAVIZADO * delta, 0.0, 1.0)
	_acercar(pierna_izq, 1.3, t)
	_acercar(pierna_der, 1.3, t)
	_acercar(pantorrilla_izq, -2.2, t)
	_acercar(pantorrilla_der, -2.2, t)
	_acercar(brazo_izq, 0.7, t)
	_acercar(brazo_der, 0.7, t)
	_acercar(antebrazo_izq, 0.5, t)
	_acercar(antebrazo_der, 0.5, t)
	torso.rotation.x = lerpf(torso.rotation.x, -0.45, t)
	torso.rotation.z = lerpf(torso.rotation.z, 0.0, t)
	cabeza.rotation.x = lerpf(cabeza.rotation.x, 0.35, t)
	pelvis.position.y = lerpf(pelvis.position.y, -0.59, t)


func _acercar(n: Node3D, rx: float, t: float) -> void:
	n.rotation.x = lerpf(n.rotation.x, rx, t)


func _articulacion(padre: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	padre.add_child(n)
	return n


func _pieza(padre: Node3D, tam: Vector3, desplazamiento: Vector3, color: Color, tipo: String = "piel") -> void:
	var caja := BoxMesh.new()
	caja.size = tam
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if tipo == "ropa":
		mat.normal_enabled = true
		mat.normal_scale = 1.0
		mat.normal_texture = TEX_ROPA_NORMAL
		mat.roughness_texture = TEX_ROPA_ROUGH
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		mat.ao_enabled = true
		mat.ao_texture = TEX_ROPA_AO
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	elif tipo == "cuero":
		mat.normal_enabled = true
		mat.normal_scale = 1.2
		mat.normal_texture = TEX_CUERO_NORMAL
		mat.roughness_texture = TEX_CUERO_ROUGH
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(5.0, 5.0, 5.0)
	elif tipo == "piel":
		mat.roughness = 0.65
	elif tipo == "pelo":
		mat.roughness = 0.85
	caja.material = mat
	var malla := MeshInstance3D.new()
	malla.mesh = caja
	malla.position = desplazamiento
	padre.add_child(malla)
