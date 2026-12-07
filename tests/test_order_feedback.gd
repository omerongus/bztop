@tool
extends McpTestSuite
## Order.feedback(): what the view points each acknowledged order at.


func suite_name() -> String:
	return "order_feedback"


func test_follow_points_at_the_leader() -> void:
	var leader := track(Node2D.new()) as Node2D
	var info := FollowOrder.new(leader, Vector2.ZERO).feedback(null)
	assert_eq(info.target, leader)
	assert_eq(info.label, "FOLLOW")
	assert_true(info.get("label_on_unit", false), "FOLLOW is shown on the follower, not the leader")


func test_attack_points_at_the_target() -> void:
	var enemy := track(Node2D.new()) as Node2D
	var info := AttackOrder.new(enemy).feedback(null)
	assert_eq(info.target, enemy)
	assert_eq(info.color, Order.ATTACK_COLOR)


func test_hold_points_at_nothing() -> void:
	assert_eq(HoldOrder.new().feedback(null).target, null)


func test_build_points_at_the_site() -> void:
	var item := BuildableData.new()
	item.display_name = "Gun Tower"
	var info := BuildOrder.new(item, Vector2(10, 20)).feedback(null)
	assert_eq(info.target, Vector2(10, 20))
	assert_eq(info.label, "BUILD GUN TOWER")
