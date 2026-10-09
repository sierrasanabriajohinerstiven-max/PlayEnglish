class_name PhysLayers
extends RefCounted
## Máscaras de colisión (coinciden con los nombres de capa de project.godot).
## Las motos solo colisionan con el terreno: ni entre sí ni consigo mismas.
## Así en multijugador no hay choques entre jugadores que haya que sincronizar.

const TERRAIN := 1
const VEHICLES := 2
const TRIGGERS := 4
const RAGDOLL := 8   ## Piloto con física: solo choca con el terreno.
