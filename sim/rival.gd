class_name Rival
extends RefCounted
## The enemy commander as a person: her name, her character, what the player hears of her radio, and what she says to him.
## Only words. She changes no rule, takes no random number of the war, and a war without her ends the same.
## Leader writes her orders (`Sim.say` gives them to `hear`), WarLog tells what happens (`event`, `step`). State: `Sim.rival`.

const NAME := "Korr"
const TITLE := "Commander Korr"
const RADIO := "radio" ## kind of a message: a part of her orders, read by our radio
const SPEAKS := "rival" ## kind of a message: she speaks to the player
const GAP := 45.0 ## seconds between two messages of any kind
const AGAIN := 180.0 ## the same news about the same island. "help" and "wait" are small news: about any island
const HEARS := "Your radio hears when she attacks an island of yours. With a radar mast on your ship, or the island Lantern, it also hears which island she wants next."
const WEAK := "She looks at one of your islands. The signal is too weak for its name."
const CURE := " A radar mast on your ship, or the island Lantern, lets you hear it."

const CHARACTERS: Array[String] = ["proud", "patient", "reckless"]
## For the card at the start of the war
const ABOUT := {
	"proud": "She is proud, and she wants you to know it.",
	"patient": "She is patient, and she never raises her voice.",
	"reckless": "She is reckless, and she laughs in a storm.",
}

## Her orders, by their first words in Leader: what they are for the player
const ORDERS := {"I go to ": "look", "I wait. ": "wait", "We attack ": "attack", "We must leave ": "leave"}
const HELP := " is under attack. I go there."

## A smaller number goes first. seconds: older news is not news. plan: only with good ears.
const NEWS := {
	"attack": {"first": 0, "seconds": 45.0, "plan": false},
	"look": {"first": 3, "seconds": 90.0, "plan": true},
	"leave": {"first": 4, "seconds": 45.0, "plan": false},
	"help": {"first": 5, "seconds": 20.0, "plan": true},
	"wait": {"first": 6, "seconds": 20.0, "plan": true},
}
## What the radio hears. {isle}, {n}, and {words} = her own words.
const HEARD := {
	"look": "She looks at {isle}: \"{words}\" Send units there, or build a gun tower.",
	"race": "She also wants {isle}: \"{words}\" Take it before she comes.",
	"attack": "She attacks {isle} now: \"{words}\" Your people there need help.",
	"leave": "She gives up the attack on {isle}: \"{words}\"",
	"help": "Her units go to {isle} to stop you: \"{words}\"",
	"wait": "She does not dare to attack {isle}: \"{words}\"",
}
## Two for each, in turn. An order is an order: no line says more than her units do.
const WORDS := {
	"look": {
		"proud": ["That island belongs to me.", "I want my flag on it."],
		"patient": ["All units meet there. No hurry.", "We meet first. Then we see."],
		"reckless": ["That one! Everybody follow me!", "I like that one. Come on!"],
	},
	"attack": {
		"proud": ["Show them who commands here.", "Take what is mine."],
		"patient": ["It is time. Go in.", "Now. Slowly, and all together."],
		"reckless": ["Go, go, go!", "In we go! Who is first?"],
	},
	"leave": {
		"proud": ["We leave. Nobody speaks of this.", "Back. This never happened."],
		"patient": ["We leave. There will be another day.", "Enough. Come back."],
		"reckless": ["Out of there! Too much, even for me!", "Back, back! Well, it was fun."],
	},
	"help": {
		"proud": ["Nobody takes what is mine.", "Throw them out."],
		"patient": ["Go there and hold it.", "Stay calm. Go back and hold it."],
		"reckless": ["A fight! Go there, fast!", "They dare to come? Good! Go!"],
	},
	"wait": {
		"proud": ["Not with so few. I want {n} more.", "I do not go there without {n} more."],
		"patient": ["Not yet. I need {n} more.", "We wait. {n} more, then we see."],
		"reckless": ["Even I need {n} more for that.", "No, no. First give me {n} more."],
	},
}
## When she speaks. first, seconds: as above. A line says only what is true in each war.
const MOMENTS := {
	"last": {"first": 1, "seconds": 60.0},
	"flee": {"first": 1, "seconds": 60.0},
	"taken": {"first": 2, "seconds": 90.0},
	"takes": {"first": 2, "seconds": 90.0},
	"fight": {"first": 2, "seconds": 90.0},
	"hunt": {"first": 2, "seconds": 90.0},
	"clock": {"first": 2, "seconds": 90.0},
}
const PAUSE := 6.0 ## seconds between the thing and her words, so that the news of the game stands alone
const LINES := {
	"fight": {
		"proud": "So you are the captain of that old ship. You sank one small boat. I have a fleet.",
		"patient": "So that is how you fight, Captain. One boat is a small price to see it.",
		"reckless": "You shoot well for an old cargo ship, Captain! I like this war already.",
	},
	"taken": {
		"proud": "{isle} was mine, Captain. You will be sorry for this.",
		"patient": "So you have {isle} now. To take an island is easy, Captain. To hold it is hard.",
		"reckless": "You took {isle} from me? Good! Now this war is fun.",
	},
	"takes": {
		"proud": "{isle} is mine now, Captain. Did you think that you could keep it?",
		"patient": "{isle} is mine now. I only had to wait for the right moment, Captain.",
		"reckless": "{isle} is mine! Did you even see us come, Captain?",
	},
	"hunt": {
		"proud": "That group had one job: your ship. You were lucky, Captain.",
		"patient": "Your ship still swims, Captain. I write down each mistake that we made.",
		"reckless": "There goes my whole group! Ha! You are good, Captain.",
	},
	"clock": {
		"proud": "In {n} minutes my shield fails, Captain. Then I come in person. Dress well.",
		"patient": "My shield lasts {n} more minutes, Captain. I have time. Do you?",
		"reckless": "Only {n} more minutes behind this shield, Captain. Then I come out, at last!",
	},
	"last": {
		"proud": "No shield, Captain. Your ship and mine. Now we see who is the better one.",
		"patient": "I waited the whole war for this, Captain. No shield now. Only you and me.",
		"reckless": "No shield! Your ship against mine, Captain! What a day!",
	},
	"flee": {
		"proud": "I do not run, Captain. I repair. Then I come back.",
		"patient": "A good captain knows when to repair. I come back, Captain.",
		"reckless": "Ouch! Do not go away, Captain. I come back!",
	},
}
## Her last words, on the end screen
const END := {
	"proud": {true: "You were better, Captain. I never said that to anybody.", false: "I told you who commands here, Captain."},
	"patient": {true: "I waited too long. The sea is yours, Captain.", false: "It only took patience, Captain."},
	"reckless": {true: "What a fight! I would do it all again, Captain.", false: "Is it over already? You were fun, Captain."},
}
const HALF := Rules.LAST_BATTLE / 2.0 ## she speaks about the shield at half of its time. The Radio counts the last minutes, see WarLog
const PACK := 3 ## so many units with one order to sink the ship are a hunt


static var all_ears := false ## only for tests/radio.gd: hears each plan


## The seed of the war chooses her character, so an old war has one too.
static func character(s: Sim) -> String:
	return CHARACTERS[absi(hash(s._sky)) % CHARACTERS.size()]


static func end_words(s: Sim) -> String:
	return END[character(s)][s.over != null and s.over.win]


## Can the player read her plans? If not, he only hears an attack on his islands, and when she gives up.
static func ears(s: Sim) -> bool:
	return all_ears or s.island("lantern").owner == 0 or RefitRules.has(s, 0, "mast", 0.0) > 0.0


## For the page Last messages
static func signal_words(s: Sim) -> String:
	return "Your radio is strong. It hears which island the enemy wants next." if ears(s) else HEARS


# ---------- what comes in ----------

## An order of her leader. at: the island.
static func hear(s: Sim, text: String, at: Variant) -> void:
	var what := kind_of(text)
	if what == "" or not at is Island:
		return
	var n := int(text.get_slice("I need ", 1)) if what == "wait" else 0
	_put(s, {"what": what, "isle": at.id, "n": n, "from": s.t})


static func kind_of(text: String) -> String:
	for words: String in ORDERS:
		if text.begins_with(words):
			return ORDERS[words]
	return "help" if text.ends_with(HELP) else ""


## The large things of the war, from WarLog.
static func event(s: Sim, e: Dictionary) -> void:
	match e.type:
		"dead":
			if e.side == 1 and s.raid != 0 and e.id == s.raid:
				_moment(s, "fight")
		"capture":
			if e.side == 0 and e.old == 1:
				_moment(s, "taken", e.island)
			elif e.side == 1 and e.old == 0:
				_moment(s, "takes", e.island)
		"flee":
			if e.get("who", 1) == 1:
				_moment(s, "flee")


## Each moment comes one time in a war.
static func _moment(s: Sim, what: String, isle := "") -> void:
	var r := _state(s)
	if r.did.has(what):
		return
	r.did[what] = s.t
	_put(s, {"what": what, "isle": isle, "n": 0, "from": s.t + PAUSE})


## The newest one of each kind waits for its turn.
static func _put(s: Sim, q: Dictionary) -> void:
	var r := _state(s)
	r.wait = r.wait.filter(func(o: Dictionary) -> bool: return o.what != q.what)
	r.wait.append(q)


## last: time of the last message. did: what was said, and when. wait: what waits. hunt: the units that go for the ship.
static func _state(s: Sim) -> Dictionary:
	if s.rival.is_empty():
		s.rival = {"last": -GAP, "did": {}, "wait": [], "hunt": []}
	return s.rival


# ---------- what goes out ----------

## Two times each second, after all others.
static func step(s: Sim) -> void:
	if s.over != null:
		return
	_watch(s)
	var r := _state(s)
	r.wait = r.wait.filter(func(q: Dictionary) -> bool: return s.t - q.from <= _row(q.what).seconds and _is_true(s, q))
	if s.t - r.last < GAP:
		return
	var best := {}
	for q: Dictionary in r.wait:
		if s.t < q.from or _old(s, q) or not _matters(s, q) or _noise(s, q) and not _mine(s, q):
			continue
		if best.is_empty() or _row(q.what).first < _row(best.what).first:
			best = q
	if best.is_empty():
		return
	r.wait.erase(best)
	r.last = s.t
	_say(s, best)


static func _row(what: String) -> Dictionary:
	return MOMENTS.get(what, NEWS.get(what))


## Things that no event tells: the clock, the last battle, a hunt that failed.
static func _watch(s: Sim) -> void:
	var rest := WarLog.left(s)
	if rest > HALF - 15.0 and rest <= HALF: # not in an old war that is loaded later
		_moment(s, "clock")
	if not s.shielded(s.carrier(1)):
		_moment(s, "last")
	var r := _state(s)
	var ship := s.carrier(0).id
	if r.hunt.is_empty():
		var pack: Array = s.own_units[1].filter(func(u: Ent) -> bool: return not u.flies and u.type != "carrier" and _hunts(u, ship))
		if pack.size() >= PACK:
			r.hunt = pack.map(func(u: Ent) -> int: return u.id)
		return
	var dead := 0
	var alive := 0
	for id: int in r.hunt:
		var u := s.ent(id)
		if u == null:
			dead += 1
		elif _hunts(u, ship):
			alive += 1
	if alive * 4 <= r.hunt.size():
		if dead * 3 >= r.hunt.size() * 2:
			_moment(s, "hunt")
		r.hunt = []


static func _hunts(u: Ent, ship: int) -> bool:
	return u.order.t == "attack" and u.order.get("target", 0) == ship


## Orders change. Only what is still true goes out.
static func _is_true(s: Sim, q: Dictionary) -> bool:
	if MOMENTS.has(q.what):
		match q.what:
			"taken":
				return s.island(q.isle).owner == 0
			"takes":
				return s.island(q.isle).owner == 1
			"clock":
				return s.shielded(s.carrier(1))
			"flee":
				return s.duel.away
		return true
	var at := s.island(q.isle)
	var she := _leader(s)
	if she == null:
		return false
	match q.what:
		"look":
			return she.goal == at.id and she.phase == "gather"
		"attack":
			return she.goal == at.id and she.phase == "attack" and at.owner == 0
		"help":
			return she.goal == at.id and she.phase == "defend" and at.owner == 1
	return at.owner == 0 and she.goal != at.id # leave, wait


static func _leader(s: Sim) -> Leader:
	for one in s.leaders:
		if one.side == 1:
			return one
	return null


## Her plans for islands that the player does not care about are not news.
static func _matters(s: Sim, q: Dictionary) -> bool:
	return q.what not in ["look", "help"] or _mine(s, q) or _wants(s, s.island(q.isle))


## Does the player want this island? A tank or a boat of his is there, or has an order to go there.
static func _wants(s: Sim, at: Island) -> bool:
	for u: Ent in s.own_units[0]:
		if u.deck or not u.lands() and u.type != "gunboat":
			continue
		if at.dist_to(u) < at.r + 60.0 or u.order.get("island", "") == at.id:
			return true
		if u.order.has("x") and at.dist_xz(u.order.x, u.order.z) < at.r:
			return true
	return false


static func _old(s: Sim, q: Dictionary) -> bool:
	return NEWS.has(q.what) and s.t - _state(s).did.get("weak" if _noise(s, q) else _key(q), -INF) < AGAIN


static func _key(q: Dictionary) -> String:
	return q.what if q.what in ["help", "wait"] else "%s %s" % [q.what, q.isle]


## Of a plan that we cannot read we only hear that it is against us.
static func _mine(s: Sim, q: Dictionary) -> bool:
	return q.what == "look" and s.island(q.isle).owner == 0


## A plan that our radio cannot read
static func _noise(s: Sim, q: Dictionary) -> bool:
	return NEWS.has(q.what) and NEWS[q.what].plan and not ears(s)


static func _say(s: Sim, q: Dictionary) -> void:
	var r := _state(s)
	var who := character(s)
	var at: Variant = s.island(q.isle) if q.isle != "" else null
	if MOMENTS.has(q.what):
		var n: int = roundi(WarLog.left(s) / 60.0) if q.what == "clock" else q.n
		s.say(0, NAME, LINES[q.what][who].format({"isle": at.name if at else "", "n": n}), at, SPEAKS)
		return
	if _noise(s, q): # the first time it says what helps
		s.say(0, "Radio", WEAK + ("" if r.did.has("weak") else CURE), null, RADIO)
		r.did.weak = s.t
		return
	r.did[_key(q)] = s.t
	var what: String = "race" if q.what == "look" and at.owner != 0 else q.what
	var turn: String = "turn " + q.what
	r.did[turn] = r.did.get(turn, 0) + 1
	var words: String = WORDS[q.what][who][int(r.did[turn]) % 2].format({"n": q.n})
	s.say(0, "Radio", HEARD[what].format({"isle": at.name, "words": words}), at, RADIO)
