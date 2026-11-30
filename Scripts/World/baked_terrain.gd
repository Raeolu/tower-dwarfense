extends Resource

## A saved map from BlockyTerrain, so the game can load it instead of making it.

@export var mesh: ArrayMesh
@export var collision: Shape3D
@export var ore_positions := PackedVector3Array()
@export var cell_types := {}
