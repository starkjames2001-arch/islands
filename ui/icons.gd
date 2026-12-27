class_name UiIcons
extends RefCounted
## One set of icons: white shapes on a grid of 24. The SVG text is here, so each size is drawn sharp on each screen.
## UiIcons.tex("tank", 24) gives a texture of 24 px. Colour it with modulate.

const S := "fill='none' stroke='#fff' stroke-width='2' stroke-linejoin='miter' stroke-linecap='butt'"
const D := {
	# units
	"tank": "<path d='M2 14h20l-1.5 5h-17z M7 9h8v4H7z M15 10h8v2h-8z'/>",
	"robots": "<path d='M7 9h10v8H7z M9 3h6v5H9z M3.500 10h2.500v6H3.500z M18 10h2.500v6H18z M8 18h3v4H8z M13 18h3v4h-3z'/>",
	"soldiers": "<path d='M12 2a2.6 2.6 0 1 1 0 5.200a2.6 2.6 0 1 1 0-5.200z M9 8h6v7h-1v7h-4v-7H9z M4.500 5.500a2 2 0 1 1 0 4a2 2 0 1 1 0-4z M2.300 10.500h4.900v5.500h-.7v6h-3.500v-6h-.7z M19.500 5.500a2 2 0 1 1 0 4a2 2 0 1 1 0-4z M16.800 10.500h4.900v5.500h-.7v6h-3.500v-6h-.7z'/>",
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
	"men": "<path d='M8 3a4 4 0 1 1 0 8a4 4 0 0 1 0-8z M1 21c0-5 2.500-8.500 7-8.500s7 3.500 7 8.500z M16.500 5a3.200 3.200 0 1 1 0 6.400a3.200 3.200 0 0 1-1.500-.4a6 6 0 0 0 0-5.600a3.200 3.200 0 0 1 1.500-.4z M17 21c0-3.300-.9-6-2.500-8c.6-.2 1.300-.3 2-.3c3.800 0 6.500 3 6.500 8.300z'/>",
	"units": "<path d='M2 3h9v7H2z M13 3h9v7h-9z M2 13h9v7H2z M13 13h9v7h-9z'/>",
	# buildings
	"pump": "<path d='M2 20h20v2H2z M5 11h3v8H5z M3 5l16-3 .5 2.300L4 7.500z M10.500 6.500h2L17 19h-2.500L11.500 10 9.500 19H7.500z M17 4.500h2.500V11H17z'/>",
	"factory": "<path d='M2 21V11l6 4v-4l6 4V3h4l1 8 3 1v9z'/>",
	"tower": "<path d='M6 13h12l2 9H4z M7 6h8v6H7z M15 7.500h8v2.500h-8z'/>",
	"flak": "<path d='M6 15h12l2 7H4z M8 10h8v4H8z M12.500 9l6-8 1.700 1.200-6 8z M8.500 9l6-8 1.700 1.200-6 8z'/>",
	"trench": "<path d='M1 15h6v-3h4v3h2v-3h4v3h6v3H1z M2 19.500h20V22H2z M8 4.500a2.500 2.500 0 1 1 0 .1z M9 9.500h9V8h-9z M7 8h4v3H7z'/>",
	"house": "<path fill-rule='evenodd' d='M12 2l11 9h-3v11H4V11H1z M10 14v8h4v-8z'/>",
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
	# the ship: its places, what stands there, and steel
	"ship": "<path d='M1 14h22l-3 7H4z M3 5h5v8H3z M4 2h2v2.500H4z M10 8h4v5h-4z M15.500 8h4v5h-4z'/>",
	"steel": "<path d='M2 3h20v4.500h-7.500v9H22V21H2v-4.500h7.500v-9H2z'/>",
	"room": "<path fill-rule='evenodd' d='M2 3h20v18H2z M4.500 5.500v13H10V9h5v9.500h4.500v-13z'/>",
	"bay": "<path fill-rule='evenodd' d='M1 4h22v3H1z M2 8.500h20V21H2z M5 11v7.500h2V11z M9 11v7.500h2V11z M13 11v7.500h2V11z M17 11v7.500h2V11z'/>",
	"bed": "<path d='M2 14h20v3H2z M4 18.500h4V22H4z M16 18.500h4V22h-4z M4 9.500h3v3H4z M10.500 9.500h3v3h-3z M17 9.500h3v3h-3z'/>",
	"ring": "<path "+S+" stroke-width='2.500' d='M12 6c5.500 0 9.500 2.700 9.500 6s-4 6-9.500 6-9.500-2.700-9.500-6S6.500 6 12 6z'/><path d='M8 11h8v2H8z'/>",
	"mount": "<path d='M3 18h18v3.500H3z M7 12h10v4.500H7z M10.500 5h3v5.500h-3z M12 .5L16 5H8z'/>",
	"hull": "<path fill-rule='evenodd' d='M1 6h22l-4 13H4z M4.500 8.500l2 8h10.700l2.500-8z'/>",
	"free": "<path "+S+" stroke-width='2.200' stroke-dasharray='4 2.670' d='M3 3h18v18H3z'/><path d='M10.800 7.500h2.400v3.300h3.300v2.400h-3.300v3.300h-2.400v-3.300H7.500v-2.400h3.300z'/>",
	"rests": "<path d='M1 21l3-7 4 1 2-5 5 2 1.500 4 3.500-1 3 6z M13 2l5 3-2 4-5-3z M3.500 6l4-1.500L9 8 5 9.500z'/>",
	"lock": "<path fill-rule='evenodd' d='M6 10V7a6 6 0 0 1 12 0v3h2v12H4V10z M8.600 10h6.800V7a3.400 3.400 0 0 0-6.800 0z M11 14v4.500h2V14z'/>",
	"nature": "<path d='M1 21L9 7h6l8 14z M10 1h1.800v4.500H10z M13.500 2.500h1.700v3h-1.700z M6.500 3h1.700v3H6.500z'/>",
	"swim": "<path fill-rule='evenodd' d='M12 1a11 11 0 1 0 0 22a11 11 0 0 0 0-22z M12 7a5 5 0 1 1 0 10a5 5 0 0 1 0-10z M11 1.500h2v5h-2z M11 17.500h2v5h-2z M1.500 11h5v2h-5z M17.500 11h5v2h-5z'/>",
	"wreck": "<path d='M2 21l2-9 4 3 1-9 4 6 5-8-1 9 5-2-1 10z M5 3l3 2-1.500 2z'/>",
	"weight": "<path fill-rule='evenodd' d='M8.300 7.500a4.200 4.200 0 1 1 7.400 0H20l2.500 14.500h-21L4 7.500z M12 3.700a1.800 1.800 0 1 0 0 3.600a1.800 1.800 0 0 0 0-3.600z'/>",
	"speed": "<path "+S+" d='M4.200 18.500a9.500 9.500 0 1 1 15.600 0'/><path d='M10.300 12.500l7-6-4.500 8.300z'/>",
	"sick_bay": "<path d='M9 2h6v7h7v6h-7v7H9v-7H2V9h7z'/>",
	"workshop": "<path d='M2 5h9l3-2h3v7h-3l-3-2H2z M7.500 9h3v3h-3z M1 13h22v3H1z M3 17h3v5H3z M18 17h3v5h-3z'/>",
	"bunks": "<path d='M1 2h2.500v20H1z M20.500 2H23v20h-2.500z M4.500 8.500h15V11h-15z M4.500 17.500h15V20h-15z M5 4.500h4.500v3H5z M5 13.500h4.500v3H5z M10.500 5.500h9v2h-9z M10.500 14.500h9v2h-9z'/>",
	"generator": "<path fill-rule='evenodd' d='M1 6h15v13H1z M9.500 7.500L5 13h3l-1.500 4.500L12 12H8.800z M17 8.500h3V6.500h3v12h-3v-2h-3z M2.500 20h4v2h-4z M10.500 20h4v2h-4z M3 3h5v2H3z'/>",
	"tanks": "<path fill-rule='evenodd' d='M2 5c0-4 8.500-4 8.500 0v16H2z M13.500 5C13.500 1 22 1 22 5v16h-8.500z M4 9v2.500h4.500V9z M15.500 9v2.500H20V9z'/>",
	"magazine": "<path d='M3 9h4.500v13H3z M3.300 7.500C3.300 4 5.200 1.500 5.200 1.500s2 2.500 2 6z M9.800 9h4.500v13H9.800z M10 7.500C10 4 12 1.500 12 1.500s2 2.500 2 6z M16.500 9H21v13h-4.500z M16.800 7.500c0-3.500 2-6 2-6s1.900 2.500 1.900 6z'/>",
	"stores": "<path d='M1 1h2.500v22H1z M20.500 1H23v22h-2.500z M3.500 10h17v2h-17z M3.500 20.500h17v2h-17z M5 6.500h12L16 9.500H6z M8 3.500h5v2.500H8z M13 4.200h5v1.300h-5z M5 17h12l-1 3H6z M8 14h5v2.500H8z M13 14.700h5V16h-5z'/>",
	"smelter": "<path d='M2 3h20l-2.500 12h-15z M5 16.500h14V19H5z M10.500 20h3v3.500h-3z'/><path d='M8 0h2v2H8z M14 0h2v2h-2z'/>",
	"old_engine": "<path d='M4 8h16v10H4z M5.500 3h3v4h-3z M10.500 3h3v4h-3z M15.500 3h3v4h-3z M1 11h2v4H1z M21 11h2v4h-2z M6 19.500h12V22H6z'/>",
	"big_engine": "<path d='M2 9h17v10H2z M2.500 1h3v7h-3z M7 1h3v7H7z M11.500 1h3v7h-3z M16 1h3v7h-3z M20 11h3v6h-3z M2 20.500h17V23H2z'/>",
	"light_gun": "<path d='M3 11h9v6H3z M12 12.500h11v2H12z M1 18.500h14V21H1z'/>",
	"heavy_gun": "<path d='M1 8l3-2h9v10H1z M13 7h11v2.200H13z M13 11.500h11v2.200H13z M0 17.500h16V21H0z'/>",
	"launcher": "<path d='M4 13L17 2l3.500 4L8 17z M1 18.500h16V22H1z M6.500 16h4v3h-4z M20 1l3 .5-.5 3z'/>",
	"tubes": "<path fill-rule='evenodd' d='M1 3h17a4 4 0 0 1 0 8H1z M18 5.300a1.700 1.700 0 1 0 0 3.400a1.700 1.700 0 0 0 0-3.400z M1 12.500h17a4 4 0 0 1 0 8H1z M18 14.800a1.700 1.700 0 1 0 0 3.400a1.700 1.700 0 0 0 0-3.400z M3 21h12v2H3z'/>",
	"mast": "<path d='M10.800 7h2.400L17 23h-2.800l-.8-4h-2.800l-.8 4H7z'/><path "+S+" d='M7.500 9a5.500 5.500 0 0 1 0-7 M16.500 9a5.500 5.500 0 0 0 0-7 M4.500 11a9.500 9.500 0 0 1 0-11 M19.500 11a9.500 9.500 0 0 0 0-11'/>",
	"plates": "<path fill-rule='evenodd' d='M2 3h9.300v8.300H2z M12.700 3H22v8.300h-9.300z M2 12.700h9.300V21H2z M12.700 12.700H22V21h-9.300z M4 5v1.600h1.600V5z M14.700 5v1.600h1.600V5z M4 14.700v1.600h1.600v-1.600z M14.700 14.700v1.600h1.600v-1.600z'/>",
	"armour": "<path fill-rule='evenodd' d='M2 2h20v10c0 5.500-4.500 8.500-10 11C6.500 20.500 2 17.500 2 12z M5 5v7c0 3.500 3 5.800 7 7.800 4-2 7-4.300 7-7.800V5z M7.500 7.500h9V12c0 2-1.800 3.600-4.500 5-2.700-1.400-4.500-3-4.500-5z'/>",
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
	"radio": "<path fill-rule='evenodd' d='M2 9h20v12H2z M4.500 11.500v7h7v-7z M14 12v2h5.500v-2z M14 16v2h5.500v-2z'/><path "+S+" d='M6 9L18 2'/>",
	"messages": "<path fill-rule='evenodd' d='M2 3h20v14H11l-5 5v-5H2z M5 6.500v2h14v-2z M5 11v2h9v-2z'/>",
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
	# the three roles of the ship
	"up": "<path d='M12 1l10 10h-6v5H8v-5H2z M8 18.500h8V22H8z'/>",
	"role_gun": "<path d='M12 0c3.500 3 5 6.500 5 10v7H7v-7c0-3.500 1.500-7 5-10z M7 18.500h10V23H7z'/>",
	"role_plane": "<path d='M12 1l2 6v3l9 6v3l-9-2.500V19l3 2.500V23H7v-1.500L10 19v-2.500L1 19v-3l9-6V7z'/>",
	"role_yard": "<path d='M2 2h14v7H2z M16.500 3l6 3v3h-6z M6.500 10h5v13h-5z'/>",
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
