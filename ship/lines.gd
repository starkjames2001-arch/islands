class_name ShipLines
extends RefCounted
## What the people say. The first moment that fits decides, then a line that this person did not say last.
## Each person has a character: calm, joker, worrier or proud. Some lines are only for one character.

const CHARACTERS := ["calm", "joker", "worrier", "proud"]
## In the text: {me} {friend} {place} {system} {plane}
const LINES := {
	"hurt": ["It hurts, but I can still talk.", "Give me a few minutes. Then I work again.", "The doctor says I must lie still."],
	"hurt_joker": ["You should see the other ship."],
	"hurt_worrier": ["Is it bad? Please say that it is not bad."],
	"hurt_proud": ["Only a scratch. Send me back."],
	"fire": ["Fire in the {place}! No time, Captain.", "We need more people in the {place}!", "Stay back, Captain. It is hot in there."],
	"fire_joker": ["Fire in the {place}. And I just washed this uniform."],
	"broken": ["The {system} is broken. We need it back first.", "Without the {system} we are in trouble.", "I heard the hit. The {system} took it."],
	"fixing": ["I need two more minutes for the {system}.", "The {system} looks bad, but I have seen worse.", "Hand me that wrench, please. No, the other one."],
	"fixing_proud": ["The {system} will be better than new."],
	"fixing_worrier": ["If this part breaks again, I have no more of them."],
	"alarm": ["All stations ready. Tell us what to shoot at.", "They are near. I can hear their guns.", "We hold, Captain. You steer, we do the rest."],
	"alarm_joker": ["It is loud today. Somebody does not like us."],
	"alarm_worrier": ["That last one was close. Too close."],
	"alarm_calm": ["Breathe, aim, repeat. That is all."],
	"near": ["The radar shows an enemy, not far away.", "Something is out there. I do not like it."],
	"friend_hurt": ["{friend} is in the sick bay. Please go and say hello.", "I hope {friend} gets well soon.", "I do the work of {friend} too, until the sick bay is empty."],
	"friend_dead": ["We lost {friend}. I still look for that face at breakfast.", "{friend} was a good one. We do this for {friend} now."],
	"new": ["{me}, reporting for duty. It is my first day here.", "I am new. Which way is the mess?", "Big ship. I got lost two times already."],
	"new_proud": ["{me}, best of my class. You will not be sorry."],
	"fuel": ["Fuel is flowing. Please do not smoke here.", "The {plane} is nearly ready."],
	"arm": ["Careful, Captain. This one is live.", "The {plane} gets its weapons now."],
	"guns": ["The gun is clean and loaded.", "Tell us when to fire, and we fire.", "Turn the ship a little, and I hit anything you like."],
	"guns_proud": ["Best gun crew on this sea. Ask the gulls."],
	"pilot": ["My plane is ready when I am. I am always ready.", "Good weather to fly. Or good enough.", "Give me fuel and a target, Captain."],
	"pilot_joker": ["Flying is easy. The deck is the small part."],
	"pilot_worrier": ["Please keep the ship straight when I land."],
	"soldier": ["Boots on, rifle clean. Show us the island.", "We train until our arms fall off.", "The tank is small for two people. We manage."],
	"soldier_joker": ["I joined the army, and now I live on a boat."],
	"engineer": ["The old engine sounds happy today.", "She was a cargo ship once. She still thinks so.", "All pressures are normal, Captain."],
	"engineer_worrier": ["Do you hear that noise? No? Good."],
	"deck": ["The deck is clear. Send them up, bring them home.", "Watch your step. The lines on the deck are there for a reason.", "Strong wind up here, but we stand."],
	"rest": ["I am off duty, Captain. But for you, always.", "The soup is good today. Get some.", "Five more minutes, please."],
	"rest_joker": ["I am not asleep. I am checking the bed."],
	"idle_calm": ["Quiet water. I like it like this."],
	"idle_joker": ["Nothing to repair. I could break something, if you want."],
	"idle_worrier": ["It is too quiet. It is always quiet before."],
	"idle_proud": ["Everything here works, Captain. I checked it myself."],
	"yes": ["Aye, Captain. The {system} first.", "Understood. We start with the {system}."],
	"yes_other": ["Aye, Captain.", "Understood. I pass it on.", "As you say."],
}
const BUSY := {"engine": "engines", "radar": "radar", "guns": "weapons", "repair": "repair system"}

static var _last := {} ## id of a person -> the last line
static var _newest := "" ## the last line of all


static func character(p: Person) -> String:
	return CHARACTERS[(p.id * 5 + p.name.length()) % CHARACTERS.size()]


static func say(s: Sim, p: Person, rng: RandomNumberGenerator) -> String:
	var words := {"me": p.name, "friend": "", "place": "", "system": "", "plane": "plane"}
	return pick(moment(s, p, words), p, words, rng)


## The most important thing now. Fills the words for the line.
static func moment(s: Sim, p: Person, words: Dictionary) -> String:
	var crew := s.sides[0].crew
	var c := s.carrier(0)
	if p.hp < CrewRules.LIMIT or p.task == "heal":
		return "hurt"
	for place: String in crew.fires:
		words.place = CrewRules.PLACES[place].name
		return "fire"
	if p.task == "repair" and p.thing != "":
		words.system = BUSY[p.thing]
		return "fixing"
	for key: String in c.sys:
		if c.sys[key].out:
			words.system = BUSY[key]
			return "broken"
	if s.t - c.hurt < 25.0 or crew.alarm:
		return "alarm"
	var turn := floori(s.t / 20.0) + p.id # not the same subject each time
	if p.skill < 0.35 and turn % 3 != 0:
		return "new"
	for f in crew.people:
		if f != p and f.job == p.job and turn % 2 == 0:
			words.friend = f.name.get_slice(" ", 0)
			if not f.alive():
				return "friend_dead"
			if f.hp < CrewRules.LIMIT:
				return "friend_hurt"
	if p.task in ["fuel", "arm"]:
		var u := s.ent(p.target)
		if u != null:
			words.plane = u.base.low_name
		return p.task
	if p.task in ["rest", "safe"]:
		return "rest"
	for u: Ent in s.foe_units(0):
		if turn % 2 == 1 and u.dist_to(c) < 420.0 and s.visible(u):
			return "near"
	if turn % 4 == 0:
		return "idle"
	return {"gunner": "guns", "pilot": "pilot", "soldier": "soldier", "deck": "deck"}.get(p.job, "engineer")


static func pick(about: String, p: Person, words: Dictionary, rng: RandomNumberGenerator) -> String:
	var list: Array = LINES.get(about, []) + LINES.get(about + "_" + character(p), [])
	var before: String = _last.get(p.id, "")
	var free := list.filter(func(l: String) -> bool: return l != before and l != _newest)
	if free.is_empty(): # it said the only line already: something about the work
		about = {"gunner": "guns", "pilot": "pilot", "soldier": "soldier", "deck": "deck"}.get(p.job, "engineer")
		free = LINES[about].filter(func(l: String) -> bool: return l != before and l != _newest)
	var line: String = free[rng.randi() % free.size()]
	_last[p.id] = line
	_newest = line
	var text := line.format(words)
	return text.substr(0, 1).to_upper() + text.substr(1)


## The answer to an order.
static func agree(p: Person, system: String, rng: RandomNumberGenerator) -> String:
	return pick("yes" if system != "" else "yes_other", p, {"system": BUSY.get(system, "")}, rng)
