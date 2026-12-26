class_name FieldModels
extends RefCounted
## The trench with its soldiers and the houses that people build on the islands. +x is the direction that they face.

const EARTH := 0x6b6040
const EARTH_TOP := 0x7d6a4c
const FLOOR := 0x3a3026
const BAG := 0xa89a77
const PLANK := 0x7a5f42
const WALLS := [0xb9a98a, 0x9c7f63, 0xa9b3b0]
const ROOFS := [0x7d3f31, 0x4c5a5e, 0x5b534c]


static func trench(side: int) -> Dictionary:
	var k := Kit.new()
	k.box(4.2, 1.2, 23.2, 0, -1.05, 0, FLOOR)
	# walls of earth: the high one looks to the enemy
	k.wedge([1.2, 7.4, -14.0, 14.0], -1.9, [1.5, 2.6, -11.6, 11.6], 1.15, EARTH, EARTH_TOP)
	k.wedge([-6.6, -1.2, -14.0, 14.0], -1.9, [-2.4, -1.5, -11.4, 11.4], 0.75, EARTH, EARTH_TOP)
	for s: float in [-1.0, 1.0]:
		k.wedge([-3.0, 3.0, s * 13.6 - 2.2, s * 13.6 + 2.2], -1.9, [-1.4, 1.4, s * 11.7 - 0.3, s * 11.7 + 0.3], 0.9, EARTH, EARTH_TOP)
		k.box(1.5, 1.0, 0.7, 0.75, 0.1, s * 4.6, EARTH) # short walls inside, against splinters
	for i in 15: # planks on the floor and posts
		k.box(1.9, 0.1, 1.2, -0.25, 0.15, -11.0 + i * 1.57, PLANK, 0.04 * (i % 3 - 1))
		if i % 2 == 0:
			k.beam(Vector3(1.35, 0.0, -11.0 + i * 1.57), Vector3(1.35, 1.35, -11.0 + i * 1.57), 0.16, 0x5b4632)
	for i in 17: # sandbags, with gaps for the guns
		var z := -11.2 + i * 1.4
		if i in [3, 7, 9, 13]:
			continue
		k.box(0.8, 0.42, 1.3, 1.95 + 0.05 * (i % 2), 1.1, z, BAG, 0.06 * (i % 3 - 1), 0, 0.12)
		if i % 3 != 1:
			k.box(0.7, 0.38, 1.1, 1.95, 1.5, z + 0.5, 0x9b8d6b, -0.05, 0, 0.12)
	for i in 5:
		_soldier(k, side, 0.55 - 0.15 * (i % 2), 0.2, [-7.0, -1.4, 1.4, 7.0, 10.0][i], i)
	# the heavy gun in the middle
	k.box(0.5, 0.4, 0.9, 2.0, 1.12, 0.0, Models.DARK, 0, 0, 0.06)
	k.tube(0.09, 2.0, 2.9, 1.62, 0.0, Models.BLACK)
	k.box(0.8, 0.28, 0.24, 1.8, 1.5, 0.0, Models.BLACK)
	k.box(0.8, 0.5, 0.5, -0.9, 0.2, 4.0, 0x5f6a4a, 0.1, 0, 0.05)
	k.box(0.8, 0.5, 0.5, -0.9, 0.2, -9.6, 0x5f6a4a, -0.2, 0, 0.05)
	# wire in front
	for i in 9:
		var z := -11.0 + i * 2.75
		k.beam(Vector3(7.0, -1.6, z - 0.4), Vector3(7.6, 0.45, z + 0.4), 0.09, Models.DARK)
		k.beam(Vector3(7.6, -1.6, z - 0.4), Vector3(7.0, 0.45, z + 0.4), 0.09, Models.DARK)
		if i < 8:
			k.beam(Vector3(7.3, 0.25, z), Vector3(7.3, 0.2, z + 2.75), 0.06, 0x6a6f72)
			k.beam(Vector3(7.3, -0.15, z), Vector3(7.3, -0.2, z + 2.75), 0.06, 0x6a6f72)
	k.beam(Vector3(-1.9, 0, -11.3), Vector3(-1.9, 4.2, -11.3), 0.1, Models.BLACK)
	k.box(1.3, 0.8, 0.06, -2.6, 3.35, -11.3, Models.MARK[side])
	return {"body": k, "gun_y": 1.7, "muzzle": 2.6}


static func _soldier(k: Kit, side: int, x: float, y: float, z: float, i: int) -> void:
	var cloth: int = 0x5a4038 if side == 1 else 0x4f5a4a
	k.box(0.4, 0.8, 0.5, x, y, z, 0x3a3d38)
	k.box(0.42, 0.62, 0.62, x + 0.06, y + 0.8, z, cloth, 0, -0.1, 0.06)
	k.box(0.3, 0.3, 0.3, x + 0.12, y + 1.44, z, 0xb98a66)
	k.box(0.46, 0.2, 0.46, x + 0.1, y + 1.64, z, 0x3f4a3c if side != 1 else 0x3b2f2d, 0, 0, 0.08)
	k.box(0.2, 0.1, 0.48, x - 0.02, y + 1.3, z, Models.MARK[side])
	k.box(0.75, 0.16, 0.16, x + 0.45, y + 1.2, z - 0.24, cloth, 0.25)
	k.box(0.6, 0.16, 0.16, x + 0.4, y + 1.2, z + 0.24, cloth, -0.2)
	k.tube(0.05, 1.5, x + 0.95, y + 1.36, z - 0.05 * (i % 2), Models.BLACK)


## look: "0" to "2"
static func house(side: int, look: String) -> Dictionary:
	var n := int(look) % 3
	var wall: int = WALLS[n]
	var roof: int = ROOFS[n]
	var k := Kit.new()
	var w: float = [3.6, 3.2, 4.0][n]
	var d: float = [2.9, 2.6, 2.5][n]
	var h: float = [2.7, 4.6, 2.6][n]
	k.box(w * 2 + 0.5, 2.6, d * 2 + 0.5, 0, -2.2, 0, 0x77756c)
	k.box(w * 2, h, d * 2, 0, 0.4, 0, wall)
	# the roof: along x
	var y := 0.4 + h
	k.wedge([-w - 0.45, w + 0.45, -d - 0.55, d + 0.55], y, [-w - 0.45, w + 0.45, -0.08, 0.08], y + 2.0, roof)
	k.box(w * 2 + 1.0, 0.14, d * 2 + 1.2, 0, y - 0.1, 0, 0x4a4038)
	k.box(0.8, 2.6, 0.8, -w * 0.5, y + 0.6, d * 0.45, 0x8a4b3a)
	k.box(1.0, 0.2, 1.0, -w * 0.5, y + 3.2, d * 0.45, Models.DARK)
	# door, windows with light, steps
	k.box(0.14, 2.0, 1.1, w, 0.4, 0.0, [Models.ORANGE, 0xb02a24, 0xd0b440][side])
	k.box(1.4, 0.3, 1.8, w + 0.6, 0.0, 0.0, 0x77756c)
	for s: float in [-1.0, 1.0]:
		k.box(0.12, 0.9, 0.9, w, 1.2, s * d * 0.62, Models.WARM, 0, 0, 0, 0.5)
		for x: float in [-w * 0.55, w * 0.45]:
			for f in (2 if n == 1 else 1):
				k.box(1.1, 0.95, 0.12, x, 1.2 + f * 2.3, s * d, Models.WARM, 0, 0, 0, 0.5)
				k.box(1.4, 0.14, 0.3, x, 1.05 + f * 2.3, s * (d + 0.1), Models.WHITE)
	if n != 1: # a porch
		k.box(1.9, 0.14, d * 1.7, w + 0.95, 2.55, 0, roof, 0, -0.12)
		for s: float in [-1.0, 1.0]:
			k.beam(Vector3(w + 1.7, 0, s * d * 0.75), Vector3(w + 1.7, 2.5, s * d * 0.75), 0.14, PLANK)
	else:
		k.beam(Vector3(w, 5.6, -1.2), Vector3(w + 1.5, 6.1, -1.2), 0.08, Models.DARK)
		k.box(0.9, 0.7, 0.05, w + 0.95, 5.3, -1.2, Models.MARK[side])
	# things in the yard: washing on a line, wood, a barrel
	k.beam(Vector3(-3.0, 0, d + 2.2), Vector3(-3.0, 2.0, d + 2.2), 0.1, PLANK)
	k.beam(Vector3(1.6, 0, d + 2.2), Vector3(1.6, 2.0, d + 2.2), 0.1, PLANK)
	k.beam(Vector3(-3.0, 1.9, d + 2.2), Vector3(1.6, 1.9, d + 2.2), 0.04, Models.WHITE)
	for i in 4:
		k.box(0.7, 0.85, 0.04, -2.4 + i * 1.05, 1.02, d + 2.2, [0xd9d4c4, 0x6f8fa3, 0xb5654a, 0xd9c06a][(i + n) % 4])
	k.box(0.7, 0.9, 2.2, -w - 0.5, 0, -0.4, 0x8d6b48)
	k.cyl(0.4, 0.4, 1.0, w - 0.6, 0, -d - 0.7, 0x5d7280, 8)
	return {"body": k}
