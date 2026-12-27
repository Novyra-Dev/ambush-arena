class_name Progress
extends RefCounted
# Coins, owned characters, missions, packs and offers. Saved on the device.

const PATH := "user://progress.dat"
const KEY := "ambush-arena-save"
const NAMES := ["Gunman", "Sci-Fi", "Mercenary", "Half Dragon", "Cyber Ninja", "Plague Doctor", "Eclipse King", "Ashen King", "Mephistopheles", "Dracula", "Lab Monster", "Mechanic", "Forest Guardian", "Shadow Dancer", "Frost Huntress", "Lantern Revenant", "Sorceress", "Warlord"]
const STARTERS := [0, 1, 2]
const COMMON := [3, 5, 11, 12, 14]
const RARE := [8, 10]
const LEGEND := [6, 7, 9]
# Pack: [name, price, chance of common, chance of rare] (the rest is legendary)
const PACKS := [["Bronze Pack", 250, 0.80, 0.17], ["Silver Pack", 500, 0.50, 0.38], ["Gold Pack", 900, 0.0, 0.60]]
# Mission: [id, text, stat, goal, coins, character reward or -1]
const MISSIONS := [
	["m1", "Play your first match", "started", 1, 100, -1], ["m10", "Play 10 matches", "started", 10, 200, -1], ["m50", "Play 50 matches", "started", 50, 700, -1],
	["k5", "Get 5 kills", "kills", 5, 100, -1], ["k25", "Get 25 kills", "kills", 25, 150, 4], ["k100", "Get 100 kills", "kills", 100, 300, 17], ["k500", "Get 500 kills", "kills", 500, 1500, -1],
	["w1", "Win a match", "wins", 1, 150, -1], ["w10", "Win 10 matches", "wins", 10, 500, -1], ["w30", "Win 30 matches", "wins", 30, 1200, -1],
	["t10", "Play for 10 minutes", "seconds", 600, 100, -1], ["t60", "Play for 1 hour", "seconds", 3600, 300, 15], ["t300", "Play for 5 hours", "seconds", 18000, 1500, -1],
	["o1", "First online match", "online", 1, 200, 13], ["o10", "Play 10 online matches", "online", 10, 500, -1], ["ow1", "Win online", "online_wins", 1, 300, -1], ["ow5", "Win 5 online matches", "online_wins", 5, 500, 16],
	["p3", "Try 3 different maps", "maps", 3, 100, -1], ["p10", "Try 10 different maps", "maps", 10, 400, -1], ["pall", "Try all 18 maps", "maps", 18, 1000, -1],
	["d1", "DAILY: play 3 matches", "d_started", 3, 80, -1], ["d2", "DAILY: get 15 kills", "d_kills", 15, 100, -1], ["d3", "DAILY: win once", "d_wins", 1, 100, -1], ["d4", "DAILY: play 15 minutes", "d_seconds", 900, 120, -1],
	["m100", "Play 100 matches", "started", 100, 1500, -1],
	["k250", "Get 250 kills", "kills", 250, 700, -1],
	["k1000", "Get 1000 kills", "kills", 1000, 3000, -1],
	["w3", "Win 3 matches", "wins", 3, 250, -1],
	["w75", "Win 75 matches", "wins", 75, 3000, -1],
	["o30", "Play 30 online matches", "online", 30, 1200, -1],
	["ow20", "Win 20 online matches", "online_wins", 20, 1500, -1],
	["s3", "3 kills without dying", "best_streak", 3, 150, -1],
	["s5", "5 kills without dying", "best_streak", 5, 300, -1],
	["s10", "10 kills without dying", "best_streak", 10, 1000, -1],
	["c5", "Own 5 characters", "owned", 5, 150, -1],
	["c10", "Own 10 characters", "owned", 10, 500, -1],
	["c18", "Own all characters", "owned", 18, 3000, -1],
	["b1", "Open your first pack", "packs", 1, 100, -1],
	["b10", "Open 10 packs", "packs", 10, 400, -1],
	["b50", "Open 50 packs", "packs", 50, 1500, -1],
	["day3", "Play on 3 different days", "days", 3, 200, -1],
	["day7", "Play on 7 different days", "days", 7, 600, -1],
	["day30", "Play on 30 different days", "days", 30, 3000, -1],
	["t1200", "Play for 20 hours", "seconds", 72000, 4000, -1],
	["wk1", "WEEKLY: play 20 matches", "w_started", 20, 400, -1],
	["wk2", "WEEKLY: get 100 kills", "w_kills", 100, 500, -1],
	["wk3", "WEEKLY: win 7 matches", "w_wins", 7, 600, -1],
	["wk4", "WEEKLY: play 2 hours", "w_seconds", 7200, 500, -1],
]

static var coins := 0
static var free_packs := 0
static var owned: Array = []
static var stats: Dictionary = {}
static var claimed: Array = []
static var maps: Array = []
static var day := ""
static var offer_bought := false
static var week := 0
static var pity := 0  # packs opened since the last legendary
static var last_got := -1  # character from the last opened pack
const PITY := 10
static var xp := 0  # inside the current level
static var level := 1
static var login_day := 0  # 1 to 7, the last reward taken
static var last_login := ""
const LOGIN_REWARDS := [50, 100, 150, 200, 300, 400, 500]  # day 7 also gives a free pack
static var _loaded := false
static var _unsaved := 0.0


static func load_file() -> void:
	if not _loaded:
		_loaded = true
		var c := ConfigFile.new()
		if c.load_encrypted_pass(PATH, KEY) == OK:
			for k in ["coins", "free_packs", "owned", "stats", "claimed", "maps", "day", "offer_bought", "week", "pity", "xp", "level", "login_day", "last_login"]:
				var v = c.get_value("p", k, null)
				if v != null:
					match k:
						"coins": coins = v
						"free_packs": free_packs = v
						"owned": owned = v
						"stats": stats = v
						"claimed": claimed = v
						"maps": maps = v
						"day": day = v
						"offer_bought": offer_bought = v
						"week": week = v
						"pity": pity = v
						"xp": xp = v
						"level": level = v
						"login_day": login_day = v
						"last_login": last_login = v
		for i in STARTERS:
			if not owned.has(i):
				owned.append(i)
	var today := Time.get_date_string_from_system()
	if day != today:  # reset daily missions and the offer
		day = today
		stats["days"] = stats.get("days", 0) + 1
		offer_bought = false
		for k in ["d_started", "d_kills", "d_wins", "d_seconds"]:
			stats.erase(k)
		for id in ["d1", "d2", "d3", "d4"]:
			claimed.erase(id)
	var this_week := int(Time.get_unix_time_from_system() / 604800)
	if week != this_week:
		week = this_week
		for k in ["w_started", "w_kills", "w_wins", "w_seconds"]:
			stats.erase(k)
		for id in ["wk1", "wk2", "wk3", "wk4"]:
			claimed.erase(id)


static func save_file() -> void:
	var c := ConfigFile.new()
	var data := {"coins": coins, "free_packs": free_packs, "owned": owned, "stats": stats, "claimed": claimed, "maps": maps, "day": day, "offer_bought": offer_bought, "week": week, "pity": pity, "xp": xp, "level": level, "login_day": login_day, "last_login": last_login}
	for k in data:
		c.set_value("p", k, data[k])
	c.save_encrypted_pass(PATH, KEY)


static func add(stat: String, amount := 1) -> void:
	load_file()
	stats[stat] = stats.get(stat, 0) + amount
	if stat in ["started", "kills", "wins"]:
		stats["d_" + stat] = stats.get("d_" + stat, 0) + amount
		stats["w_" + stat] = stats.get("w_" + stat, 0) + amount
	save_file()


static func start_match(map: String, online: bool) -> void:
	load_file()
	if not maps.has(map):
		maps.append(map)
	if online:
		add("online")
	add("started")


static func tick(delta: float) -> void:
	_unsaved += delta
	if _unsaved < 10.0:
		return
	load_file()
	var before: int = stats.get("seconds", 0)
	var step := int(_unsaved)
	_unsaved -= step
	stats["seconds"] = before + step
	stats["d_seconds"] = stats.get("d_seconds", 0) + step
	stats["w_seconds"] = stats.get("w_seconds", 0) + step
	if (before + step) / 1800 > before / 1800:
		free_packs += 1  # one free pack every 30 minutes of play
	save_file()


static func value(stat: String) -> int:
	if stat == "maps":
		return maps.size()
	if stat == "owned":
		return owned.size()
	return int(stats.get(stat, 0))


static func streak(kills: int) -> void:  # 0 kills means the player died
	stats["streak"] = stats.get("streak", 0) + kills if kills > 0 else 0
	stats["best_streak"] = maxi(stats.get("best_streak", 0), stats["streak"])


static func claim(m: Array) -> void:
	if claimed.has(m[0]) or value(m[2]) < m[3]:
		return
	claimed.append(m[0])
	coins += m[4]
	if m[5] >= 0:
		if owned.has(m[5]):
			coins += 200
		else:
			owned.append(m[5])
	save_file()


static func offer() -> int:  # the pack on sale today (30% off)
	return absi(day.hash()) % PACKS.size()


static func rarity(i: int) -> String:
	return "LEGENDARY" if i in LEGEND else ("RARE" if i in RARE else "COMMON")


# Opens packs for the given total price (0 = free). Returns a message for the player.
static func open_pack(index: int, price: int, count := 1) -> String:
	if coins < price:
		last_got = -1
		return "Not enough coins"
	coins -= price
	var p: Array = PACKS[index]
	var lines: Array[String] = []
	var best := -1
	var rank := {"COMMON": 0, "RARE": 1, "LEGENDARY": 2}
	for n in count:
		pity += 1
		var roll := randf()
		var pool: Array = COMMON if roll < p[2] else (RARE if roll < p[2] + p[3] else LEGEND)
		if pity >= PITY:
			pool = LEGEND
		if pool == LEGEND:
			pity = 0
		# Characters you don't own come first within the rarity.
		var fresh := pool.filter(func(i): return not owned.has(i))
		var got: int = (fresh if not fresh.is_empty() and randf() < 0.75 else pool).pick_random()
		if owned.has(got):
			var back := int(p[1] * 0.4)
			coins += back
			lines.append("Duplicate %s: +%d coins" % [NAMES[got], back])
		else:
			owned.append(got)
			lines.append("NEW %s: %s" % [rarity(got), NAMES[got]])
		if best < 0 or rank[rarity(got)] > rank[rarity(best)]:
			best = got
	last_got = best
	stats["packs"] = stats.get("packs", 0) + count
	save_file()
	return "\n".join(lines)


static func xp_needed() -> int:
	return 100 + (level - 1) * 50


# Every level gives coins, every 5th level also gives a free pack.
static func add_xp(amount: int) -> void:
	load_file()
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
		coins += mini(50 + level * 10, 300)
		if level % 5 == 0:
			free_packs += 1
	save_file()


# The reward waiting today (1 to 7), or 0 if it was already taken.
static func login_reward_day() -> int:
	if last_login == day:
		return 0
	var now := Time.get_unix_time_from_datetime_dict(Time.get_datetime_dict_from_system())
	var yesterday := Time.get_date_string_from_unix_time(int(now) - 86400)
	if last_login != yesterday or login_day >= 7:
		return 1  # a missed day, or a finished week, starts again
	return login_day + 1


static func claim_login() -> void:
	var d := login_reward_day()
	if d == 0:
		return
	login_day = d
	last_login = day
	coins += LOGIN_REWARDS[d - 1]
	if d == 7:
		free_packs += 1
	save_file()
