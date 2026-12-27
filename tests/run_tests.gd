extends SceneTree
## All quick tests of the rules. Exit code 1 when one fails.
## godot --headless --path . --script tests/run_tests.gd [-- part of a test name]

## Script errors do not stop a test, so they must count as failed.
class Errors extends Logger:
	var count := 0

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool,
			type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING:
			count += 1
			print("  error at %s:%d: %s" % [file, line, rationale if rationale != "" else code])


var _errors := Errors.new()
var _failed := 0
var _checks := 0


func _init() -> void:
	OS.add_logger(_errors)
	_check_scripts("res://sim/")
	_check_scripts("res://ship/")
	_check_scripts("res://tests/")
	var filter := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else ""
	var part := filter.split("/") if filter.contains("/") else PackedStringArray() # "2/4": the second of four parts, see tests/all.sh
	if part.size() == 2:
		filter = ""
	var n := 0
	for suite: RefCounted in [TestRules.new(), TestHand.new(), TestCommand.new(), TestSave.new(), TestAir.new(), TestCrew.new(), TestShip.new(), TestShipWalk.new(), TestPeople.new(), TestRefit.new(), TestLift.new(), TestIsles.new(), TestSite.new(), TestRoles.new(), TestGoals.new(), TestSwim.new(), TestInfantry.new(), TestRival.new(), TestRounds.new()]:
		suite.set("t", self)
		for method in suite.get_method_list():
			var name: String = method.name
			if not name.begins_with("test_") or filter != "" and not name.contains(filter):
				continue
			n += 1
			if part.size() == 2 and (name.contains("speed") or n % int(part[1]) != int(part[0]) - 1): # test_speed needs the computer alone
				continue
			var before := _failed
			var began := Time.get_ticks_msec()
			_errors.count = 0
			suite.call(name)
			_failed += _errors.count
			print("%s  %s  (%d ms)" % ["ok  " if _failed == before else "FAIL", name, Time.get_ticks_msec() - began])
	print("%d checks, %d failed" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func _check_scripts(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd") and file != "run_tests.gd":
			var script: GDScript = load(folder + file)
			check(script != null and script.can_instantiate(), "%s does not compile" % file)


func check(fine: bool, text: String) -> void:
	_checks += 1
	if not fine:
		_failed += 1
		print("  failed: ", text)


func same(got, want, text: String) -> void:
	check(got == want, "%s: got %s, want %s" % [text, got, want])


func near(got: float, want: float, room: float, text: String) -> void:
	check(absf(got - want) <= room, "%s: got %.3f, want %.3f" % [text, got, want])


# ---------- helpers for the suites ----------

## A war without the commander of the enemy, without shipbuilding (a normal ship that works), and with many goods.
static func quiet(level := "normal", new_seed := 7) -> Sim:
	var s := Sim.new(level, new_seed)
	s.brains.clear()
	s.sides[0].refit = null
	var c := s.carrier(0)
	c.ship = {}
	s.sides[0].crew.posts = {}
	c.gun = ""
	c.refresh_spec()
	c.power_max = Rules.POWER
	c.eels = TorpedoRules.TUBES
	s.sides[0].steel = 500.0
	s.sides[0].fuel = 500.0
	s.sides[0].men = 500.0
	return s


static func run(s: Sim, seconds: float) -> void:
	for i in roundi(seconds * 10.0):
		s.step()


## Steps until the test is true. Returns the seconds, or -1 after the limit.
static func until(s: Sim, limit: float, test: Callable) -> float:
	var began := s.t
	while s.t - began < limit:
		s.step()
		if test.call():
			return s.t - began
	return -1.0


## Takes all events of one type out of the war.
static func took_events(s: Sim, type: String) -> Array:
	var found := s.events.filter(func(e: Dictionary) -> bool: return e.type == type)
	s.events.clear()
	return found


static func remove_guns(s: Sim, at: Island) -> void:
	for b: Ent in at.buildings.duplicate():
		Combat.kill(s, b)
