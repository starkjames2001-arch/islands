class_name TestLift
extends RefCounted
## The lift of the ship: every door can be reached, and it brings the player nearer to every room.

var t: Object


func test_lift() -> void:
	for i in ShipLift.STOPS.size():
		var s: Array = ShipLift.STOPS[i]
		t.check(ShipWalk.clear(s[3]), "%s: free place in front of the door" % s[0])
		t.check(ShipPlan.POINTS.has(s[2]) and absf(ShipPlan.POINTS[s[2]].y - s[3].y) < 0.01, "%s: point on the same floor" % s[0])
		t.check(ShipWalk.line_free(s[3], ShipPlan.POINTS[s[2]]), "%s: from the door into the ship" % s[0])
		t.same(ShipLift.facing(s[3], Vector2.from_angle(s[4])), i, "%s: E works here" % s[0])
		t.same(ShipLift.facing(s[3], Vector2.from_angle(ShipLift.out(i))), -1, "%s: not when he looks away" % s[0])
		for k in ShipLift.STOPS.size():
			t.check(ShipLift.seconds(i, k) < 3.5, "a ride is short")
	for id: String in ShipPlan.PLACES:
		var far: float = ShipLift.best(ShipPlan.PLACES[id]["in"])[1]
		t.check(far < 50.0, "%s: %d m from the lift" % [id, far])
