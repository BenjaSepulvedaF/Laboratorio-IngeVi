extends SceneTree

# Hornea la malla de navegación de la cueva y la guarda en su recurso, igual que
# el botón "Bake NavigationMesh" del editor. Úsala tras cambiar el suelo, los
# muros o los pilares:
#
#   godot --headless --path . --script res://herramientas/hornear_navegacion.gd
#
# Solo se usa la geometría del grupo "navegacion" (suelo, muros, pilares, altar
# y portal), no las antorchas ni las luces.

const ESCENA := "res://niveles/cueva/cueva.tscn"
const RECURSO := "res://niveles/cueva/navegacion_cueva.tres"


func _initialize() -> void:
	call_deferred("_hornear")


func _hornear() -> void:
	var escena: Node = (load(ESCENA) as PackedScene).instantiate()
	root.add_child(escena)
	await process_frame
	await physics_frame
	var region := escena.get_node("NavigationRegion3D") as NavigationRegion3D
	region.bake_navigation_mesh(false) # false: en este mismo hilo, para esperar el resultado
	var malla := region.navigation_mesh
	print("Navegación horneada: %d polígonos, %d vértices" % [malla.get_polygon_count(), malla.get_vertices().size()])
	var error := ResourceSaver.save(malla, RECURSO)
	if error != OK:
		push_error("No se pudo guardar " + RECURSO + ": " + error_string(error))
	paused = false
	quit(1 if error != OK or malla.get_polygon_count() == 0 else 0)
