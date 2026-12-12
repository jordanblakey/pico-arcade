class_name ArcadeCatalog
extends RefCounted
## Single source of truth for all Pico Arcade cartridges (Hub, Audio Scales, Attract Demos, Screenshots).
## Ordered chronologically by historical inspiration year (1972 -> 1984).

const P8 := preload("res://shared/pico8.gd")

const ENTRIES := [
	{
		"id": "ping",
		"title": "PING",
		"year": "1972",
		"origin": "ARCADE ERA",
		"subtitle": "Classic 2-player paddle rally.",
		"history": "Inspired by Allan Alcorn's 1972 Atari hit Pong — the first smash arcade game, whose prototype famously jammed when the coin box overflowed with quarters.",
		"scene": "res://games/ping/ping.tscn",
		"icon": "ping",
		"color": P8.BLUE,
		"scale_root": 523.25,
		"scale_intervals": RetroSFX.SCALE_MAJOR,
	},
	{
		"id": "brickout",
		"title": "BRICKOUT",
		"year": "1976",
		"origin": "ARCADE ERA",
		"subtitle": "Brick-smashing paddle arcade.",
		"history": "Inspired by the 1976 brick-breaker engineered in 4 days by Steve Wozniak and Steve Jobs — later expanded with armored stages and power-ups in 1986's Arkanoid.",
		"scene": "res://games/brickout/brickout.tscn",
		"icon": "brickout",
		"color": P8.ORANGE,
		"scale_root": 523.25,
		"scale_intervals": RetroSFX.SCALE_MAJOR,
	},
	{
		"id": "slither",
		"title": "SLITHER",
		"year": "1976",
		"origin": "ARCADE ERA",
		"subtitle": "Grid growth & speed combos.",
		"history": "Inspired by Lane Hauck and Agostino Zondagh's 1976 Gremlin Industries hit — the growing-trail arcade concept that later became a global phenomenon on mobile phones.",
		"scene": "res://games/slither/slither.tscn",
		"icon": "slither",
		"color": P8.GREEN,
		"scale_root": 349.23,
		"scale_intervals": RetroSFX.SCALE_LYDIAN,
	},
	{
		"id": "tankduel",
		"title": "TANK DUEL",
		"year": "1977",
		"origin": "ARCADE ERA",
		"subtitle": "Twin-stick ricochet tank arena.",
		"history": "Inspired by Joe Decuir and Larry Wagner's 1977 Atari 2600 pack-in (evolving Steve Bristow's 1974 arcade hit) that proved how much tension two-player ricochet battles pack into one screen.",
		"scene": "res://games/tankduel/tankduel.tscn",
		"icon": "tankduel",
		"color": P8.YELLOW,
		"scale_root": 392.00,
		"scale_intervals": [0, 2, 4, 5, 7, 9, 10, 12],
	},
	{
		"id": "astrointruders",
		"title": "ASTRO INTRUDERS",
		"year": "1978",
		"origin": "ARCADE ERA",
		"subtitle": "Marching aliens & pixel bunkers.",
		"history": "Inspired by Tomohiro Nishikado's 1978 shooter that sparked the golden age of arcades. Its accelerating heartbeat began as an accidental CPU speedup as aliens vanished.",
		"scene": "res://games/astrointruders/astrointruders.tscn",
		"icon": "astrointruders",
		"color": P8.PINK,
		"scale_root": 523.25,
		"scale_intervals": RetroSFX.SCALE_PHRYGIAN,
	},
	{
		"id": "spacerocks",
		"title": "SPACE ROCKS",
		"year": "1979",
		"origin": "ARCADE ERA",
		"subtitle": "Vector ship & splitting rocks.",
		"history": "Inspired by Lyle Rains and Ed Logg's 1979 vector classic, which popularized Newtonian drift, wrap-around space, shooting saucers, and the risky Hyperspace button.",
		"scene": "res://games/spacerocks/spacerocks.tscn",
		"icon": "spacerocks",
		"color": P8.PINK,
		"scale_root": 440.00,
		"scale_intervals": RetroSFX.SCALE_MINOR,
	},
	{
		"id": "moondrop",
		"title": "MOON DROP",
		"year": "1979",
		"origin": "ARCADE ERA",
		"subtitle": "Thruster landings & lunar ridges.",
		"history": "Inspired by Rich Moore and Howard Delman's 1979 Atari cabinet — Atari's first vector-monitor game, featuring a weighted thruster lever, scarce fuel, and a panic Abort button.",
		"scene": "res://games/moondrop/moondrop.tscn",
		"icon": "moondrop",
		"color": P8.LIGHT_GRAY,
		"scale_root": 293.66,
		"scale_intervals": RetroSFX.SCALE_DORIAN,
	},
	{
		"id": "pakku",
		"title": "PAKKU",
		"year": "1980",
		"origin": "ARCADE ERA",
		"subtitle": "Maze chomp & 4 ghost AIs.",
		"history": "Named after the Japanese chomping sound paku-paku, inspired by Toru Iwatani's 1980 maze classic that gave each of its four ghosts a distinct pursuit personality.",
		"scene": "res://games/pakku/pakku.tscn",
		"icon": "pakku",
		"color": P8.YELLOW,
		"scale_root": 523.25,
		"scale_intervals": RetroSFX.SCALE_MAJOR,
	},
	{
		"id": "skyshield",
		"title": "SKY SHIELD",
		"year": "1980",
		"origin": "ARCADE ERA",
		"subtitle": "Lead warheads & defend cities.",
		"history": "Inspired by Dave Theurer's 1980 cold-war arcade classic forcing players to lead incoming warheads with finite interceptor batteries.",
		"scene": "res://games/skyshield/skyshield.tscn",
		"icon": "skyshield",
		"color": P8.ORANGE,
		"scale_root": 369.99,
		"scale_intervals": RetroSFX.SCALE_HARMONIC_MINOR,
	},
	{
		"id": "crawler",
		"title": "CRAWLER",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Splitting crawler & mushroom field.",
		"history": "Inspired by Dona Bailey and Ed Logg's 1981 arcade classic pairing precision blasting with a reactive mushroom field.",
		"scene": "res://games/crawler/crawler.tscn",
		"icon": "crawler",
		"color": P8.RED,
		"scale_root": 392.00,
		"scale_intervals": RetroSFX.SCALE_DIMINISHED,
	},
	{
		"id": "toady",
		"title": "TOADY",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Traffic hops & river logs.",
		"history": "Inspired by Akira Hashimoto's 1981 Konami classic (originally nicknamed Highway Crossing Frog), which traded lasers for pure timing across busy lanes and drifting river logs.",
		"scene": "res://games/toady/toady.tscn",
		"icon": "toady",
		"color": P8.GREEN,
		"scale_root": 587.33,
		"scale_intervals": [0, 2, 4, 7, 9, 12],
	},
	{
		"id": "zalaxa",
		"title": "ZALAXA",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Swooping squadrons & dual fighter.",
		"history": "Inspired by Shigeru Yokoyama's 1981 Namco shooter, whose triple-Z80 hardware powered swooping formations, Challenging Stages, and tractor-beam ship rescues.",
		"scene": "res://games/zalaxa/zalaxa.tscn",
		"icon": "zalaxa",
		"color": P8.BLUE,
		"scale_root": 466.16,
		"scale_intervals": RetroSFX.SCALE_HIRAJOSHI,
	},
	{
		"id": "vortex",
		"title": "VORTEX",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "3D vector tube & Superzapper.",
		"history": "Inspired by Dave Theurer's 1981 Atari color-vector masterpiece — driven by a heavy free-spinning optical dial and dual POKEY sound chips projecting 3D geometric webs.",
		"scene": "res://games/vortex/vortex.tscn",
		"icon": "vortex",
		"color": P8.PINK,
		"scale_root": 329.63,
		"scale_intervals": RetroSFX.SCALE_WHOLE_TONE,
	},
	{
		"id": "starguard",
		"title": "STAR GUARD",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Scanner radar & planet rescue.",
		"history": "Inspired by Eugene Jarvis and Larry DeMar's 1981 Williams Electronics legend, which pioneered the horizontal wrap-around planet, top scanner radar, and mid-air rescues.",
		"scene": "res://games/starguard/starguard.tscn",
		"icon": "starguard",
		"color": P8.BLUE,
		"scale_root": 349.23,
		"scale_intervals": RetroSFX.SCALE_MINOR,
	},
	{
		"id": "roborampage",
		"title": "ROBO RAMPAGE",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Sloped girders & rolling barrels.",
		"history": "Inspired by Shigeru Miyamoto and Gunpei Yokoi's 1981 Nintendo arcade hit that pioneered single-screen jumping platformers and arcade storytelling.",
		"scene": "res://games/roborampage/roborampage.tscn",
		"icon": "roborampage",
		"color": P8.ORANGE,
		"scale_root": 261.63,
		"scale_intervals": [0, 3, 5, 6, 7, 10, 12],
	},
	{
		"id": "linecut",
		"title": "LINE CUT",
		"year": "1981",
		"origin": "ARCADE ERA",
		"subtitle": "Laser fences & bouncing Qix.",
		"history": "Inspired by Randy and Sandy Pfeiffer's 1981 Taito abstract classic — drawing risky laser lines to fence off territory while dodging bouncing spark polygons.",
		"scene": "res://games/linecut/linecut.tscn",
		"icon": "linecut",
		"color": P8.PINK,
		"scale_root": 261.63,
		"scale_intervals": [0, 1, 3, 4, 6, 7, 9, 10, 12],
	},
	{
		"id": "fusefall",
		"title": "FUSEFALL",
		"year": "1983",
		"origin": "ARCADE ERA",
		"subtitle": "Fuse routes & chain reactions.",
		"history": "An original arcade maze of timed charges, destructible cover, shifting routes, and escalating fuse-range upgrades.",
		"scene": "res://games/fusefall/fusefall.tscn",
		"icon": "fusefall",
		"color": P8.RED,
		"scale_root": 466.16,
		"scale_intervals": RetroSFX.SCALE_MAJOR,
	},
	{
		"id": "tetromino",
		"title": "TETROMINO",
		"year": "1984",
		"origin": "ARCADE ERA",
		"history": "Inspired by Alexey Pajitnov's 1984 falling-block puzzle, first coded on an Electronika 60 in Moscow — one of the most timeless game designs ever created.",
		"scene": "res://games/tetromino/tetromino.tscn",
		"icon": "tetromino",
		"color": P8.INDIGO,
		"scale_root": 440.00,
		"scale_intervals": RetroSFX.SCALE_HARMONIC_MINOR,
	},
]


const LEGACY_ID_MAP := {
	"pong": "ping",
	"breakout": "brickout",
	"snake": "slither",
	"invaders": "astrointruders",
	"asteroids": "spacerocks",
	"xalaga": "zalaxa",
	"barrelrun": "roborampage",
	"blastman": "fusefall",
}


static func canonical_id(game_id: String) -> String:
	return str(LEGACY_ID_MAP.get(game_id, game_id))


static func get_entry(game_id: String) -> Dictionary:
	game_id = canonical_id(game_id)
	for entry in ENTRIES:
		if str(entry.get("id", "")) == game_id:
			return entry
	return {}


static func get_playable_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry in ENTRIES:
		var gid := str(entry.get("id", ""))
		if gid != "" and str(entry.get("scene", "")) != "":
			ids.append(gid)
	return ids


static func get_title_map() -> Dictionary:
	var out := {}
	for entry in ENTRIES:
		var gid := str(entry.get("id", ""))
		if gid != "":
			out[gid] = str(entry.get("title", gid.to_upper()))
	return out


static func get_scale(game_id: String) -> Array:
	var entry := get_entry(game_id)
	if not entry.is_empty() and entry.has("scale_root") and entry.has("scale_intervals"):
		return [float(entry["scale_root"]), entry["scale_intervals"]]
	return [523.25, RetroSFX.SCALE_MAJOR]
