class_name ShipLines
extends RefCounted
## What the people say. The first moment that fits decides, then a line that this person did not say last.
## Each person has a character: calm, joker, worrier or proud. Some lines are only for one character.

const CHARACTERS := ["calm", "joker", "worrier", "proud"]
## In the text: {me} {friend} {place} {system} {plane} {thing}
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
	"friend_swim": ["{friend} is still out there, Captain! Send a boat, please.", "{friend} waits for us out there. We cannot leave now."],
	"friend_swim_worrier": ["The water is cold. How long can {friend} wait?"],
	"friend_sea": ["We never found {friend}. I keep looking at the water.", "Nobody came for {friend}. That can be me the next time.", "{friend} waited out there, and no boat came."],
	"friend_sea_calm": ["{friend} is lost out there. Next time we keep a boat near."],
	"saved": ["I lay out there and counted. Then {saver} came. Thank you, Captain.", "I saw {saver} and cried like a child. Do not tell the others.", "You sent {saver} for me. I will not forget it."],
	"saved_joker": ["Nice bath. A little long. {saver} was right on time."],
	"saved_worrier": ["I was sure that nobody comes. Then I heard {saver}."],
	"saved_proud": ["I had it under control. But {saver} was welcome."],
	"friend_hurt_bed": ["{friend} is in bed in the cabins. A real sick bay would help.", "We have no sick bay, so {friend} gets well slowly."],
	"building": ["Do not look into the light, Captain.", "Two more plates here, then we close the seam.", "Measure two times, cut one time. That is all I know.", "This was a refrigerator yesterday. Today it is part of the {thing}.", "The dock has the steel, and I have the legs. Again."],
	"building_joker": ["If it does not fit, we have a larger hammer.", "The plan says left. The ship says no."],
	"building_worrier": ["I checked this weld three times. Can you check it too?"],
	"building_calm": ["One seam after the other. The {thing} will be ready when it is ready."],
	"building_proud": ["You can stand on this weld. You can shoot at it. It holds."],
	"opening": ["Somebody welded this door from the outside. I ask myself why.", "Two more minutes, then we know what is in there."],
	"clearing": ["Broken beds, wet paper, one shoe. All of it is steel for us, except the shoe.", "I found a letter from 1974 under this. I put it in the mess."],
	"site": ["They work on the {thing}. The whole ship hears it.", "First the {thing}, then I want a warm shower."],
	"built": ["The {thing} is ready! Did you see it, Captain?", "We made the {thing} from nothing. From rust, to be exact.", "The first day with the {thing}. I feel rich."],
	"built_joker": ["The {thing} works, and I have only four screws left over."],
	"built_proud": ["The {thing}: our own hands. The navy never had a better one."],
	"lost": ["All that work, and the {thing} is gone.", "The {thing} burnt out. We can build it again. We did it before."],
	"lost_worrier": ["I still smell the {thing}. What if the next hit is here?"],
	"home": ["There is a bucket next to my bed. When it is full, I wake up.", "This ship was sold as scrap. Nobody told her.", "Half of the lamps are dead. Take the other half, please, not the stairs.", "She leaks, she smells, and she is the only ship that we have."],
	"home_joker": ["I know each hole in this ship by its name."],
	"home_nice": ["Somebody put a plant in the mess. Now it is a home.", "Do you remember the buckets? I nearly miss them."],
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
static var _told := {} ## id of a person -> the time of the rescue that this person has told about


static func character(p: Person) -> String:
	return CHARACTERS[(p.id * 5 + p.name.length()) % CHARACTERS.size()]


static func say(s: Sim, p: Person, rng: RandomNumberGenerator) -> String:
	var words := {"me": p.name, "friend": "", "place": "", "system": "", "plane": "plane", "thing": "", "saver": ""}
	return pick(moment(s, p, words), p, words, rng)


## The most important thing now. Fills the words for the line.
static func moment(s: Sim, p: Person, words: Dictionary) -> String:
	var crew := s.sides[0].crew
	var c := s.carrier(0)
	if p.saved > 0.0 and _told.get(p.id, 0.0) != p.saved: # the first talk after a rescue
		_told[p.id] = p.saved
		words.saver = {"carrier": "our ship"}.get(p.saved_by, "the " + Spec.of(p.saved_by).low_name)
		return "saved"
	if p.hp < CrewRules.LIMIT or p.task == "heal":
		return "hurt"
	for place: String in crew.fires:
		words.place = CrewRules.PLACES[place].name
		return "fire"
	if p.task == "repair" and BUSY.has(p.thing):
		words.system = BUSY[p.thing]
		return "fixing"
	for key: String in c.sys:
		if c.sys[key].out:
			words.system = BUSY[key]
			return "broken"
	if s.t - c.hurt < 25.0 or crew.alarm:
		return "alarm"
	var turn := floori(s.t / 20.0) + p.id # not the same subject each time
	if p.task == "build":
		words.thing = thing(ShipFit.item_of(ShipFit.looks.get(p.thing, "")))
		return {"locked": "opening", "junk": "clearing"}.get(ShipFit.state_of(ShipFit.looks.get(p.thing, "")), "building") if words.thing != "" or ShipFit.state_of(ShipFit.looks.get(p.thing, "")) in ["locked", "junk"] else "engineer"
	if not ShipFit.news.is_empty() and s.t - ShipFit.news.t < 120.0 and turn % 2 == 0:
		words.thing = thing(ShipFit.news.item)
		return ShipFit.news.about
	if p.skill < 0.35 and turn % 3 != 0:
		return "new"
	for f in crew.people:
		if f != p and f.job == p.job and turn % 2 == 0:
			words.friend = f.name.get_slice(" ", 0)
			if not f.alive():
				return "friend_sea" if f.thing == "sea" else "friend_dead"
			if f.task == "swim":
				return "friend_swim"
			if f.back > 0.0: # a boat brings this person home
				continue
			if f.hp < CrewRules.LIMIT:
				return "friend_hurt" if ShipFit.room_with("sick_bay") != "" else "friend_hurt_bed"
	if p.task in ["fuel", "arm"]:
		var u := s.ent(p.target)
		if u != null:
			words.plane = u.base.low_name
		return p.task
	if turn % 3 == 1 and ShipFit.care != 1 and s.sides[0].refit != null:
		return "home" if ShipFit.care == 0 else "home_nice"
	if turn % 3 == 2:
		for l: String in ShipFit.looks.values():
			if ShipFit.state_of(l) == "build":
				words.thing = thing(ShipFit.item_of(l))
				return "site"
	if p.task in ["rest", "safe"]:
		return "rest"
	for u: Ent in s.foe_units(0):
		if turn % 2 == 1 and u.dist_to(c) < 420.0 and s.visible(u):
			return "near"
	if turn % 4 == 0:
		return "idle"
	return {"gunner": "guns", "pilot": "pilot", "soldier": "soldier", "deck": "deck"}.get(p.job, "engineer")


## "Large engine" -> "large engine"
static func thing(item: String) -> String:
	return RefitRules.ITEMS[item].name.to_lower() if item != "" else ""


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
