class_name MoveMode
## How a unit carries out a MoveOrder.
##  RUSH:  get there as fast as possible. Boosts, routes around slow terrain
##         (swamp, rubble) and never stops to fight (it still shoots at
##         what it sees on the way).
##  SWEEP: advance carefully along the shortest route, straight through slow
##         terrain, and stop to destroy every enemy met on the way before
##         carrying on.

enum Id { RUSH, SWEEP }


static func label(mode: Id) -> String:
	return "Rush" if mode == Id.RUSH else "Sweep"


## Order marker / route colour.
static func color(mode: Id) -> Color:
	return Color(0.4, 0.85, 1.0) if mode == Id.RUSH else Color(1.0, 0.75, 0.3)


static func other(mode: Id) -> Id:
	return Id.SWEEP if mode == Id.RUSH else Id.RUSH
