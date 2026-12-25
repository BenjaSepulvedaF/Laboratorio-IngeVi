class_name Oleada
extends Resource

# Una oleada de enemigos: cuántos aparecen y qué tan duros son. Es un recurso
# para poder crear y ajustar cada oleada desde el Inspector del GestorOleadas
# (lista "Oleadas"), sin tocar código. Los valores reemplazan a los que trae el
# guardián por defecto, así las oleadas pueden ir subiendo la dificultad.

## Cuántos guardianes (cuerpo a cuerpo) aparecen en esta oleada.
@export_range(0, 12) var guardianes := 3
## Cuántos lanzadores (a distancia) aparecen. Usan sus propios valores
## (lanzador.tscn): los de abajo se aplican solo a los guardianes.
@export_range(0, 6) var lanzadores := 0
## Velocidad con que persiguen (el jugador corre a 5 m/s).
@export var velocidad_persecucion := 4.2
## Aviso antes de cada golpe: menos tiempo = más difícil esquivar.
@export var tiempo_anticipacion := 0.55
@export var dano_ataque := 20.0
## Salud de cada guardián (un espadazo quita 15).
@export var salud := 75.0


## Enemigos en total (lo que cuenta el HUD).
func total() -> int:
	return guardianes + lanzadores
