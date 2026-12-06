@tool
class_name AimMath
## Pure aiming helpers (no scene access) so they are easy to test.


## Point where a projectile fired now from `origin` at `speed` meets a target
## moving at constant velocity. Returns `target_pos` when no solution exists.
static func intercept_point(origin: Vector2, target_pos: Vector2, target_vel: Vector2, speed: float) -> Vector2:
	var to_target := target_pos - origin
	# |to_target + v*t| = speed*t  ->  a*t² + b*t + c = 0
	var a := target_vel.dot(target_vel) - speed * speed
	var b := 2.0 * to_target.dot(target_vel)
	var c := to_target.dot(to_target)
	var t := -1.0
	if absf(a) < 0.0001:
		if absf(b) > 0.0001:
			t = -c / b
	else:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var root := sqrt(disc)
			var t1 := (-b - root) / (2.0 * a)
			var t2 := (-b + root) / (2.0 * a)
			if t1 > 0.0 and t2 > 0.0:
				t = minf(t1, t2)
			else:
				t = maxf(t1, t2)
	if t <= 0.0:
		return target_pos
	return target_pos + target_vel * t
