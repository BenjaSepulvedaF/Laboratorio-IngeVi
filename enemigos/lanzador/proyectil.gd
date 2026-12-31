class_name RocaMagma
extends Node3D

# Roca de magma que arroja el Lanzador. Vuela en línea recta y se rompe al
# chocar con el jugador o con el mundo (suelo, muros, pilares). Atraviesa a los
# demás enemigos: no hay fuego amigo.
#
# No usa un cuerpo físico: en cada cuadro de física consulta si una esfera en su
# nueva posición toca algo (intersect_shape). Así no atraviesa al jugador aunque
# vaya rápido.
#
# Si el jugador está rodando (invulnerable) la roca lo atraviesa sin hacerle
# nada y sigue de largo: esquivar rodando funciona igual que contra el guardián.

## Avisa al chocar: true si golpeó al jugador.
signal impacto(golpeo_jugador: bool)

const SONIDO_ROMPE := preload("res://assets/audio/cueva/roca_rompe.wav")
const RADIO := 0.3
const MASCARA := 1 | 4 # mundo + jugador
const DURACION_MAXIMA := 3.0
const EMPUJE := 9.0
const COLOR_MAGMA := Color(1.0, 0.42, 0.1)

var direccion := Vector3.FORWARD
var velocidad := 12.0
var dano := 15.0
var excluir: Array[RID] = []
var vida := DURACION_MAXIMA
var activa := true
var malla: MeshInstance3D
var luz: OmniLight3D
var forma := SphereShape3D.new()


func _ready() -> void:
	add_to_group("proyectiles")
	forma.radius = RADIO
	malla = MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = 0.26
	esfera.height = 0.46
	esfera.radial_segments = 8
	esfera.rings = 4
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.25, 0.08, 0.03)
	material.emission_enabled = true
	material.emission = COLOR_MAGMA
	material.emission_energy_multiplier = 3.0
	esfera.material = material
	malla.mesh = esfera
	add_child(malla)
	luz = OmniLight3D.new()
	luz.light_color = COLOR_MAGMA
	luz.light_energy = 2.5
	luz.omni_range = 4.0
	add_child(luz)


func _physics_process(delta: float) -> void:
	if not activa:
		return
	vida -= delta
	if vida <= 0.0:
		_romper()
		return
	global_position += direccion * velocidad * delta
	malla.rotation += Vector3(7.0, 4.0, 0.0) * delta

	var consulta := PhysicsShapeQueryParameters3D.new()
	consulta.shape = forma
	consulta.transform = Transform3D(Basis.IDENTITY, global_position)
	consulta.collision_mask = MASCARA
	consulta.exclude = excluir
	for choque in get_world_3d().direct_space_state.intersect_shape(consulta, 4):
		var cuerpo: Object = choque.collider
		if cuerpo is Node and (cuerpo as Node).is_in_group("jugador"):
			if cuerpo.get("invulnerable"):
				excluir.append(choque.rid) # rodando: la atraviesa
				continue
			_golpear_jugador(cuerpo)
			return
		impacto.emit(false)
		_romper()
		return


func _golpear_jugador(jugador: Node) -> void:
	jugador.salud.danar(dano, "lanzador")
	var hacia := direccion
	hacia.y = 0.0
	if hacia.length() > 0.01 and jugador.has_method("aplicar_empuje"):
		jugador.aplicar_empuje(hacia.normalized() * EMPUJE, 0.15)
	if jugador.has_method("sacudir_camara"):
		jugador.sacudir_camara(0.14, 0.25)
	impacto.emit(true)
	_romper()


# Se rompe: deja de chocar, la roca se encoge y la luz da un fogonazo y se apaga.
func _romper() -> void:
	activa = false
	# La roca desaparece enseguida: el sonido queda en el lugar del impacto.
	SonidoSuelto.reproducir_3d(get_parent(), SONIDO_ROMPE, -3.0, randf_range(0.9, 1.1), global_position)
	var tween := create_tween().set_parallel()
	tween.tween_property(malla, "scale", Vector3.ONE * 0.05, 0.18)
	tween.tween_property(luz, "light_energy", 6.0, 0.06)
	tween.chain().tween_property(luz, "light_energy", 0.0, 0.3)
	tween.chain().tween_callback(queue_free)
