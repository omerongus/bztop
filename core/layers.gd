class_name Layers
## Physics layer bit masks. Keep in sync with Project Settings > Layer Names.

## Physics layer 1: static level geometry and buildings (walls, rocks, Foundry).
## Blocks movement, shots and sight.
const WORLD := 1 << 0
## Physics layer 2: tanks and other units.
const UNITS := 1 << 1
## Physics layer 3: scrap pickups. Only detected by units driving over them.
const SCRAP := 1 << 2
## Physics layer 4: terrain that blocks movement but not shots or sight
## (water). Units collide with it; projectiles and sight rays ignore it.
const WATER := 1 << 3
