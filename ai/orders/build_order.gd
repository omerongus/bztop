class_name BuildOrder
extends Order
## Constructors: build `item` (a structure) at `site`. Paid when given
## (refunded if replaced by another order before the structure is finished).

## Structure to build.
var item: BuildableData
## Where (ground point, centre of the structure).
var site: Vector2


func _init(p_item: BuildableData, p_site: Vector2) -> void:
	item = p_item
	site = p_site


func apply(ai: UnitAIController) -> void:
	if ai is ConstructorController:
		(ai as ConstructorController).order_build(item, site)


func describe() -> String:
	return "build"


func feedback(_ai: UnitAIController) -> Dictionary:
	return {label = "BUILD " + item.display_name.to_upper(), color = Order.BUILD_COLOR, target = site}
