@tool
extends McpTestSuite
## ProductionQueue: payment, capacity, build order and timing, refunds.

var queue: ProductionQueue
var economy: Economy
var tank: BuildableData
var scout: BuildableData


func suite_name() -> String:
	return "production_queue"


func _make(name: String, cost: int, time: float) -> BuildableData:
	var b := BuildableData.new()
	b.display_name = name
	b.cost = cost
	b.build_time = time
	b.scene = PackedScene.new()
	return b


func setup() -> void:
	economy = track(Economy.new()) as Economy
	economy.starting_scrap = 100
	queue = track(ProductionQueue.new()) as ProductionQueue
	queue.economy = economy
	queue.team = Team.Id.BLUE
	tank = _make("Tank", 50, 2.0)
	scout = _make("Scout", 20, 1.0)


func test_enqueue_pays_up_front() -> void:
	assert_true(queue.enqueue(tank))
	assert_eq(economy.get_scrap(Team.Id.BLUE), 50)
	assert_eq(queue.items.size(), 1)


func test_cannot_enqueue_without_scrap() -> void:
	queue.enqueue(tank)
	queue.enqueue(tank)
	assert_false(queue.enqueue(scout))
	assert_eq(queue.last_error, "scrap")
	assert_eq(queue.items.size(), 2)


func test_queue_capacity() -> void:
	economy.starting_scrap = 1000
	queue.max_size = 2
	queue.enqueue(scout)
	queue.enqueue(scout)
	assert_false(queue.enqueue(scout))
	assert_eq(queue.last_error, "full")
	assert_eq(economy.get_scrap(Team.Id.BLUE), 960, "rejected order not charged")


func test_builds_in_order_after_build_time() -> void:
	var finished: Array = []
	queue.item_finished.connect(func(item): finished.append(item.display_name))
	queue.enqueue(scout)
	queue.enqueue(tank)
	queue.tick(0.5)
	assert_eq(finished, [], "not done yet")
	assert_true(is_equal_approx(queue.current_ratio(), 0.5))
	queue.tick(0.6)
	assert_eq(finished, ["Scout"])
	queue.tick(1.9)
	assert_eq(finished, ["Scout"], "second order starts from zero")
	queue.tick(0.2)
	assert_eq(finished, ["Scout", "Tank"])
	assert_true(queue.items.is_empty())


func test_cancel_refunds_last_and_resets_progress() -> void:
	queue.enqueue(scout)
	queue.tick(0.5)
	assert_eq(queue.cancel_last(), scout)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 100, "full refund")
	assert_eq(queue.progress, 0.0)
	assert_eq(queue.cancel_last(), null, "nothing left to cancel")


func test_cancel_keeps_progress_of_front_order() -> void:
	queue.enqueue(scout)
	queue.enqueue(scout)
	queue.tick(0.5)
	queue.cancel_last()
	assert_true(is_equal_approx(queue.progress, 0.5), "front order keeps its progress")


func test_cancel_at_middle_keeps_progress() -> void:
	queue.enqueue(scout)
	queue.enqueue(tank)
	queue.enqueue(scout)
	queue.tick(0.5)
	assert_eq(queue.cancel_at(1), tank)
	assert_eq(economy.get_scrap(Team.Id.BLUE), 60, "refunded the tank")
	assert_eq(queue.items, [scout, scout] as Array[BuildableData])
	assert_eq(queue.progress, 0.5, "front order keeps its progress")


func test_cancel_at_front_resets_progress() -> void:
	queue.enqueue(tank)
	queue.enqueue(scout)
	queue.tick(1.0)
	assert_eq(queue.cancel_at(0), tank)
	assert_eq(queue.progress, 0.0)
	assert_eq(queue.current(), scout)
	assert_eq(queue.cancel_at(5), null, "bad index")
