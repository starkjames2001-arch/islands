class_name WeatherRules
extends RefCounted
## The weather comes only from the time and the seed of the war, so a saved war needs no extra data for it.

const PERIOD := 180.0 ## seconds
const EARLY := 80.0 ## how much the start of a period moves
const MIX := 35.0 ## seconds of change between two kinds
const NEWS := {
	"storm": "A storm begins. All units and the radar see less far.",
	"fog": "Fog comes in. All units and the radar see much less far.",
}
const MASK := 0xffffffff


## id: the weather now. from: the weather before. k: 0 to 1, how far the change is.
static func at(t: float, sky: int) -> Dictionary:
	var i := maxi(0, floori(t / PERIOD + 0.5))
	if t < _start(i, sky):
		i -= 1
	var id := _kind(i, sky)
	var from := _kind(i - 1, sky)
	var q := minf(1.0, (t - _start(i, sky)) / MIX)
	var k := q * q * (3.0 - 2.0 * q)
	var a: Dictionary = Rules.WEATHER[from]
	var b: Dictionary = Rules.WEATHER[id]
	return {
		"id": id,
		"from": from,
		"k": k,
		"name": b.name,
		"sight": a.sight + (b.sight - a.sight) * k,
		"wind": a.wind + (b.wind - a.wind) * k,
	}


## Low 32 bits of a product. Only the low bits count, so a large product may wrap.
static func _mul(a: int, b: int) -> int:
	return (a * b) & MASK


static func _hash(i: int, sky: int) -> float:
	var h := _mul((i + 1) & MASK, 374761393) ^ _mul(sky & MASK, 668265263)
	h = _mul(h ^ (h >> 13), 1274126177)
	h = _mul(h ^ (h >> 16), 2246822519)
	return float(h ^ (h >> 15)) / 4294967296.0


static func _raw(i: int, sky: int) -> String:
	if i <= 0:
		return "clear"
	var value := _hash(i * 2, sky)
	if value < 0.28:
		return "clear"
	if value < 0.5:
		return "cloud"
	if value < 0.67:
		return "rain"
	return "storm" if value < 0.86 else "fog"


static func _kind(i: int, sky: int) -> String:
	var before := _raw(i - 1, sky)
	var now := _raw(i, sky)
	if now == before and i > 1:
		if now == "clear":
			now = "cloud"
		elif now == "cloud":
			now = "clear"
	# no storm out of a clear sky
	if now == "storm" and (before == "clear" or before == "fog"):
		return "rain"
	return now


static func _start(i: int, sky: int) -> float:
	if i <= 0:
		return -MIX
	return i * PERIOD + (_hash(i * 2 + 1, sky) - 0.5) * EARLY
