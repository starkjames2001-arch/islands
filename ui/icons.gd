class_name UiIcons
extends RefCounted
## One set of icons: white shapes on a grid of 24. The SVG text is here, so each size is drawn sharp on each screen.
## UiIcons.tex("tank", 24) gives a texture of 24 px. Colour it with modulate.

const S := "fill='none' stroke='#fff' stroke-width='2' stroke-linejoin='miter' stroke-linecap='butt'"
const D := {
	# units
	"tank": "<path d='M2 14h20l-1.5 5h-17z M7 9h8v4H7z M15 10h8v2h-8z'/>",
	"robots": "<path d='M7 9h10v8H7z M9 3h6v5H9z M3.500 10h2.500v6H3.500z M18 10h2.500v6H18z M8 18h3v4H8z M13 18h3v4h-3z'/>",
	"gunboat": "<path d='M1 14h22l-3.500 6H4z M7 9h6v4H7z M13 10h6v1.700h-6z M9 4h1.800v4H9z'/>",
	"barge": "<path d='M1 14h22l-2 6H3z M5 8h5v5H5z M11 8h5v5h-5z M18 5h3v8h-3z'/>",
	"scout": "<path d='M11 2h2v8l10 2v2.500l-10-.8V19l3 1.500V22H8v-1.500L11 19v-5.300L1 14.500V12l10-2z'/>",
	"striker": "<path d='M12 1l2 6v3l8 6v2.500l-8-2V19l3 2v1.500H7V21l3-2v-2.500l-8 2V16l8-6V7z'/>",
	"lifter": "<path d='M1 4h9v2H1z M14 4h9v2h-9z M4.500 6h2v4h-2z M17.500 6h2v4h-2z M4 10h16v5H4z M8 16.500h8V21H8z'/>",
	"carrier": "<path d='M1 13h22l-3 7H2.500z M2 5h6v7H2z M3 1.500h2.500v2.700H3z M10 9.500h9v2.100h-9z M13 4.500h1.700v5H13z M13 4.300l7.500-2.500.5 1.300L14 5.600z'/>",
	"missile": "<path d='M12 1l3 5v10H9V6z M8 12v7l-4 2.500V17z M16 12v7l4 2.500V17z M10 17.500h4V22h-4z'/>",
	"torpedo": "<path d='M1 9.500h3v5H1z M5 9h12c3 0 6 1.500 6 3s-3 3-6 3H5z M3 6h3v2.500H3z M3 15.500h3V18H3z'/>",
	"flares": "<path d='M11 1h2v6h-2z M11 17h2v6h-2z M1 11h6v2H1z M17 11h6v2h-6z M4.900 3.500l4 4-1.400 1.400-4-4z M19.100 3.500l1.400 1.400-4 4-1.400-1.400z M3.500 19.100l4-4 1.400 1.400-4 4z M20.500 19.100l-1.400 1.400-4-4 1.400-1.400z M10 10h4v4h-4z'/>",
	"noise": "<path d='M10 10h4v4h-4z'/><path "+S+" d='M7 6.500a8 8 0 0 0 0 11 M17 6.500a8 8 0 0 1 0 11 M3.800 3.500a12 12 0 0 0 0 17 M20.200 3.500a12 12 0 0 1 0 17'/>",
	# goods
	"parts": "<path fill-rule='evenodd' d='M10 1h4l.6 3 2.100.9 2.600-1.700 2.800 2.800-1.700 2.600.9 2.100 3 .6v4l-3 .6-.9 2.100 1.700 2.600-2.800 2.800-2.600-1.700-2.100.9-.6 3h-4l-.6-3-2.100-.9-2.600 1.700-2.800-2.800 1.700-2.600-.9-2.100-3-.6v-4l3-.6.900-2.100L1.900 6l2.800-2.800 2.600 1.700 2.100-.9z M12 8a4 4 0 1 0 0 8a4 4 0 0 0 0-8z' transform='translate(1.100 1.100) scale(.91)'/>",
	"fuel": "<path d='M12 1.500c4 5 7 8.500 7 13a7 7 0 0 1-14 0c0-4.500 3-8 7-13z'/>",
	"food": "<path d='M11 9h2v13h-2z M12 1c2 2 2 4.500 0 7c-2-2.500-2-5 0-7z M10 9.500C7 9.500 5 8 4.500 5C8 5 10 6.500 10 9.500z M14 9.500c0-3 2-4.500 5.500-4.500c-.5 3-2.500 4.500-5.500 4.500z M10 16c-3 0-5-1.500-5.500-4.500C8 11.500 10 13 10 16z M14 16c0-3 2-4.500 5.500-4.500c-.5 3-2.500 4.500-5.500 4.500z'/>",
	"units": "<path d='M2 3h9v7H2z M13 3h9v7h-9z M2 13h9v7H2z M13 13h9v7h-9z'/>",
	# buildings
	"pump": "<path d='M2 20h20v2H2z M5 11h3v8H5z M3 5l16-3 .5 2.300L4 7.500z M10.500 6.500h2L17 19h-2.500L11.500 10 9.500 19H7.500z M17 4.500h2.500V11H17z'/>",
	"factory": "<path d='M2 21V11l6 4v-4l6 4V3h4l1 8 3 1v9z'/>",
	"tower": "<path d='M6 13h12l2 9H4z M7 6h8v6H7z M15 7.500h8v2.500h-8z'/>",
	"flak": "<path d='M6 15h12l2 7H4z M8 10h8v4H8z M12.500 9l6-8 1.700 1.200-6 8z M8.500 9l6-8 1.700 1.200-6 8z'/>",
	"command": "<path d='M4 11h16v11H4z M8 6h8v4H8z M11 1h1.500v5H11z M12.500 1H18v3h-5.500z'/>",
	# stations
	"bridge": "<path d='M2 5h20l-2 9H4z M4 16h16v5H4z'/>",
	"helm": "<path "+S+" d='M12 5.500a6.500 6.500 0 1 0 0 13a6.500 6.500 0 0 0 0-13z M12 1v7 M12 16v7 M1 12h7 M16 12h7 M4.200 4.200l5 5 M14.800 14.800l5 5 M19.800 4.200l-5 5 M9.200 14.800l-5 5'/><path d='M9.500 9.500h5v5h-5z'/>",
	"map": "<path d='M2 5l6-3v17l-6 3z M9.500 2l5 3v17l-5-3z M16 5l6-3v17l-6 3z'/>",
	"hangar": "<path d='M12 2l11 6v14h-3V11H4v11H1V8z M6 13h12v2.500H6z M6 17h12v2.500H6z'/>",
	"weapons": "<path "+S+" d='M12 4a8 8 0 1 0 0 16a8 8 0 0 0 0-16z M12 0v8 M12 16v8 M0 12h8 M16 12h8'/>",
	"vehicles": "<path fill-rule='evenodd' d='M12 1a11 11 0 1 0 0 22a11 11 0 0 0 0-22z M12 3.700c3.500 0 6.500 2 7.700 5H4.300c1.200-3 4.200-5 7.700-5z M3.700 11.500l5 1.500c.3 3 1.300 5 1.300 7a8.300 8.300 0 0 1-6.300-8.500z M20.300 11.500a8.300 8.300 0 0 1-6.300 8.500c0-2 1-4 1.300-7z'/>",
	"engine": "<path d='M13.500 1L4 13.500h6.500L8.500 23 20 9.500h-7z'/>",
	"crew": "<path d='M8.500 3h7v7h-7z M5 12h14v10H5z M1 9h4v4H1z M19 9h4v4h-4z M1 14.500h2.500V21H1z M20.500 14.500H23V21h-2.500z'/>",
	"repair": "<path d='M21.500 6.500l-4 4-3.500-.5-.5-3.500 4-4a6.500 6.500 0 0 0-8.500 8L2 17.500V22h4.500l7-7a6.500 6.500 0 0 0 8-8.500z'/>",
	"radar": "<path "+S+" d='M12 13L20 5 M4.500 19.500a10.500 10.500 0 1 1 15 0 M8 16a5.500 5.500 0 1 1 8 0'/><path d='M10 11h4v4h-4z M9 17h6l1 5H8z'/>",
	"power": "<path "+S+" stroke-width='2.500' d='M7 5a9 9 0 1 0 10 0 M12 1v11'/>",
	# actions
	"home": "<path d='M12 1.500L1.500 11H5v11h5v-7h4v7h5V11h3.500z'/>",
	"attack": "<path d='M12 5a7 7 0 1 0 0 14a7 7 0 0 0 0-14zm0 2.200a4.800 4.800 0 1 1 0 9.600a4.800 4.800 0 0 1 0-9.600z' fill-rule='evenodd'/><path d='M11 1h2v6h-2z M11 17h2v6h-2z M1 11h6v2H1z M17 11h6v2h-6z M11 11h2v2h-2z'/>",
	"move": "<path d='M13 3l9 9-9 9v-6H2V9h11z'/>",
	"stop": "<path d='M4 4h16v16H4z'/>",
	"patrol": "<path "+S+" stroke-width='2.400' d='M4.500 10a8 8 0 0 1 14-3 M19.500 14a8 8 0 0 1-14 3'/><path d='M20.500 2v7h-7z M3.500 22v-7h7z'/>",
	"look": "<path fill-rule='evenodd' d='M12 5c5 0 9 3.500 11 7c-2 3.500-6 7-11 7S3 15.500 1 12c2-3.500 6-7 11-7z M12 8a4 4 0 1 0 0 8a4 4 0 0 0 0-8z'/>",
	"squad": "<path d='M12 2l5 5H7z M6 10l5 5H1z M18 10l5 5H13z M3 17h6v4H3z M15 17h6v4h-6z M9 9h6v0z'/>",
	"camera": "<path fill-rule='evenodd' d='M2 6h5l2-3h6l2 3h5v14H2z M12 8.500a4.500 4.500 0 1 0 0 9a4.500 4.500 0 0 0 0-9z'/>",
	"take": "<path d='M4 2h2.200v20H4z M7 3h13l-3.500 4.500L20 12H7z'/>",
	"load": "<path d='M10 2h4v8h5l-7 8-7-8h5z M3 19h18v3H3z'/>",
	"shield": "<path d='M3 3h18v9c0 5-4 8-9 10.500C7 20 3 17 3 12z'/>",
	"star": "<path d='M12 1.500l3.200 6.900 7.300 1-5.300 5.200 1.300 7.400L12 18.400 5.500 22l1.300-7.400L1.500 9.400l7.300-1z'/>",
	# system
	"clock": "<path "+S+" d='M12 3a9 9 0 1 0 0 18a9 9 0 0 0 0-18z M12 7v5.500l4 2.500'/>",
	"sound": "<path d='M2 8h5l6-5v18l-6-5H2z'/><path "+S+" d='M16 8a5.500 5.500 0 0 1 0 8 M18.500 4.500a10 10 0 0 1 0 15'/>",
	"gear": "<path "+S+" stroke-width='4' d='M12 7a5 5 0 1 0 0 10a5 5 0 0 0 0-10z'/><path d='M10.500 1h3v4h-3z M10.500 19h3v4h-3z M1 10.500h4v3H1z M19 10.500h4v3h-4z M5.300 3.200l2.800 2.800L6 8.100 3.200 5.300z M18.700 20.800L15.900 18l2.100-2.100 2.800 2.800z M20.800 5.300L18 8.100 15.900 6l2.800-2.800z M3.200 18.700L6 15.900 8.100 18l-2.800 2.800z'/>",
	"warning": "<path fill-rule='evenodd' d='M12 1.500L23.500 22H.5z M11 9v6.500h2V9z M11 17v2.200h2V17z'/>",
	"pause": "<path d='M5 3h5v18H5z M14 3h5v18h-5z'/>",
	"play": "<path d='M5 2.500L21 12 5 21.500z'/>",
	"close": "<path "+S+" stroke-width='2.600' d='M4.500 4.500l15 15 M19.500 4.500l-15 15'/>",
	"check": "<path "+S+" stroke-width='3' d='M3.500 12.500l6 6L20.500 6'/>",
	"plus": "<path d='M10.500 4h3v6.500H20v3h-6.500V20h-3v-6.500H4v-3h6.500z'/>",
	"arrow": "<path d='M12 2l9 18-9-4.500L3 20z'/>",
	"back": "<path d='M11 3L2 12l9 9v-6h11V9H11z'/>",
	# weather
	"clear": "<path d='M12 7a5 5 0 1 0 0 10a5 5 0 0 0 0-10z M11 1h2v4h-2z M11 19h2v4h-2z M1 11h4v2H1z M19 11h4v2h-4z M4.900 3.500l2.800 2.800-1.400 1.400-2.800-2.800z M19.100 3.500l1.400 1.400-2.800 2.800-1.400-1.400z M3.500 19.100l2.800-2.800 1.400 1.400-2.800 2.800z M20.500 19.100l-1.400 1.400-2.800-2.800 1.400-1.400z'/>",
	"cloud": "<path d='M6 19a5 5 0 0 1-.5-9.900A7 7 0 0 1 18.700 10 4.600 4.600 0 0 1 18.500 19z'/>",
	"rain": "<path d='M6 14a4.500 4.500 0 0 1-.5-8.900A6.700 6.700 0 0 1 18.400 5.500 4.300 4.300 0 0 1 18.500 14z M6.500 16h2l-1.500 6H5z M11.500 16h2L12 22h-2z M16.500 16h2L17 22h-2z'/>",
	"storm": "<path d='M6 13a4.500 4.500 0 0 1-.5-8.900A6.700 6.700 0 0 1 18.400 4.500 4.300 4.300 0 0 1 18.500 13z M12.500 14l-5 5.500h3.500L9.500 24l6-6H12l2-4z'/>",
	"fog": "<path d='M4 5h16v2.500H4z M1 10h18v2.500H1z M5 15h18v2.500H5z M3 20h14v2.500H3z'/>",
}

static var _cache := {}


static func tex(name: String, size := 24.0) -> DPITexture:
	var px := roundi(size)
	var key := name + str(px)
	if not _cache.has(key):
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='#fff'>%s</svg>" % D.get(name, D["stop"])
		_cache[key] = DPITexture.create_from_string(svg, px / 24.0)
	return _cache[key]


## The icon of a unit. A tank with robots has its own.
static func of(e: Object) -> String:
	return "robots" if e.kit == "robots" else e.type if D.has(e.type) else "units"
