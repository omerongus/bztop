extends Node
## Global signal hub (Observer pattern). The only autoload in the game.
## Only match-wide, cross-cutting events belong here; everything else uses
## local signals between a node and its components.

## Emitted by every Unit when it enters the game.
signal unit_spawned(unit: Node)
## Emitted by every Unit when it is destroyed (just before it is freed).
signal unit_destroyed(unit: Node)
## Emitted when a building (e.g. a Foundry) is destroyed, just before it is freed.
signal building_destroyed(building: Node)
## Emitted when the player takes control of a unit (spawn, respawn, later: hopping vehicles).
signal player_unit_changed(unit: Node)
## Emitted when any player (this machine's or the online guest) takes control
## of a unit; Respawners follow their pilot with it.
signal pilot_changed(unit: Node)
## Emitted once when a team has lost its last Foundry and the match is over.
signal match_ended(winner: Team.Id, loser: Team.Id)
## A message for the player (see AlertMonitor). `position` is where it
## happened (Vector2.INF = nowhere in particular); `urgent` alerts are red.
signal alert_raised(text: String, position: Vector2, urgent: bool)
## Ask the camera to shake. Strength in px, attenuated by distance to `origin`.
signal camera_shake_requested(strength: float, origin: Vector2)
