class_name Pilot
extends RefCounted
## The weapons station, driving of units, and the camera under a plane.

const SEE := {"scout": 520.0, "striker": 340.0} ## how far the camera of a plane sees
const AIM_TIME := 4.0 ## seconds until the deck gun knows the place
const CAM_WIDE := 48.0
const CAM_NEAR := 6.0

var g: Game
var id := 0 ## the unit that the player drives
var aimed: Ent = null ## the enemy in the crosshair
var steered := 0 ## the missile that follows the crosshair
var _eye := Vector3.ZERO ## smooth place of the camera
var _fresh := true
var _lost := 0.0 ## seconds since the driven unit was lost

# the camera under a plane
var spotting := false
var spot_fov := CAM_WIDE
var spot_aim := 0.0
var spot_dist := 0.0
var track := 0
var _cand := 0
var _cand_t := 0.0
var _break := Vector2.ZERO
var _orbit_in := 0.0


func _init(game: Game) -> void:
	g = game


func reset() -> void:
	id = 0
	aimed = null
	steered = 0
	spotting = false
	track = 0


func driven() -> Ent:
	return g.sim.ent(id) if id and g.mode == "vehicles" else null


# ---------- start and stop ----------

## False: there is nothing to drive.
func start(mode: String, _old: String) -> bool:
	_fresh = true
	aimed = null
	var c := g.sim.carrier(0)
	if mode == "weapons":
		g.sim.take_hand(c)
		g.yaw = c.ta
		g.pitch = -0.04
	elif mode == "vehicles":
		var u := g.sim.ent(id)
		if u == null or u.aboard:
			id = 0
			next(true)
		else:
			_take(u)
		if id == 0:
			g.ui.toast("No vehicles are outside. Select units on the map and right click a place to send them.", "warn")
			g.audio.ui("no")
			return false
	return true


func leave(mode: String) -> void:
	if g.sim == null:
		return
	if mode == "weapons":
		g.sim.free_hand(g.sim.carrier(0))
	elif mode == "vehicles":
		_free()
	aimed = null


func _free() -> void:
	var u := g.sim.ent(id)
	if u:
		if u.hand != null:
			g.sim.free_hand(u)
		g.world.set_hidden(u.id, false)
	spotting = false
	track = 0


func list() -> Array[Ent]:
	var out: Array[Ent] = []
	for u in g.sim.units:
		if u.side == 0 and u.type not in ["carrier", "barge", "robot"] and not u.aboard and not u.below:
			out.append(u)
	# those in the field first: they are the ones with something to do
	out.sort_custom(func(a: Ent, b: Ent) -> bool: return a.id < b.id if a.deck == b.deck else not a.deck)
	return out


func next(quiet := false) -> void:
	var l := list()
	if l.is_empty():
		return
	var at := -1
	for i in l.size():
		if l[i].id == id:
			at = i
	take(l[(at + 1) % l.size()])
	if not quiet:
		g.audio.ui("click")


func take(u: Ent) -> bool:
	if u.aboard:
		g.ui.toast("This unit is still inside the carrier. Right click a place on the map to send it.", "warn")
		return false
	_free()
	id = u.id
	if g.mode == "vehicles" or g._next == "vehicles" or not g._next:
		_take(u)
	return id != 0


func _take(u: Ent) -> void:
	id = u.id
	_fresh = true
	g.yaw = u.ta if u.type == "tank" else u.a
	g.pitch = -0.14
	var why := g.sim.take_hand(u)
	if why != "":
		g.ui.toast(why, "info")


# ---------- keys ----------

func key(act: String) -> bool:
	match act:
		"missile":
			if g.mode == "map":
				g.ui.arm_missile()
			elif g.mode == "vehicles" and not spotting and aimed == null:
				g.ui.result("Point at an enemy first.")
			elif g.mode in ["weapons", "vehicles"]:
				_missile()
			else:
				g.ui.result(Keys.fill("Fire missiles from the weapons station ({to_weapons}) or the map ({to_map})."))
			return true
		"home":
			if g.mode == "map":
				g.ui.come_back()
				return true
			if g.mode == "vehicles":
				var u := driven()
				if u:
					var c := g.sim.carrier(0)
					var l: Array[Ent] = [u]
					if g.ui.result(g.sim.command(0, l, c.x, c.z, c)):
						g.ui.toast("%s returns to the carrier." % Ui.title(u), "info")
				return true
		"torpedo":
			g.ui.result(g.sim.fire_torp(0, g.yaw) if g.mode == "weapons" else Keys.fill("Fire torpedoes from the weapons station ({to_weapons})."))
			return true
		"forward", "left", "back", "right": # after "send it home", a key takes the control again
			if g.mode == "vehicles" and not spotting:
				var u := driven()
				if u and u.hand == null and not (u.app == 2 and not u.deck) and u.ph == "":
					g.yaw = u.a if u.flies else g.yaw
					g.sim.take_hand(u)
				return u != null
	return false


## Decoys against missiles, and a noisemaker against torpedoes.
func defend() -> void:
	var c := g.sim.carrier(0)
	var torp := false
	for t in g.sim.torps:
		torp = torp or t.side == 1 and t.dist_to(c) < 500.0
	var ok := false
	if torp:
		ok = g.sim.drop_noise(0)
	var missile := false
	for m in g.sim.missiles:
		missile = missile or m.side == 1
	if missile or not torp:
		ok = g.sim.decoys(0) or ok
	g.ui.result("" if ok else "No decoys now. The ship makes new ones.")


func _missile() -> void:
	var why := ""
	if aimed:
		why = g.sim.fire_missile(0, aimed.id)
		steered = 0
	else:
		var p = _cross_point(1290.0)
		if p == null:
			why = "Point at an enemy, the sea or the land."
		else:
			why = g.sim.steer_missile(0, p.x, p.y, true)
			if why == "":
				steered = g.sim.missiles[-1].id
	if g.ui.result(why):
		g.ui.toast("Missile away." if steered == 0 else "Missile away. It follows your crosshair.", "info")


## The place under the crosshair, at most `far` from the carrier
func _cross_point(far: float) -> Variant:
	var o := g.cam.global_position
	var p = g.ground_ray(o, -g.cam.global_basis.z, far * 1.5)
	var c := g.sim.carrier(0)
	var here := Vector2(c.x, c.z)
	if p == null:
		return here + Vector2(cos(g.yaw), sin(g.yaw)) * far
	return here + (p - here).limit_length(far)


func click() -> void:
	if g.mode == "vehicles" and spotting:
		if track == 0:
			g.ui.result("Look at an enemy first.")
		elif spot_aim < 1.0:
			g.ui.result("Not ready. Keep the camera on the target.")
		elif g.ui.result(g.sim.spot_fire(0, track)):
			g.ui.toast("The deck gun fires at the target.", "info")


func wheel(by: float) -> void:
	if spotting:
		spot_fov = clampf(spot_fov * (0.86 if by > 0 else 1.16), CAM_NEAR, CAM_WIDE)


## The right mouse button. True: it is used up, no normal zoom.
func second_button() -> bool:
	var u := driven()
	if u == null or not SEE.has(u.type) or u.deck:
		return false
	spotting = not spotting
	_fresh = true
	track = 0
	spot_aim = 0.0
	spot_fov = CAM_WIDE
	if spotting:
		g.sim.free_hand(u)
		var l: Array[Ent] = [u]
		g.sim.order(l, {"t": "move", "x": u.x + cos(u.a) * 160.0, "z": u.z + sin(u.a) * 160.0, "ring": 160.0})
		g.pitch = -0.35
		g.audio.ui("ready")
	else:
		g.world.set_hidden(u.id, false)
		g.yaw = u.a
		g.pitch = -0.14
		g.sim.take_hand(u)
		g.audio.ui("switch")
	return true


## A turn of the mouse. True: the pilot uses it, not the normal view.
func look(d: Vector2) -> bool:
	if not spotting or track == 0:
		return false
	_break += d # a strong move of the mouse breaks the track
	if _break.length() > deg_to_rad(g.cam.fov) * 0.13 + 0.012:
		track = 0
		_cand_t = -0.7
	return true


# ---------- each picture ----------

func control(dt: float) -> void:
	if g._next != "" or dt <= 0.0:
		return
	var c := g.sim.carrier(0)
	if g.mode == "weapons":
		if c.hand == null:
			g.sim.take_hand(c)
		c.hand.aim = g.yaw
		c.hand.fire = g.firing()
	elif g.mode == "vehicles":
		var u := driven()
		if u == null: # it is lost: look at the place for a moment, then take the next one
			_lost += dt
			if _lost < 1.8:
				return
			_lost = 0.0
			id = 0
			next(true)
			if id == 0:
				g.ui.toast("No vehicles are left outside.", "info")
				g.enter("bridge")
			return
		if spotting:
			if u.deck or u.back:
				g.ui.toast("The plane flies home. The camera is off.", "warn")
				g.world.set_hidden(u.id, false)
				spotting = false
			else:
				_spot(u, dt)
		elif u.hand != null:
			_drive(u)
	if steered:
		var m := g.sim.ent(steered)
		if m == null:
			steered = 0
		elif m.goal != null and (g.mode == "weapons" or spotting):
			var p = _cross_point(1290.0)
			if p != null:
				m.goal = p


func _drive(u: Ent) -> void:
	var k := g.keys()
	var h: Dictionary = u.hand
	h.fire = g.firing()
	h.aim = g.yaw
	if not u.flies:
		h.gas = k.y if k.y > 0.0 else k.y * 0.5
		h.rudder = k.x
		return
	h.gas = k.y
	if u.deck or u.lock:
		h.steer_to = u.a
		h.climb = 0.0
		return
	if u.type == "lifter": # W = fly, S = go down, nothing = stand in the air
		h.gas = 1.0 if k.y > 0.0 else -1.0
		h.climb = -1.0 if k.y < 0.0 else clampf((g.pitch + 0.14) * 2.6, -1.0, 1.0) if k.y > 0.0 else 0.0
	else:
		h.climb = clampf((g.pitch + 0.14) * 2.6, -1.0, 1.0)
	h.steer_to = wrapf(g.yaw + k.x * 0.7, -PI, PI)


## Returns the field of view that this view wants, or 0.
func camera(dt: float) -> float:
	var c := g.sim.carrier(0)
	if g.mode == "weapons" or g.mode == "pause" and g._paused_mode == "weapons":
		var gun := g.world.gun_pos(c.id).origin
		var f := Vector3(cos(g.yaw), 0, sin(g.yaw))
		g.cam.global_position = gun + Vector3.UP * 7.5 - f * 13.0
		g.cam.global_basis = Game._look(g.yaw, g.pitch)
		_find_aim(c, c.spec.range * 1.15 + 900.0)
		return 17.0 if g.zoomed else 0.0
	var u := g.sim.ent(id)
	if u == null:
		return 0.0
	var x := g.world.view_pos(u.id)
	if spotting:
		g.world.set_hidden(u.id, true)
		g.cam.global_position = x.origin + Vector3.DOWN * 1.5
		g.cam.global_basis = Game._look(g.yaw, g.pitch)
		return spot_fov
	if u.lock or u.hand == null: # the unit works alone: the view turns with it slowly
		if u.flies:
			g.yaw = lerp_angle(g.yaw, u.a, 1.0 - exp(-dt * 1.5))
	var back := 21.0 if u.flies else 14.0 if u.type == "tank" else 24.0
	var up := 5.0 if u.flies else 4.6 if u.type == "tank" else 8.0
	if g.zoomed:
		back *= 0.75
	var p := clampf(g.pitch, -1.1, 0.7)
	var look := Game._look(g.yaw, p)
	# the middle is smooth, so that bumps and the steps of the rules do not shake the picture
	_eye = x.origin if _fresh or _eye.distance_to(x.origin) > 60.0 else _eye.lerp(x.origin, 1.0 - exp(-dt * 22.0))
	_fresh = false
	var at := _eye + Vector3.UP * up + look.z * back
	at.y = maxf(at.y, g.world.ground_y(at.x, at.z) + 1.8)
	g.cam.global_transform = Transform3D(look, at)
	_find_aim(u, maxf(u.spec.range * 1.4, 160.0))
	return 26.0 if g.zoomed else 0.0


## The enemy nearest to the middle of the picture
func _find_aim(from: Ent, far: float) -> void:
	aimed = null
	var least := 0.05 * g.cam.fov / 62.0
	for l: Array in [g.sim.foe_units(0), g.sim.foe_buildings(0)]:
		for e: Ent in l:
			if e.deck or e.hp <= 0.0 or e.dist_to(from) > far or not (g.sim.visible(e) or e.kind == "building" and e.known):
				continue
			var off := _off(e) - atan2(e.r, e.dist_to(from)) * 0.7
			if off < least:
				least = off
				aimed = e


func _off(e: Ent) -> float:
	var p := _middle(e) - g.cam.global_position
	return p.angle_to(-g.cam.global_basis.z)


func _middle(e: Ent) -> Vector3:
	var x := g.world.view_pos(e.id).origin
	return x + Vector3.UP * (7.0 if e.kind == "building" else 12.0 if e.type == "carrier" else 1.5)


# ---------- the camera under a plane ----------

func _spot(u: Ent, dt: float) -> void:
	aimed = null
	var far: float = SEE[u.type] * g.sim.weather().sight
	var eye := g.cam.global_position
	var e := g.sim.ent(track) if track else null
	if e and (e.hp <= 0.0 or e.dist_to(u) > far * 1.05 or not _clear(eye, _middle(e))):
		e = null
	if track and e == null:
		track = 0
	if e:
		_break *= exp(-dt * 3.5)
		var d := _middle(e) - eye
		g.yaw = atan2(d.z, d.x) + _break.x
		g.pitch = atan2(d.y, Vector2(d.x, d.z).length()) - _break.y
		spot_dist = e.dist_to(u)
		spot_aim = minf(1.0, spot_aim + dt * g.speed / AIM_TIME)
		SpotRules.mark(g.sim, e.id)
		aimed = e
	else:
		spot_aim = maxf(0.0, spot_aim - dt)
		var best := 0
		var least := deg_to_rad(g.cam.fov) * 0.05 + 0.006
		for l: Array in [g.sim.foe_units(0), g.sim.foe_buildings(0)]:
			for o: Ent in l:
				if o.deck or o.hp <= 0.0 or o.flies or o.dist_to(u) > far:
					continue
				var off := _off(o)
				if off < deg_to_rad(g.cam.fov) * 0.6 and _clear(eye, _middle(o)):
					if o.kind == "building":
						o.known = true
					else:
						SpotRules.mark(g.sim, o.id)
				if off - atan2(o.r, o.dist_to(u)) < least:
					least = off
					best = o.id
		_cand_t = _cand_t + dt if best and best == _cand else minf(_cand_t, 0.0) + dt if _cand_t < 0.0 else 0.0
		_cand = best
		if best and _cand_t > 0.3:
			track = best
			_break = Vector2.ZERO
			spot_aim = 0.0
			g.audio.ui("switch")
		var p = g.ground_ray(eye, -g.cam.global_basis.z, 900.0)
		spot_dist = Vector2(eye.x, eye.z).distance_to(p) if p != null else 0.0
	# the plane flies circles around the place that the player watches
	_orbit_in -= dt
	if _orbit_in < 0.0:
		_orbit_in = 1.5
		var p = Vector2(e.x, e.z) if e else g.ground_ray(eye, -g.cam.global_basis.z, 700.0)
		if p != null and Vector2(u.order.get("x", 0.0), u.order.get("z", 0.0)).distance_to(p) > 40.0:
			var l: Array[Ent] = [u]
			g.sim.order(l, {"t": "move", "x": p.x, "z": p.y, "ring": 160.0})


func _clear(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 14.0)
	for i in range(1, n - 1):
		var p := a.lerp(b, float(i) / n)
		if p.y < g.world.ground_y(p.x, p.z) - 0.5:
			return false
	return true


func spot_view() -> Variant:
	if not spotting or g.mode != "vehicles":
		return null
	var words := ""
	var c := g.sim.carrier(0)
	var e := g.sim.ent(track) if track else null
	if e:
		if g.sim.shielded(e):
			words = "Shield. Take Kettle first"
		elif e.dist_to(c) > SpotRules.RANGE:
			words = "Too far for the deck gun: %d of %d m" % [e.dist_to(c), SpotRules.RANGE]
		elif c.gun_load > 0.0:
			words = "The deck gun loads: %d s" % ceili(c.gun_load)
	return {"zoom": tan(deg_to_rad(CAM_WIDE / 2)) / tan(deg_to_rad(g.cam.fov / 2)), "aim": spot_aim, "target": e, "dist": spot_dist, "text": words}


func event(_e: Dictionary) -> void:
	pass
