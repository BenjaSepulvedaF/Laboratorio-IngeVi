class_name Oleada
extends Resource

# Una oleada de enemigos: cuántos aparecen y qué tan duros son. Es un recurso
# para poder crear y ajustar cada oleada desde el Inspector del GestorOleadas
# (lista "Oleadas"), sin tocar código. Los valores reemplazan a los que trae el
# guardián por defecto, así las oleadas pueden ir subiendo la dificultad.

## Cuántos guardianes aparecen en esta oleada.
@export_range(1, 12) var guardianes := 3
## Velocidad con que persiguen (el jugador corre a 5 m/s).
@export var velocidad_persecucion := 4.2
## Aviso antes de cada golpe: menos tiempo = más difícil esquivar.
@export var tiempo_anticipacion := 0.55
@export var dano_ataque := 20.0
## Salud de cada guardián (un espadazo quita 15).
@export var salud := 75.0
