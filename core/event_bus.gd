extends Node
## Global signal hub (Observer pattern). The only autoload in the game.
## Only match-wide, cross-cutting events belong here; everything else uses
## local signals between a node and its components.

signal unit_spawned(unit: Node)
signal unit_destroyed(unit: Node)
## Emitted when the player takes control of a unit (spawn, respawn, later: hopping vehicles).
signal player_unit_changed(unit: Node)
## Ask the camera to shake. Strength in px, attenuated by distance to `origin`.
signal camera_shake_requested(strength: float, origin: Vector2)
