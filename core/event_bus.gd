extends Node
## Global signal hub (Observer pattern). The only autoload in the game.
## Only match-wide, cross-cutting events belong here; everything else uses
## local signals between a node and its components.

signal unit_spawned(unit: Node)
signal unit_destroyed(unit: Node)
