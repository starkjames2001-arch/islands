class_name ShipFigure
extends Node3D
## One person on the ship: a low-poly body with a skeleton, one mesh and one draw call. The feet stand at the origin, the face looks to +x.
## All movement is made here from numbers: a pose is 9 vectors, legs and arms find their angles from the places of the feet and the hands.
## ShipPeople sets `act`, `speed`, `slope`, `look` and calls animate().

enum {ROOT, PELVIS, CHEST, HEAD, EYES, MOUTH, ARM_L, HAND_L, ARM_R, HAND_R, LEG_L, SHIN_L, FOOT_L, LEG_R, SHIN_R, FOOT_R,
	HAT, TANK, HORN, MUG, WRENCH, RAG, PAD, SHELL, RIFLE, HELMET, MASK, TORCH, HAMMER, TAPE, PLAN, BOX, SHEET, BONES}
const PARENT := [-1, ROOT, PELVIS, CHEST, HEAD, HEAD, CHEST, ARM_L, CHEST, ARM_R, PELVIS, LEG_L, SHIN_L, PELVIS, LEG_R, SHIN_R,
	HEAD, HAND_L, HAND_R, HAND_R, HAND_R, HAND_R, HAND_L, CHEST, CHEST, HAND_L, HEAD, HAND_R, HAND_R, HAND_L, CHEST, CHEST, CHEST]
## The joints of a person who stands straight, 1.75 m high
const JOINT: Array[Vector3] = [Vector3(0, 0, 0), Vector3(0, 0.88, 0), Vector3(0, 0.97, 0), Vector3(0, 1.41, 0), Vector3(0.13, 1.56, 0), Vector3(0.13, 1.475, 0),
	Vector3(0, 1.34, -0.235), Vector3(0, 1.06, -0.235), Vector3(0, 1.34, 0.235), Vector3(0, 1.06, 0.235),
	Vector3(0, 0.88, -0.1), Vector3(0, 0.48, -0.1), Vector3(0, 0.08, -0.1), Vector3(0, 0.88, 0.1), Vector3(0, 0.48, 0.1), Vector3(0, 0.08, 0.1),
	Vector3(0, 1.66, 0), Vector3(0, 0.78, -0.235), Vector3(0, 0.78, 0.235), Vector3(0, 0.78, 0.235), Vector3(0, 0.78, 0.235), Vector3(0, 0.78, 0.235),
	Vector3(0, 0.78, -0.235), Vector3(0.36, 1.12, 0), Vector3(-0.2, 1.18, 0), Vector3(0, 0.78, -0.235),
	Vector3(0, 1.66, 0), Vector3(0, 0.78, 0.235), Vector3(0, 0.78, 0.235), Vector3(0, 0.78, -0.235), Vector3(0.4, 1.16, 0), Vector3(0.38, 1.05, 0), Vector3(0.34, 1.1, 0)]
const LEG := 0.4 ## upper and lower part of the leg are the same, so the angles are simple
const ARM := 0.28
const FAR := 1e-4

# the vectors of a pose. Places are for a body that stands at the origin
enum {P_PELVIS, P_ROOT, P_CHEST, P_HEAD, P_HAND_L, P_HAND_R, P_FOOT_L, P_FOOT_R, P_TURN, P_SIZE}
# P_PELVIS place. P_ROOT: x, y, and the angle of the whole body (lying). P_CHEST and P_HEAD: angles to the side, turn, back.
# P_FOOT: x, y, how far out. P_TURN: angle of the left foot, of the right foot, how far the elbows are out

## The things in the hands for each act
const HOLDS := {"wipe": [RAG], "wrench": [WRENCH], "pad": [PAD], "drink": [MUG], "eat": [MUG], "spray": [TANK, HORN], "extinguisher": [TANK, HORN], "shell": [SHELL], "load": [SHELL],
	"helmet": [HELMET], "weld": [MASK, TORCH], "weld_low": [MASK, TORCH], "hammer": [HAMMER], "measure": [TAPE], "plan": [PLAN], "box": [BOX], "sheet": [SHEET]}
const LOADS := ["box", "sheet"] ## these stay in the hands of a person who stops
const SITS := ["sit", "eat", "type", "doze"]
const LIES := ["lie", "sleep", "down"]

var act := "stand": set = _set_act
var speed := 0.0 ## metres each second over the floor
var slope := 0.0 ## stairs: metres up for each metre forward
var limp := false
var load := "" ## what a walking person carries: "" extinguisher shell man box sheet
var look := Vector2.ZERO ## the head turns there: to the side, up
var watch := false ## look is a real target. False: the eyes go around alone
var talking := false
var bed := 0.55 ## heights of the bed and the seat
var seat := 0.46
var job := ""
var tall := 1.0
var clock := 0.0

var _bones := Skeleton3D.new()
var _body := MeshInstance3D.new()
var _now := PackedVector3Array()
var _from := PackedVector3Array()
var _want := PackedVector3Array()
var _mix := 1.0
var _mix_time := 0.3
var _step := 0.0 ## part of one double step, 0 to 1
var _moves := false
var _t := 0.0 ## time in this act
var _seed := 0.0
var _head := Vector2.ZERO
var _glance := Vector2.ZERO
var _glance_in := 0.0
var _blink := 2.0
var _shut := false
var _shown := {}
var _hat := true
var _rifle := -1

static var _skin: Skin
static var _meshes := {}


func _init() -> void:
	for a: PackedVector3Array in [_now, _from, _want]:
		a.resize(P_SIZE)
	_now.resize(P_SIZE)
	_from.resize(P_SIZE)
	_want.resize(P_SIZE)
	add_child(_bones)
	for i in BONES:
		_bones.add_bone(str(i))
		if PARENT[i] >= 0:
			_bones.set_bone_parent(i, PARENT[i])
		_bones.set_bone_rest(i, Transform3D(Basis(), JOINT[i] - (JOINT[PARENT[i]] if PARENT[i] >= 0 else Vector3.ZERO)))
	_bones.reset_bone_poses()
	if _skin == null:
		_skin = Skin.new()
		for i in BONES:
			_skin.add_bind(i, Transform3D(Basis(), -JOINT[i]))
	_body.skin = _skin
	_body.material_override = Models.material()
	_bones.add_child(_body)
	_body.skeleton = NodePath("..")


## The same person looks always the same, and like the picture in the crew screen.
func setup(p: Person) -> void:
	job = p.job
	var n := p.id * 7 + p.name.length()
	_seed = fposmod(n * 0.618, 1.0) * 20.0
	clock = _seed
	tall = 0.955 + fposmod(n * 0.37, 1.0) * 0.09
	_bones.scale = Vector3(1, 1, 1) * tall
	_body.mesh = _mesh(p.job, n)
	_bones.set_bone_pose_scale(HEAD, Vector3.ONE * 1.1)
	for b in range(TANK, BONES):
		_show(b, false)
	_show(RIFLE, job == "soldier")
	_rifle = -1
	_pose(_want)
	_mix = 1.0
	_blend()
	_apply()


func _set_act(a: String) -> void:
	if a == act:
		return
	_start_mix(0.7 if a in SITS or a in LIES or act in SITS or act in LIES else 0.35)
	act = a
	_t = 0.0


func _start_mix(time: float) -> void:
	for i in P_SIZE:
		_from[i] = _now[i]
	_mix = 0.0
	_mix_time = time


## No soft change: the person was not in the picture.
func cut() -> void:
	_mix = 1.0


## dt: time since the last call. Far people get fewer calls with a longer dt.
func animate(dt: float) -> void:
	clock += dt
	_t += dt
	var moves := speed > 0.12
	if moves != _moves:
		_moves = moves
		_start_mix(0.22)
	if moves:
		_step = fposmod(_step + speed * dt / _cycle(), 1.0)
	_mix = minf(1.0, _mix + dt / _mix_time)
	_pose(_want)
	_turn_head(dt)
	_blend()
	_apply()
	_hold()
	_face(dt)


## Metres of one double step
func _cycle() -> float:
	var c := clampf(0.5 + speed * 0.55, 0.7, 1.5) if speed < 2.4 else 0.75 + speed * 0.5
	if limp:
		c *= 0.75
	return c * tall / (1.0 + absf(slope) * 0.6)


# ---------- poses ----------

func _pose(w: PackedVector3Array) -> void:
	var b := sin(clock * 1.5) # breath
	var s := sin(clock * 0.37) # weight from one leg to the other
	w[P_ROOT] = Vector3.ZERO
	w[P_PELVIS] = Vector3(0, 0.866 + b * 0.002, s * 0.028)
	w[P_CHEST] = Vector3(-s * 0.03, 0, -0.015 + b * 0.012)
	w[P_HEAD] = Vector3(s * 0.02, 0, 0)
	w[P_HAND_L] = Vector3(0.05, 0.79 + b * 0.004, -0.275)
	w[P_HAND_R] = Vector3(0.05, 0.79 + b * 0.004, 0.275)
	w[P_FOOT_L] = Vector3(0.02, 0, 0.03)
	w[P_FOOT_R] = Vector3(-0.03, 0, 0.03)
	w[P_TURN] = Vector3(0, 0, 0.25)
	if _moves:
		_walk(w)
		return
	var t := _t
	match act:
		"fold":
			w[P_HAND_L] = Vector3(0.23, 1.17 + b * 0.006, 0.09)
			w[P_HAND_R] = Vector3(0.25, 1.12 + b * 0.006, -0.1)
			w[P_TURN].z = 0.7
		"hips":
			w[P_HAND_L] = Vector3(0.06, 0.97, -0.21)
			w[P_HAND_R] = Vector3(0.06, 0.97, 0.21)
			w[P_TURN].z = 2.5
		"behind":
			w[P_HAND_L] = Vector3(-0.17, 0.92, -0.05)
			w[P_HAND_R] = Vector3(-0.19, 0.95, 0.04)
			w[P_TURN].z = 1.2
			w[P_CHEST].z += 0.05
		"wipe":
			var r := sin(t * 7.0) * 0.05
			w[P_HAND_L] = Vector3(0.27, 1.07 - r * 0.4, -0.04 - r * 0.6)
			w[P_HAND_R] = Vector3(0.28 + r * 0.3, 1.1 + r, 0.05 + r * 0.6)
			w[P_HEAD].z = -0.32
			w[P_TURN].z = 0.6
		"gauge":
			var tap := maxf(0.0, sin(t * 2.6)) * maxf(0.0, sin(t * 0.8))
			w[P_CHEST].z = -0.16
			w[P_HAND_L] = Vector3(0.05, 0.98, -0.21)
			w[P_HAND_R] = Vector3(0.44 + tap * 0.05, 1.36 + sin(t * 0.7) * 0.05, 0.1)
			w[P_HEAD].z = 0.04 + sin(t * 0.9) * 0.05
			w[P_FOOT_R].x = 0.1
			w[P_FOOT_L].x = -0.12
		"work": # turns wheels and moves levers
			var k := t * 1.7
			w[P_CHEST] = Vector3(sin(k) * 0.05, sin(k) * 0.12, -0.13)
			w[P_HAND_L] = Vector3(0.42 + cos(k) * 0.04, 1.14 + sin(k) * 0.13, -0.17)
			w[P_HAND_R] = Vector3(0.42 - cos(k) * 0.04, 1.14 - sin(k) * 0.13, 0.17)
			w[P_HEAD].z = -0.14
			w[P_FOOT_R].x = 0.12
			w[P_FOOT_L].x = -0.13
			w[P_PELVIS] = Vector3(0, 0.85, sin(k) * 0.02)
		"wrench": # on one knee
			var pull := smoothstep(0.0, 1.0, absf(fposmod(t * 0.7, 2.0) - 1.0))
			w[P_PELVIS] = Vector3(-0.06, 0.5, 0)
			w[P_FOOT_L] = Vector3(0.24, 0, 0.05)
			w[P_FOOT_R] = Vector3(-0.42, 0.03, 0.03)
			w[P_TURN] = Vector3(0, -0.9, 0.6)
			w[P_CHEST] = Vector3(0, 0.15 - pull * 0.25, -0.3 + pull * 0.08)
			w[P_HAND_L] = Vector3(0.4, 1.02, -0.12)
			w[P_HAND_R] = Vector3(0.42 - pull * 0.12, 1.22 - pull * 0.3, 0.12 + pull * 0.05)
			w[P_HEAD].z = -0.1
		"pad":
			w[P_HAND_L] = Vector3(0.27, 1.13, -0.06)
			w[P_HAND_R] = Vector3(0.3 + sin(t * 9.0) * 0.01, 1.2 + sin(t * 5.0) * 0.012, 0.07 + fposmod(t * 0.25, 1.0) * 0.05)
			w[P_HEAD].z = -0.36 if fposmod(t, 7.0) < 4.5 else 0.05
			w[P_TURN].z = 0.6
		"drink":
			var sip := smoothstep(0.55, 0.8, sin(t * 0.9)) # up to the mouth, and down again
			w[P_HAND_R] = Vector3(0.3 - sip * 0.09, 1.12 + sip * 0.33, 0.12 - sip * 0.08)
			w[P_HEAD].z = sip * 0.2
			w[P_HAND_L] = Vector3(0.04, 0.97, -0.21)
		"look": # a hand over the eyes
			w[P_HAND_R] = Vector3(0.19, 1.62, 0.1)
			w[P_TURN].z = 1.6
			w[P_HAND_L] = Vector3(0.05, 0.97, -0.21)
			w[P_CHEST].y = sin(t * 0.5) * 0.35
			w[P_HEAD] = Vector3(0, sin(t * 0.5 + 0.4) * 0.3, 0.03)
		"talk":
			var g := sin(t * 2.1) * 0.5 + sin(t * 3.7) * 0.5
			w[P_HAND_R] = Vector3(0.3 + g * 0.05, 1.12 + g * 0.09, 0.2 + sin(t * 1.3) * 0.06)
			w[P_HAND_L] = Vector3(0.24, 1.02 + sin(t * 2.6) * 0.06, -0.2) if sin(t * 0.6) > 0.0 else Vector3(0.05, 0.97, -0.21)
			w[P_HEAD] = Vector3(sin(t * 1.7) * 0.05, 0, sin(t * 3.1) * 0.05)
		"listen":
			w[P_HAND_L] = Vector3(0.23, 1.17, 0.09)
			w[P_HAND_R] = Vector3(0.25, 1.12, -0.1)
			w[P_TURN].z = 0.7
			w[P_HEAD].z = -0.1 * maxf(0.0, sin(t * 4.0)) * maxf(0.0, sin(t * 0.7)) # nods
		"salute":
			w[P_HAND_R] = Vector3(0.13, 1.625, 0.16)
			w[P_HAND_L] = Vector3(0.0, 0.79, -0.245)
			w[P_TURN].z = 1.5
			w[P_PELVIS] = Vector3(0, 0.875, 0)
			w[P_CHEST] = Vector3(0, 0, 0.05)
			w[P_HEAD] = Vector3.ZERO
			w[P_FOOT_L] = Vector3.ZERO
			w[P_FOOT_R] = Vector3.ZERO
		"wave":
			w[P_HAND_R] = Vector3(0.1, 1.8, 0.38 + sin(t * 9.0) * 0.1)
			w[P_TURN].z = 1.5
		"sit", "eat", "type", "doze":
			_sit(w, t, b)
		"lie", "sleep", "down", "carried":
			_lie(w, b)
		"spray":
			var shake := sin(t * 17.0) * 0.006
			w[P_PELVIS] = Vector3(0, 0.8, 0)
			w[P_FOOT_L] = Vector3(0.22, 0, 0.06)
			w[P_FOOT_R] = Vector3(-0.24, 0, 0.08)
			w[P_CHEST] = Vector3(0, sin(t * 1.3) * 0.16, -0.14)
			w[P_HAND_L] = Vector3(0.1, 0.84, -0.27)
			w[P_HAND_R] = Vector3(0.4 + shake, 1.1 + shake, 0.1)
			w[P_HEAD].z = -0.08
		"extinguisher":
			_carry(w, "extinguisher")
		"shell":
			_carry(w, "shell")
		"load": # takes the shell, pushes it in, wipes the forehead
			var k := fposmod(t, 4.2) / 4.2
			var in_it := smoothstep(0.3, 0.48, k) * (1.0 - smoothstep(0.62, 0.8, k))
			w[P_CHEST].z = -0.05 - in_it * 0.3
			w[P_PELVIS] = Vector3(in_it * 0.08, 0.84, 0)
			w[P_FOOT_L] = Vector3(0.2, 0, 0.04)
			w[P_FOOT_R] = Vector3(-0.2, 0, 0.06)
			w[P_HAND_L] = Vector3(0.31 + in_it * 0.06, 1.05, -0.16)
			w[P_HAND_R] = Vector3(0.31 + in_it * 0.06, 1.05, 0.16)
			w[P_HEAD].z = 0.05
		"helmet":
			w[P_HAND_L] = Vector3(0.12, 1.04, -0.3)
			w[P_TURN].z = 0.9
		"guard":
			w[P_HAND_L] = Vector3(0.27, 1.12, -0.12)
			w[P_HAND_R] = Vector3(0.2, 0.98, 0.17)
			w[P_FOOT_L] = Vector3(0.03, 0, 0.08)
			w[P_FOOT_R] = Vector3(-0.03, 0, 0.08)
		"aim":
			w[P_CHEST] = Vector3(0, -0.5, -0.06)
			w[P_HEAD] = Vector3(0.1, 0.45, -0.03)
			w[P_HAND_L] = Vector3(0.4, 1.33, 0.02)
			w[P_HAND_R] = Vector3(0.18, 1.3, 0.2)
			w[P_FOOT_L] = Vector3(0.18, 0, 0.08)
			w[P_FOOT_R] = Vector3(-0.2, 0, 0.12)
			w[P_PELVIS] = Vector3(0, 0.84, 0)
		"squat":
			var k := 0.5 - 0.5 * cos(t * 2.6)
			w[P_PELVIS] = Vector3(-0.16 * k, 0.866 - 0.38 * k, 0)
			w[P_CHEST].z = -0.45 * k
			w[P_HAND_L] = Vector3(0.05, 0.8, -0.27).lerp(Vector3(0.45, 1.42, -0.18), k)
			w[P_HAND_R] = Vector3(0.05, 0.8, 0.27).lerp(Vector3(0.45, 1.42, 0.18), k)
			w[P_HEAD].z = 0.3 * k
			w[P_FOOT_L].z = 0.09
			w[P_FOOT_R].z = 0.09
		"jack": # arms and legs out, and back
			var k := 0.5 - 0.5 * cos(t * 6.4)
			w[P_PELVIS] = Vector3(0, 0.83 + 0.05 * absf(sin(t * 6.4)), 0)
			w[P_ROOT].y = 0.06 * absf(sin(t * 6.4))
			w[P_FOOT_L].z = 0.02 + 0.24 * k
			w[P_FOOT_R].z = 0.02 + 0.24 * k
			w[P_HAND_L] = Vector3(0.05, 0.8 + 1.0 * k, -0.28 - 0.42 * sin(k * PI) - 0.0 * k)
			w[P_HAND_R] = Vector3(0.05, 0.8 + 1.0 * k, 0.28 + 0.42 * sin(k * PI))
			w[P_TURN].z = 2.0
		"pushup":
			var k := 0.5 - 0.5 * cos(t * 3.0)
			w[P_ROOT] = Vector3(-0.75, 0.2, -1.32 - 0.13 * k)
			w[P_PELVIS] = Vector3(0, 0.875, 0)
			w[P_HAND_L] = Vector3(0.53 - 0.27 * k, 1.3, -0.3)
			w[P_HAND_R] = Vector3(0.53 - 0.27 * k, 1.3, 0.3)
			w[P_TURN] = Vector3(-0.2, -0.2, 1.5)
			w[P_HEAD].z = 0.35
			w[P_CHEST].z = 0.0
		"climb": # up into a cockpit
			var k := fposmod(t * 1.1, 1.0)
			w[P_HAND_L] = Vector3(0.34, 1.62 - 0.25 * k, -0.2)
			w[P_HAND_R] = Vector3(0.34, 1.62 - 0.25 * fposmod(k + 0.5, 1.0), 0.2)
			w[P_FOOT_L] = Vector3(0.22, 0.3 * sin(k * PI), 0)
			w[P_FOOT_R] = Vector3(0.22, 0.3 * absf(cos(k * PI)), 0)
			w[P_CHEST].z = -0.12
		"man":
			_carry(w, "man")
		"weld", "weld_low":
			var k := sin(t * 0.7)
			w[P_PELVIS] = Vector3(0, 0.84, k * 0.02)
			w[P_FOOT_L] = Vector3(0.2, 0, 0.05)
			w[P_FOOT_R] = Vector3(-0.2, 0, 0.07)
			w[P_CHEST] = Vector3(0, 0.12, -0.2)
			w[P_HAND_R] = Vector3(0.43 + sin(t * 23.0) * 0.003, 1.2 + k * 0.05, 0.05 + sin(t * 0.7 + 1.0) * 0.09)
			w[P_HAND_L] = Vector3(0.36, 1.12 + k * 0.04, -0.12)
			w[P_HEAD].z = -0.12
			if act == "weld_low": # on one knee, the seam is near the floor
				w[P_PELVIS] = Vector3(-0.06, 0.5, 0)
				w[P_FOOT_L] = Vector3(0.24, 0, 0.05)
				w[P_FOOT_R] = Vector3(-0.42, 0.03, 0.03)
				w[P_TURN] = Vector3(0, -0.9, 0.6)
				w[P_CHEST].z = -0.34
				w[P_HAND_R].y -= 0.06
				w[P_HAND_L].y -= 0.06
		"hammer":
			var k := fposmod(t * 1.35, 1.0)
			var up := smoothstep(0.0, 0.6, k) * (1.0 - smoothstep(0.7, 0.82, k))
			w[P_HAND_R] = Vector3(0.45 - up * 0.16, 1.05 + up * 0.42, 0.12 + up * 0.08)
			w[P_HAND_L] = Vector3(0.4, 1.0, -0.12)
			w[P_CHEST] = Vector3(0, -0.12 * up + 0.08, -0.2 + up * 0.14)
			w[P_FOOT_L] = Vector3(0.17, 0, 0.05)
			w[P_FOOT_R] = Vector3(-0.17, 0, 0.08)
			w[P_PELVIS] = Vector3(0, 0.845, 0)
			w[P_HEAD].z = -0.18
		"measure": # a tape between the hands
			var out := 0.5 + 0.5 * sin(t * 0.9)
			w[P_HAND_L] = Vector3(0.38, 1.18, -0.06 - out * 0.2)
			w[P_HAND_R] = Vector3(0.38, 1.18, 0.02 + out * 0.24)
			w[P_CHEST].z = -0.14
			w[P_HEAD] = Vector3(0, -sin(t * 0.9) * 0.2, -0.14)
			w[P_TURN].z = 0.9
		"plan": # reads the drawing, and looks up at the work
			w[P_HAND_L] = Vector3(0.36, 1.1, -0.2)
			w[P_HAND_R] = Vector3(0.36, 1.1, 0.2)
			w[P_HEAD] = Vector3(0, sin(t * 0.8) * 0.12, -0.34 if fposmod(t, 6.0) < 4.0 else 0.1)
			w[P_TURN].z = 0.9
		"lift": # down to the heap, and up with something in the hands
			var k := 0.5 - 0.5 * cos(t * 2.0)
			w[P_PELVIS] = Vector3(-0.18 * k, 0.86 - 0.32 * k, 0)
			w[P_CHEST].z = -0.1 - 0.6 * k
			w[P_HAND_L] = Vector3(0.36, 1.1 - 0.12 * k, -0.2)
			w[P_HAND_R] = Vector3(0.36, 1.1 - 0.12 * k, 0.2)
			w[P_FOOT_L].z = 0.07
			w[P_FOOT_R].z = 0.07
	if load in LOADS and act not in LIES and act not in SITS:
		_carry(w, load)
	if limp and act in ["stand", "fold", "listen", "talk"]:
		w[P_HAND_L] = Vector3(0.2, 1.05, 0.04) # holds the wound
		w[P_CHEST] = Vector3(0.06, 0, -0.14)
		w[P_HEAD].z -= 0.12


func _sit(w: PackedVector3Array, t: float, b: float) -> void:
	w[P_PELVIS] = Vector3(-0.04, seat + 0.09, 0)
	w[P_FOOT_L] = Vector3(0.4, 0, 0.02)
	w[P_FOOT_R] = Vector3(0.44, 0, 0.04)
	w[P_CHEST] = Vector3(0, 0, -0.05 + b * 0.012)
	w[P_HAND_L] = Vector3(0.32, 0.98, -0.13)
	w[P_HAND_R] = Vector3(0.32, 0.98, 0.13)
	w[P_TURN].z = 0.5
	match act:
		"type":
			w[P_CHEST].z = -0.1
			w[P_HAND_L] = Vector3(0.44, 1.1 + maxf(0.0, sin(t * 11.0)) * 0.02, -0.12 + sin(t * 1.1) * 0.05)
			w[P_HAND_R] = Vector3(0.44, 1.1 + maxf(0.0, sin(t * 13.0 + 1.0)) * 0.02, 0.12 + sin(t * 0.8) * 0.06)
			w[P_HEAD].z = -0.08 + sin(t * 0.6) * 0.05
		"eat":
			var up := smoothstep(0.2, 0.8, sin(t * 1.5))
			w[P_CHEST].z = -0.16 - up * 0.04
			w[P_HAND_L] = Vector3(0.36, 1.12, -0.16)
			w[P_HAND_R] = Vector3(0.38 - up * 0.17, 1.14 + up * 0.32, 0.1 - up * 0.06)
			w[P_HEAD].z = -0.18 + up * 0.16
		"doze":
			w[P_CHEST].z = 0.16
			w[P_HEAD] = Vector3(0.15, 0, -0.4 + b * 0.03)
			w[P_HAND_L] = Vector3(0.2, 1.05, 0.04)
			w[P_HAND_R] = Vector3(0.22, 1.02, -0.04)


## On the back, the head to -x. "down": on the floor, "carried": over the shoulders of another person.
func _lie(w: PackedVector3Array, b: float) -> void:
	var high := bed + 0.14 if act in ["lie", "sleep"] else 0.14
	w[P_ROOT] = Vector3(0.88, high, PI / 2.0)
	w[P_PELVIS] = Vector3(0, 0.875, 0)
	w[P_CHEST] = Vector3(0, 0, b * 0.02)
	w[P_HEAD] = Vector3(0, 0, -0.14)
	w[P_FOOT_L] = Vector3(0, 0, 0.03)
	w[P_FOOT_R] = Vector3(0, 0, 0.05)
	w[P_TURN] = Vector3(-0.35, -0.35, 0.8)
	w[P_HAND_L] = Vector3(0.17 + b * 0.012, 1.08, -0.02)
	w[P_HAND_R] = Vector3(0.17 + b * 0.012, 1.02, 0.03)
	match act:
		"sleep":
			w[P_HEAD].y = 0.45 if _seed > 10.0 else -0.35
			w[P_FOOT_L].x = 0.02
			w[P_FOOT_R] = Vector3(0.17, 0.24, 0.06) # one knee up
			w[P_HAND_R] = Vector3(0.1, 0.86, 0.27) if _seed > 7.0 else w[P_HAND_R]
		"down":
			w[P_HAND_R] = Vector3(-0.06, 1.0, 0.45)
			w[P_FOOT_L] = Vector3(0.1, 0.16, 0.1)
			w[P_HEAD] = Vector3(0.1, 0.5, 0)
			w[P_CHEST].z = b * 0.03
		"carried":
			w[P_ROOT] = Vector3(-0.97, 0.0, -PI / 2.0) # face down
			w[P_CHEST].z = -0.5
			w[P_FOOT_L] = Vector3(0.42, 0.2, 0)
			w[P_FOOT_R] = Vector3(0.36, 0.18, 0)
			w[P_HAND_L] = Vector3(0.42, 1.55, -0.16)
			w[P_HAND_R] = Vector3(0.4, 1.5, 0.16)
			w[P_HEAD] = Vector3(0, 0, -0.3)


func _walk(w: PackedVector3Array) -> void:
	var runs := smoothstep(2.0, 2.9, speed)
	var duty := lerpf(0.6, 0.36, runs)
	var half := duty * _cycle() / tall * 0.5
	var lift := lerpf(0.09, 0.24, runs) + absf(slope) * 0.12
	w[P_FOOT_L] = _foot(_step, duty, half, lift, runs)
	w[P_FOOT_R] = _foot(_step + 0.5, duty, half * (0.7 if limp else 1.0), lift * (0.4 if limp else 1.0), runs)
	w[P_TURN] = Vector3(w[P_FOOT_L].z, w[P_FOOT_R].z, 0.3)
	w[P_FOOT_L].z = 0.0
	w[P_FOOT_R].z = 0.0
	var a := cos(_step * TAU) # the left foot is in front at 1
	var up := cos((_step - duty * 0.5) * 2.0 * TAU)
	w[P_PELVIS] = Vector3(0, lerpf(0.835 + up * 0.016, 0.8 - up * 0.04, runs) - absf(slope) * 0.05, -sin(_step * TAU) * 0.02)
	w[P_CHEST] = Vector3(0, a * lerpf(0.09, 0.2, runs), lerpf(-0.03, -0.17, runs) - maxf(0.0, slope) * 0.16)
	w[P_HEAD] = Vector3(0, -a * lerpf(0.09, 0.2, runs), lerpf(0.0, 0.12, runs) + minf(0.0, slope) * 0.2)
	var swing := lerpf(clampf(speed * 0.13, 0.08, 0.24), 0.24, runs)
	var y := lerpf(0.82, 1.1, runs)
	var x := lerpf(0.05, 0.15, runs)
	var in_ := lerpf(0.0, 0.07, runs)
	w[P_HAND_L] = Vector3(x - a * swing, y + absf(a) * 0.03 - a * runs * 0.12, -0.285 + in_)
	w[P_HAND_R] = Vector3(x + a * swing, y + absf(a) * 0.03 + a * runs * 0.12, 0.285 - in_)
	if limp:
		var bad := maxf(0.0, cos((_step + 0.5 - duty * 0.5) * TAU)) # the weight is on the bad leg
		w[P_PELVIS].y -= 0.05 * bad
		w[P_PELVIS].z -= 0.03 * bad
		w[P_CHEST] = Vector3(0.14 * bad, w[P_CHEST].y * 0.5, -0.16)
		w[P_HAND_L] = Vector3(0.2, 1.06, 0.05)
		w[P_HEAD].z = -0.12
	if load != "":
		_carry(w, load)
	elif act == "helmet":
		w[P_HAND_L] = Vector3(0.12, 1.04, -0.3)
	elif act == "guard" and runs < 0.5:
		w[P_HAND_L] = Vector3(0.27, 1.12, -0.12)
		w[P_HAND_R] = Vector3(0.2, 0.98, 0.17)


## Place of one foot and its angle (in z). It stands still on the floor while the body goes over it.
func _foot(step: float, duty: float, half: float, lift: float, runs: float) -> Vector3:
	var u := fposmod(step, 1.0)
	if u < duty:
		var k := u / duty
		var x := half * (1.0 - 2.0 * k)
		var heel := smoothstep(0.7, 1.0, k)
		return Vector3(x, x * slope + heel * 0.05, 0.28 * (1.0 - smoothstep(0.0, 0.16, k)) * (1.0 - runs) - heel * 0.5)
	var k := (u - duty) / (1.0 - duty)
	var x := lerpf(-half, half, smoothstep(0.0, 1.0, k))
	return Vector3(x, x * slope + sin(k * PI) * lift + 0.05 * (1.0 - k), lerpf(-0.5 - runs * 0.5, 0.28, smoothstep(0.1, 0.9, k)))


func _carry(w: PackedVector3Array, what: String) -> void:
	match what:
		"extinguisher":
			w[P_HAND_L] = Vector3(0.06, 0.84, -0.3)
			w[P_HAND_R] = Vector3(0.24, 1.02, 0.18)
		"shell":
			w[P_HAND_L] = Vector3(0.31, 1.03, -0.16)
			w[P_HAND_R] = Vector3(0.31, 1.03, 0.16)
			w[P_CHEST].z += 0.1
		"box":
			w[P_HAND_L] = Vector3(0.36, 0.98, -0.2)
			w[P_HAND_R] = Vector3(0.36, 0.98, 0.2)
			w[P_CHEST].z += 0.09
		"sheet": # one hand under the plate, one on its edge
			w[P_HAND_L] = Vector3(0.3, 0.94, -0.24)
			w[P_HAND_R] = Vector3(0.32, 1.2, 0.31)
			w[P_CHEST].z += 0.1
			w[P_TURN].z = 0.9
		"man": # a person over the shoulders
			w[P_HAND_L] = Vector3(0.22, 1.33, -0.3)
			w[P_HAND_R] = Vector3(0.22, 1.33, 0.3)
			w[P_CHEST].z = -0.24
			w[P_HEAD].z = 0.12
			w[P_PELVIS].y -= 0.03
			w[P_TURN].z = 1.4


# ---------- from the pose to the bones ----------

func _turn_head(dt: float) -> void:
	if not watch:
		_glance_in -= dt
		if _glance_in < 0.0:
			var r := fposmod(sin(clock * 12.9 + _seed) * 43758.5, 1.0)
			var q := fposmod(r * 91.7, 1.0)
			_glance_in = 0.8 + r * 3.6
			_glance = Vector2((q - 0.5) * 1.3, (r - 0.6) * 0.24) if r > 0.35 else Vector2.ZERO
		if act in LIES or act in ["type", "eat", "wrench", "wipe", "spray", "aim", "look", "work", "gauge", "weld", "weld_low", "hammer", "measure", "lift", "pushup", "carried", "doze"]:
			_glance = Vector2.ZERO
	var goal := look if watch else _glance * (0.4 if _moves else 1.0)
	goal = Vector2(clampf(goal.x, -1.25, 1.25), clampf(goal.y, -0.6, 0.6))
	_head += (goal - _head) * (1.0 - exp(-dt * 7.0))
	if act not in LIES and act != "carried":
		_want[P_HEAD].y -= _head.x * 0.75 # a heading to the right is a negative angle in Godot
		_want[P_CHEST].y -= _head.x * 0.25
		_want[P_HEAD].z += _head.y


func _blend() -> void:
	if _mix >= 1.0:
		for i in P_SIZE:
			_now[i] = _want[i]
		return
	var k := smoothstep(0.0, 1.0, _mix)
	for i in P_SIZE:
		_now[i] = _from[i].lerp(_want[i], k)


func _apply() -> void:
	var root := _now[P_ROOT]
	_bones.set_bone_pose_position(ROOT, Vector3(root.x, root.y, 0))
	_bones.set_bone_pose_rotation(ROOT, Quaternion(Vector3.BACK, root.z))
	var hip := _now[P_PELVIS]
	_bones.set_bone_pose_position(PELVIS, hip)
	var chest := _now[P_CHEST]
	_bones.set_bone_pose_rotation(CHEST, Quaternion.from_euler(chest))
	_bones.set_bone_pose_rotation(HEAD, Quaternion.from_euler(_now[P_HEAD]))
	var turn := _now[P_TURN]
	_leg(LEG_L, _now[P_FOOT_L], hip, turn.x, -1.0)
	_leg(LEG_R, _now[P_FOOT_R], hip, turn.y, 1.0)
	_arm(ARM_L, _now[P_HAND_L], turn.z, -1.0)
	_arm(ARM_R, _now[P_HAND_R], turn.z, 1.0)


func _leg(bone: int, foot: Vector3, hip: Vector3, turn: float, side: float) -> void:
	var dx := foot.x - hip.x
	var dy := foot.y + 0.08 - hip.y
	var dz := side * foot.z - hip.z
	var l := minf(sqrt(dx * dx + dy * dy + dz * dz), LEG * 2.0 - 0.001)
	var bend := 2.0 * acos(l / (LEG * 2.0))
	var out := atan2(dz, -dy)
	var a := atan2(dx, sqrt(dy * dy + dz * dz)) + bend * 0.5
	_bones.set_bone_pose_rotation(bone, Quaternion(Vector3.LEFT, out) * Quaternion(Vector3.BACK, a))
	_bones.set_bone_pose_rotation(bone + 1, Quaternion(Vector3.BACK, -bend))
	_bones.set_bone_pose_rotation(bone + 2, Quaternion(Vector3.BACK, turn - a + bend))


func _arm(bone: int, hand: Vector3, out: float, side: float) -> void:
	var d := hand - JOINT[bone]
	var l := clampf(d.length(), 0.08, ARM * 2.0 - 0.001)
	d = d.normalized()
	var pole := Vector3(-0.8, -0.6, side * out)
	pole = (pole - d * pole.dot(d)).normalized() # the elbow goes to this side
	var a := acos(l / (ARM * 2.0))
	var y := -(d * cos(a) + pole * sin(a))
	var z := pole.cross(d)
	_bones.set_bone_pose_rotation(bone, Quaternion(Basis(y.cross(z), y, z)))
	_bones.set_bone_pose_rotation(bone + 1, Quaternion(Vector3.BACK, a * 2.0))


## The things in the hands, the helmet and the rifle
func _hold() -> void:
	var name := load if load != "" and (_moves or load in LOADS) else act if not _moves or act == "helmet" else ""
	var list: Array = HOLDS.get(name, [])
	if name == "load":
		var k := fposmod(_t, 4.2) / 4.2
		if k > 0.47 and k < 0.92:
			list = []
	for b in range(TANK, BONES):
		if b != RIFLE:
			_show(b, b in list)
	var hat := not (HELMET in list or MASK in list or act in ["sleep", "lie", "down", "carried", "eat", "doze"])
	if hat != _hat:
		_hat = hat
		_show(HAT, hat, true)
	if job == "soldier":
		var r := 2 if act == "aim" else 1 if act == "guard" else 0 if act not in ["sleep", "lie", "eat", "pushup", "jack", "squat", "carried", "doze", "sit"] else 3
		if r != _rifle:
			_rifle = r
			_show(RIFLE, r != 3)
			var at: Vector3 = [Vector3(-0.19, 0.2, 0), Vector3(0.25, 0.08, 0.02), Vector3(0.3, 0.38, 0.12), Vector3.ZERO][r]
			_bones.set_bone_pose_position(RIFLE, at)
			_bones.set_bone_pose_rotation(RIFLE, [Quaternion.from_euler(Vector3(0, PI / 2, 0.9)), Quaternion.from_euler(Vector3(0, 0.75, 0.45)), Quaternion.from_euler(Vector3(0, 0.5, 0)), Quaternion()][r])


func _show(b: int, on: bool, force := false) -> void:
	if _shown.get(b, true) == on and not force:
		return
	_shown[b] = on
	_bones.set_bone_pose_scale(b, Vector3.ONE if on else Vector3.ONE * FAR)


func _face(dt: float) -> void:
	_blink -= dt
	var shut := _blink < 0.12 or act in ["sleep", "doze"]
	if _blink < 0.0:
		_blink = 1.4 + fposmod(clock * 7.3, 1.0) * 4.0
	if shut != _shut:
		_shut = shut
		_bones.set_bone_pose_scale(EYES, Vector3(1, 0.15, 1) if shut else Vector3.ONE)
	if talking:
		_bones.set_bone_pose_scale(MOUTH, Vector3(1, 1.0 + 2.6 * absf(sin(clock * 11.0) * sin(clock * 4.3)), 1))
	elif _shown.get(MOUTH, false):
		_bones.set_bone_pose_scale(MOUTH, Vector3.ONE)
	_shown[MOUTH] = talking


## The place of the nozzle of the extinguisher, for the white cloud. In the space of the figure.
func nozzle() -> Vector3:
	return _bones.transform * (_bones.get_bone_global_pose(HORN) * Vector3(0, -0.32, 0))


## The end of the torch, where the sparks are. In the space of the figure.
func torch() -> Vector3:
	return _bones.transform * (_bones.get_bone_global_pose(TORCH) * Vector3(0.05, -0.25, -0.02))


# ---------- the body ----------

const BOOT := 0x23282b
const DARK := 0x2b3236
const CLOTHES := { ## [trousers, jacket, gloves or -1]
	"engineer": [0xcf6b22, 0xd97426, 0x4a4238],
	"gunner": [0x454f56, 0x66747c, 0x33393d],
	"pilot": [0x47647c, 0x4f6f89, 0x2f3437],
	"soldier": [0x56663f, 0x5f7046, 0x3a4230],
	"deck": [0x2f3c47, 0x3b4b58, -1],
}


static func _mesh(work: String, n: int) -> ArrayMesh:
	var face := UiCrew.Face
	var key := "%s %d %d %d %s" % [work, n % face.SKIN.size(), n / 3 % face.HAIR.size(), n % 3, n % 5 == 1]
	if not _meshes.has(key):
		_meshes[key] = _build(work, ("0x" + face.SKIN[n % face.SKIN.size()]).hex_to_int(), ("0x" + face.HAIR[n / 3 % face.HAIR.size()]).hex_to_int(),
			n % 3, n % 5 == 1, ("0x" + face.HAT[work]).hex_to_int())
	return _meshes[key]


static func _dark(c: int, k := 0.8) -> int:
	return (int((c >> 16 & 255) * k) << 16) | (int((c >> 8 & 255) * k) << 8) | int((c & 255) * k)


static func _build(work: String, skin: int, hair: int, long: int, beard: bool, hat: int) -> ArrayMesh:
	var k: Array[Kit] = []
	for i in BONES:
		k.append(Kit.new())
	var legs: int = CLOTHES[work][0]
	var top: int = CLOTHES[work][1]
	var glove: int = CLOTHES[work][2] if CLOTHES[work][2] >= 0 else skin
	# legs
	for s: int in [0, 1]:
		var z := -0.1 if s == 0 else 0.1
		k[LEG_L + s * 3].wedge([-0.075, 0.075, z - 0.068, z + 0.068], 0.44, [-0.1, 0.1, z - 0.093, z + 0.09], 0.93, legs)
		k[SHIN_L + s * 3].wedge([-0.066, 0.062, z - 0.06, z + 0.06], 0.12, [-0.078, 0.078, z - 0.07, z + 0.07], 0.5, legs)
		k[SHIN_L + s * 3].wedge([-0.076, 0.074, z - 0.068, z + 0.068], 0.07, [-0.08, 0.078, z - 0.072, z + 0.072], 0.25, BOOT)
		k[FOOT_L + s * 3].wedge([-0.09, 0.19, z - 0.068, z + 0.068], 0.0, [-0.08, 0.1, z - 0.062, z + 0.062], 0.115, BOOT)
		# arms
		var a := -0.235 if s == 0 else 0.235
		var out := signf(a)
		k[ARM_L + s * 2].wedge([-0.058, 0.058, a - 0.055, a + 0.055], 1.03, [-0.075, 0.07, a - 0.07, a + 0.07], 1.36, top)
		k[ARM_L + s * 2].wedge([-0.075, 0.07, a - 0.07, a + 0.07], 1.36, [-0.055, 0.045, a - 0.07 + maxf(0.0, -out) * 0.05, a + 0.07 - maxf(0.0, out) * 0.05], 1.415, top)
		var bare := work == "deck"
		k[HAND_L + s * 2].wedge([-0.048, 0.048, a - 0.045, a + 0.045], 0.86, [-0.058, 0.058, a - 0.054, a + 0.054], 1.08, skin if bare else top)
		k[HAND_L + s * 2].box(0.1, 0.115, 0.075, 0.005, 0.745, a, glove, 0, 0, 0.02)
		k[HAND_L + s * 2].box(0.04, 0.06, 0.035, 0.055, 0.78, a - out * 0.03, glove) # thumb
		if work == "engineer" or work == "deck":
			k[SHIN_L + s * 3].box(0.17, 0.045, 0.16, 0, 0.3, z, 0xe9e4cc)
		if work == "engineer":
			k[ARM_L + s * 2].box(0.14, 0.04, 0.14, 0, 1.13, a, 0xe9e4cc)
		if work == "soldier":
			k[SHIN_L + s * 3].box(0.05, 0.12, 0.13, 0.07, 0.43, z, 0x3f4a34) # knee
		if work == "pilot":
			k[LEG_L + s * 3].box(0.02, 0.13, 0.1, 0.09, 0.62, z, 0xe4e8e6)
	# belly and chest
	k[PELVIS].wedge([-0.105, 0.105, -0.17, 0.17], 0.84, [-0.115, 0.12, -0.175, 0.175], 1.0, legs)
	k[CHEST].wedge([-0.11, 0.115, -0.165, 0.165], 0.97, [-0.125, 0.135, -0.2, 0.2], 1.24, top)
	k[CHEST].wedge([-0.125, 0.135, -0.2, 0.2], 1.24, [-0.085, 0.07, -0.165, 0.165], 1.425, top)
	k[CHEST].box(0.24, 0.05, 0.35, 0.0, 0.965, 0, DARK) # belt
	k[CHEST].box(0.1, 0.07, 0.11, 0.0, 1.4, 0, _dark(skin, 0.85)) # neck
	match work:
		"engineer":
			k[CHEST].box(0.285, 0.045, 0.415, 0.004, 1.13, 0, 0xe9e4cc)
			k[CHEST].box(0.02, 0.24, 0.02, 0.132, 1.02, 0, 0xa8521a)
			k[CHEST].box(0.03, 0.07, 0.08, 0.13, 1.21, 0.09, 0xb95d1c)
			k[CHEST].box(0.09, 0.13, 0.05, 0.03, 0.87, 0.19, 0x5a4632) # tools
			k[CHEST].box(0.02, 0.1, 0.02, 0.03, 0.97, 0.2, 0xb8c2c6)
			k[CHEST].box(0.05, 0.12, 0.05, -0.05, 0.86, -0.19, 0x3a4146)
		"gunner":
			k[CHEST].box(0.29, 0.03, 0.42, 0.004, 1.17, 0, 0x4d5960)
			k[CHEST].box(0.29, 0.03, 0.4, 0.004, 1.08, 0, 0x4d5960)
			for s: float in [-0.1, 0.1]:
				k[CHEST].box(0.03, 0.2, 0.05, 0.125, 1.03, s, 0xc8803a) # straps
			k[CHEST].box(0.05, 0.08, 0.13, 0.13, 0.94, 0, 0x3a4146)
		"pilot":
			for s: float in [-0.12, 0.12]:
				k[CHEST].box(0.28, 0.4, 0.045, 0.004, 1.0, s, 0x2c3438) # harness
			k[CHEST].box(0.3, 0.05, 0.3, 0.004, 1.15, 0, 0x2c3438)
			k[CHEST].box(0.03, 0.06, 0.06, 0.15, 1.145, 0, 0xc9ced0)
			k[CHEST].box(0.2, 0.09, 0.16, -0.01, 1.38, 0, 0xe07b2a) # life vest
			k[CHEST].box(0.05, 0.09, 0.09, 0.12, 1.27, -0.12, 0xe07b2a)
		"soldier":
			k[CHEST].wedge([-0.15, 0.155, -0.19, 0.19], 1.0, [-0.13, 0.13, -0.19, 0.19], 1.36, 0x3f4a34)
			for s: float in [-0.12, 0.0, 0.12]:
				k[CHEST].box(0.07, 0.12, 0.09, 0.17, 1.02, s, 0x4d5a3f, 0, 0, 0.015)
			k[CHEST].box(0.12, 0.22, 0.26, -0.18, 1.06, 0, 0x4d5a3f, 0, 0, 0.03)
			k[CHEST].box(0.04, 0.09, 0.05, 0.13, 1.24, 0.12, 0x1d2326)
			k[CHEST].box(0.012, 0.12, 0.012, 0.13, 1.33, 0.14, 0x1d2326)
			k[ARM_L].box(0.1, 0.06, 0.02, 0, 1.25, -0.305, 0xe07b2a)
		"deck":
			k[CHEST].wedge([-0.14, 0.15, -0.19, 0.19], 0.99, [-0.145, 0.152, -0.212, 0.212], 1.25, 0xe8c25a)
			k[CHEST].wedge([-0.145, 0.152, -0.212, 0.212], 1.25, [-0.1, 0.09, -0.18, 0.18], 1.435, 0xe8c25a)
			k[CHEST].box(0.31, 0.045, 0.435, 0.004, 1.1, 0, 0xe4e8e6)
			for s: float in [-0.12, 0.12]:
				k[CHEST].box(0.315, 0.16, 0.045, 0.004, 1.1, s, 0xe4e8e6)
			k[CHEST].box(0.05, 0.1, 0.05, 0.05, 0.9, 0.2, 0x1d2326) # radio
			k[HAND_L].box(0.115, 0.05, 0.11, 0, 1.0, -0.235, top)
			k[HAND_R].box(0.115, 0.05, 0.11, 0, 1.0, 0.235, top)
	_head_of(k, work, skin, hair, long, beard, hat)
	_things(k, work, hat)
	# all parts in one mesh, each corner belongs to one bone
	var pos := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in BONES:
		pos.append_array(k[i].pos)
		nrm.append_array(k[i].nrm)
		col.append_array(k[i].col)
		for v in k[i].pos.size():
			bones.append_array([i, 0, 0, 0])
			weights.append_array([1.0, 0.0, 0.0, 0.0])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = pos
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-1.3, -0.4, -1.1), Vector3(2.6, 2.6, 2.2))
	return m


static func _head_of(k: Array[Kit], work: String, skin: int, hair: int, long: int, beard: bool, hat: int) -> void:
	var h := k[HEAD]
	h.wedge([-0.1, 0.11, -0.105, 0.105], 1.435, [-0.115, 0.125, -0.122, 0.122], 1.52, skin)
	h.wedge([-0.115, 0.125, -0.122, 0.122], 1.52, [-0.115, 0.115, -0.118, 0.118], 1.68, skin)
	h.wedge([0.115, 0.158, -0.022, 0.022], 1.505, [0.115, 0.135, -0.014, 0.014], 1.565, _dark(skin, 0.9)) # nose
	for s: float in [-1.0, 1.0]:
		h.box(0.045, 0.06, 0.025, 0.0, 1.525, s * 0.13, _dark(skin, 0.92)) # ears
		h.box(0.02, 0.014, 0.06, 0.122, 1.597, s * 0.055, hair, 0, 0) # brows
		k[EYES].box(0.012, 0.036, 0.032, 0.124, 1.545, s * 0.055, 0x1a1a1e)
		k[EYES].box(0.004, 0.012, 0.01, 0.131, 1.565, s * 0.055 + 0.008, 0xf4f6f6)
	k[MOUTH].box(0.012, 0.014, 0.062, 0.117, 1.466, 0, _dark(skin, 0.5))
	for s: float in [-1.0, 1.0]: # the ends of the mouth go up a little
		h.box(0.012, 0.013, 0.016, 0.117, 1.475, s * 0.037, _dark(skin, 0.5))
	# hair
	var low := 1.62 - 0.05 * (long + 1)
	h.box(0.09, 1.68 - low + 0.02, 0.262, -0.09, low - 0.03 * long, 0, hair)
	for s: float in [-1.0, 1.0]:
		h.box(0.12, 1.69 - low - 0.02, 0.022, -0.04, low + 0.02, s * 0.124, hair)
	h.wedge([-0.13, 0.13, -0.132, 0.132], 1.655, [-0.1, 0.09, -0.105, 0.105], 1.745, hair)
	if beard:
		h.wedge([-0.06, 0.125, -0.115, 0.115], 1.42, [-0.02, 0.135, -0.128, 0.128], 1.5, hair)
		h.box(0.02, 0.022, 0.1, 0.126, 1.487, 0, hair)
	_hat_of(k[HAT], work, hat, 0.0)


static func _hat_of(h: Kit, work: String, c: int, dy: float) -> void:
	var y := 1.64 + dy
	match work:
		"engineer", "deck":
			h.loft([Kit.rect(-0.16, 0.15, -0.15, 0.15, y), Kit.rect(-0.15, 0.14, -0.142, 0.142, y + 0.07), Kit.rect(-0.09, 0.08, -0.09, 0.09, y + 0.135)], [Kit.hex(c)], Kit.hex(c))
			h.box(0.36, 0.02, 0.32, 0.025, y - 0.008, 0, _dark(c, 0.82))
			h.box(0.27, 0.03, 0.05, 0.0, y + 0.115, 0, _dark(c, 0.9), 0, 0, 0.01)
			if work == "engineer":
				h.box(0.05, 0.05, 0.07, 0.15, y + 0.045, 0, 0x2b3236)
				h.box(0.012, 0.03, 0.045, 0.178, y + 0.055, 0, 0xffe2a8, 0, 0, 0, 0.0)
			else:
				for s: float in [-1.0, 1.0]:
					h.box(0.09, 0.11, 0.04, 0.0, y - 0.13, s * 0.15, 0x2b3236, 0, 0, 0.015)
		"gunner":
			h.loft([Kit.rect(-0.14, 0.14, -0.138, 0.138, y), Kit.rect(-0.14, 0.135, -0.138, 0.138, y + 0.05), Kit.rect(-0.1, 0.09, -0.1, 0.1, y + 0.1)], [Kit.hex(c)], Kit.hex(c))
			h.box(0.09, 0.015, 0.2, 0.17, y + 0.004, 0, _dark(c, 0.75))
			for s: float in [-1.0, 1.0]: # ear protection
				h.box(0.1, 0.125, 0.05, 0.0, y - 0.15, s * 0.152, 0xd9a72c, 0, 0, 0.015)
				h.box(0.035, 0.15, 0.015, 0.0, y - 0.04, s * 0.15, 0x2b3236)
			h.box(0.035, 0.016, 0.31, 0.0, y + 0.1, 0, 0x2b3236)
		"pilot":
			h.loft([Kit.rect(-0.165, 0.1, -0.16, 0.16, y - 0.17), Kit.rect(-0.175, 0.15, -0.165, 0.165, y - 0.01), Kit.rect(-0.165, 0.155, -0.155, 0.155, y + 0.07), Kit.rect(-0.1, 0.09, -0.095, 0.095, y + 0.145)], [Kit.hex(c)], Kit.hex(c)) if dy != 0.0 else null
			if dy == 0.0: # open at the face
				h.loft([Kit.rect(-0.165, 0.158, -0.16, 0.16, y - 0.008), Kit.rect(-0.16, 0.15, -0.152, 0.152, y + 0.07), Kit.rect(-0.1, 0.09, -0.095, 0.095, y + 0.145)], [Kit.hex(c)], Kit.hex(c))
				h.box(0.09, 0.2, 0.32, -0.12, y - 0.19, 0, c)
				for s: float in [-1.0, 1.0]:
					h.box(0.17, 0.19, 0.035, -0.01, y - 0.18, s * 0.147, c)
			h.wedge([0.13, 0.172, -0.13, 0.13], y + 0.0, [0.1, 0.15, -0.11, 0.11], y + 0.085, 0x2f6f86)
			h.box(0.2, 0.012, 0.05, -0.02, y + 0.14, 0, 0xe07b2a)
		"soldier":
			h.loft([Kit.rect(-0.16, 0.15, -0.156, 0.156, y - 0.035), Kit.rect(-0.155, 0.15, -0.15, 0.15, y + 0.06), Kit.rect(-0.1, 0.085, -0.095, 0.095, y + 0.125)], [Kit.hex(c)], Kit.hex(c))
			h.box(0.325, 0.025, 0.325, 0.0, y - 0.04, 0, _dark(c, 0.75))
			for s: float in [-1.0, 1.0]:
				h.box(0.025, 0.2, 0.012, 0.03, y - 0.23, s * 0.135, 0x2b3236) # strap


## Things to hold. Each has its own bone, and is very small when nobody needs it.
static func _things(k: Array[Kit], work: String, hat: int) -> void:
	var l := Vector3(0, 0.76, -0.235) # the hands hang down: forward is down here when the arm is bent
	var r := Vector3(0, 0.76, 0.235)
	k[TANK].cyl(0.075, 0.075, 0.38, 0.03, l.y - 0.42, l.z - 0.03, 0xc0392b, 8)
	k[TANK].cyl(0.03, 0.06, 0.05, 0.03, l.y - 0.04, l.z - 0.03, 0x2b3236, 6)
	k[TANK].box(0.13, 0.025, 0.03, 0.05, l.y + 0.0, l.z - 0.03, 0x2b3236)
	k[TANK].box(0.155, 0.1, 0.1, 0.03, l.y - 0.28, l.z - 0.03, 0xe4e8e6)
	k[HORN].cyl(0.025, 0.055, 0.24, 0, r.y - 0.26, r.z, 0x1d2326, 6)
	k[MUG].add(Kit.new().cyl(0.045, 0.04, 0.1, 0, 0, 0, 0xe4e8e6, 7).cyl(0.036, 0.036, 0.004, 0, 0.1, 0, 0x4a2f1e, 7), Transform3D(Basis(Vector3.BACK, -PI / 2), r + Vector3(-0.02, -0.075, 0)))
	k[WRENCH].box(0.03, 0.26, 0.018, 0.03, r.y - 0.24, r.z, 0xaab4b8)
	k[WRENCH].box(0.085, 0.06, 0.024, 0.03, r.y - 0.28, r.z, 0xaab4b8)
	k[RAG].box(0.13, 0.13, 0.03, 0.04, r.y - 0.13, r.z - 0.03, 0xd8d3c4, 0.3)
	k[PAD].add(Kit.new().box(0.22, 0.015, 0.17, 0, 0, 0, 0x6b4a30).box(0.19, 0.006, 0.145, 0, 0.015, 0, 0xf0ede0), Transform3D(Basis(Vector3.BACK, -PI / 2 + 0.35), l + Vector3(0.05, -0.1, 0.06)))
	if work in ["engineer", "soldier"]: # soldiers help
		_tools(k, l, r)
	if work == "gunner":
		var s := Kit.new()
		s.tube(0.07, 0.4, 0, 0, 0, 0xb9923c, 8)
		s.tube(0.07, 0.18, 0.29, 0, 0, 0x7d8a90, 8, 0, 0, 0.07)
		s.tube(0.025, 0.12, 0.42, 0, 0, 0xb04a34, 8, 0, 0, 0.07)
		k[SHELL].add(s, Transform3D(Basis(Vector3.UP, PI / 2), JOINT[SHELL] + Vector3(0, 0, 0.08)))
	if work == "soldier":
		var g := Kit.new()
		g.box(0.5, 0.07, 0.045, 0, -0.035, 0, 0x23292c)
		g.tube(0.012, 0.3, 0.38, 0.0, 0, 0x15191b, 5)
		g.box(0.24, 0.1, 0.04, -0.32, -0.08, 0, 0x3a4230)
		g.box(0.05, 0.16, 0.035, 0.05, -0.18, 0, 0x15191b, 0, 0.2)
		g.box(0.05, 0.11, 0.035, -0.14, -0.13, 0, 0x15191b, 0, -0.3)
		g.box(0.14, 0.04, 0.03, 0.0, 0.04, 0, 0x15191b)
		k[RIFLE].add(g, Transform3D(Basis(), JOINT[RIFLE]))
	if work == "pilot":
		var p := Kit.new()
		_hat_of(p, "pilot", hat, -1.64)
		k[HELMET].add(p, Transform3D(Basis(Vector3.BACK, -PI / 2), l + Vector3(-0.02, -0.02, -0.1)))


static func _tools(k: Array[Kit], l: Vector3, r: Vector3) -> void:
	# the mask of a welder: it covers the face, with a dark window
	k[MASK].wedge([0.1, 0.2, -0.13, 0.13], 1.4, [0.1, 0.22, -0.145, 0.145], 1.6, 0x2b3236)
	k[MASK].wedge([-0.02, 0.22, -0.145, 0.145], 1.6, [-0.02, 0.15, -0.125, 0.125], 1.76, 0x363f44)
	k[MASK].box(0.02, 0.07, 0.17, 0.222, 1.555, 0, 0x0c1a14)
	k[MASK].box(0.026, 0.012, 0.19, 0.22, 1.63, 0, 0xd9a72c)
	k[MASK].box(0.03, 0.045, 0.31, 0.0, 1.62, 0, 0x1d2326)
	k[MASK].box(0.26, 0.03, 0.26, -0.03, 1.735, 0, 0x2b3236)
	k[TORCH].box(0.045, 0.2, 0.035, 0.03, r.y - 0.17, r.z, 0x1d2326)
	k[TORCH].box(0.02, 0.12, 0.02, 0.045, r.y - 0.25, r.z - 0.01, 0xb8803a)
	k[TORCH].box(0.02, 0.18, 0.02, -0.03, r.y - 0.02, r.z, 0x15191b)
	k[HAMMER].box(0.028, 0.32, 0.028, 0.02, r.y - 0.26, r.z, 0x8a6238)
	k[HAMMER].box(0.15, 0.06, 0.055, 0.03, r.y - 0.29, r.z, 0x8d989c)
	k[TAPE].box(0.06, 0.06, 0.05, 0.04, l.y - 0.09, l.z, 0xe0a72c)
	k[TAPE].box(0.006, 0.022, 0.42, 0.04, l.y - 0.07, l.z + 0.22, 0xf0d860)
	k[PLAN].add(Kit.new().box(0.34, 0.008, 0.46, 0, 0, 0, 0x2f6384).box(0.26, 0.004, 0.012, 0.0, 0.008, 0.1, 0xd4e6ec).box(0.26, 0.004, 0.012, 0.0, 0.008, -0.12, 0xd4e6ec).box(0.012, 0.004, 0.34, 0.07, 0.008, 0, 0xd4e6ec),
		Transform3D(Basis(Vector3.BACK, 0.55), JOINT[PLAN] + Vector3(0, -0.03, 0)))
	k[BOX].box(0.36, 0.26, 0.44, 0.4, 0.94, 0, 0x8a6a40)
	k[BOX].box(0.38, 0.05, 0.46, 0.4, 0.98, 0, 0x6b5030)
	k[BOX].box(0.38, 0.05, 0.46, 0.4, 1.12, 0, 0x6b5030)
	k[BOX].box(0.05, 0.12, 0.05, 0.36, 1.2, 0.08, 0x98a5a9, 0, 0.4)
	k[SHEET].add(Kit.new().box(0.026, 0.62, 1.02, 0, -0.31, 0, 0x8b979b).box(0.03, 0.05, 1.03, 0, 0.26, 0, 0x9aa6aa).box(0.03, 0.05, 1.03, 0, -0.31, 0, 0x76828a),
		Transform3D(Basis(Vector3.BACK, -0.2) * Basis(Vector3.RIGHT, 0.12), Vector3(0.35, 1.13, 0.03)))


## The render layers: which lamps shine on this person.
## Godot 4.7.2 keeps a link between a lamp and a visible body when the layers change so that they no longer match. When the lamp is then freed
## (a room gets a new model), the game crashes. A hidden body has no links, so it is hidden for the change. Never set layers in another way.
func light(layers: int) -> void:
	if _body.layers == layers:
		return
	var id := _body.get_instance()
	RenderingServer.instance_set_visible(id, false)
	_body.layers = layers
	RenderingServer.instance_set_visible(id, _body.is_visible_in_tree())
