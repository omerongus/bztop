@tool
extends McpTestSuite
## Where hits come from and where they land: the HitMarker's arcs, and the
## damage by the side of the hull (UnitStats).


func suite_name() -> String:
	return "hit_direction"


func test_sides_of_a_hull() -> void:
	var east := 0.0  # looking to +X
	assert_eq(UnitStats.side_hit(east, Vector2.LEFT), UnitStats.HullSide.FRONT, "a shot flying west meets the front")
	assert_eq(UnitStats.side_hit(east, Vector2.RIGHT), UnitStats.HullSide.REAR)
	assert_eq(UnitStats.side_hit(east, Vector2.UP), UnitStats.HullSide.FLANK)
	assert_eq(UnitStats.side_hit(PI, Vector2.LEFT), UnitStats.HullSide.REAR, "turned round")
	assert_eq(UnitStats.side_hit(east, Vector2.ZERO), UnitStats.HullSide.FLANK, "explosions have no side")


func test_brute_has_a_shield_and_a_weak_rear() -> void:
	var brute := _unit("res://units/brood/brute.tscn")
	var cannon := load("res://weapons/data/cannon.tres") as WeaponData
	var side := cannon.damage_against(brute, Vector2.UP)
	assert_eq(side, cannon.damage, "the sides take plain damage")
	assert_true(cannon.damage_against(brute, Vector2.LEFT) < side, "the front takes less")
	assert_gt(cannon.damage_against(brute, Vector2.RIGHT), side, "the rear takes more")
	assert_eq(cannon.damage_against(brute), side, "a blast has no side")


func test_human_tanks_have_no_weak_side() -> void:
	for path in ["light_tank", "heavy_tank", "assault_tank", "scout"]:
		var stats := load("res://data/units/%s.tres" % path) as UnitStats
		assert_eq([stats.front_damage, stats.rear_damage], [1.0, 1.0], path)


func test_impact_shows_the_side() -> void:
	var brute := _unit("res://units/brood/brute.tscn")
	assert_true(Projectile.impact_scale(brute, Vector2.LEFT) < 1.0, "a spark on the shield")
	assert_gt(Projectile.impact_scale(brute, Vector2.RIGHT), 1.0, "a burst on the weak point")
	assert_eq(Projectile.impact_scale(brute, Vector2.UP), 1.0)


func test_marker_merges_and_fades() -> void:
	var marker := track(HitMarker.new()) as HitMarker
	marker.add(Vector2(100, 0))
	marker.add(Vector2(110, 0))
	assert_eq(marker.hits.size(), 1, "one shooter, one arc")
	marker.add(Vector2(0, 400))
	assert_eq(marker.hits.size(), 2)
	marker.fade(HitMarker.LIFETIME * 0.6)
	marker.add(Vector2(0, 400))
	marker.fade(HitMarker.LIFETIME * 0.6)
	assert_eq(marker.hits.size(), 1, "only the renewed one is left")


## A unit outside the tree, with the nodes these checks read.
func _unit(path: String) -> Unit:
	var unit := track((load(path) as PackedScene).instantiate()) as Unit
	unit.hull = unit.get_node("Hull")
	return unit
