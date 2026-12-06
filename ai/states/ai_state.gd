class_name AIState
extends State
## Base for unit AI states: gives access to the owning UnitAIController,
## whose helpers do the sensing, navigation and aiming.

var ai: UnitAIController
