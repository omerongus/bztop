class_name AIState
extends State
## Base for unit AI states: gives access to the owning UnitAIController,
## whose helpers do the perception, navigation and aiming.

## The controller that owns this state (set when the state is added).
var ai: UnitAIController
