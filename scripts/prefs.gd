class_name Prefs
extends RefCounted

# Player settings, saved on the device.
const PATH := "user://settings.cfg"

static var volume := 1.0       # 0 to 1
static var music := 0.6        # 0 to 1
static var player_name := ""
static var sensitivity := 1.0  # 0.5 to 2: higher means a shorter drag to aim
static var character := 0
static var relay_url := ""


static func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		volume = clampf(cfg.get_value("game", "volume", 1.0), 0.0, 1.0)
		music = clampf(cfg.get_value("game", "music", 0.6), 0.0, 1.0)
		player_name = clean_name(str(cfg.get_value("game", "name", "")))
		sensitivity = clampf(cfg.get_value("game", "sensitivity", 1.0), 0.5, 2.0)
		character = maxi(cfg.get_value("game", "character", 0), 0)
		relay_url = str(cfg.get_value("game", "relay", ""))
	apply_volume()


static func save_file() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "volume", volume)
	cfg.set_value("game", "music", music)
	cfg.set_value("game", "name", player_name)
	cfg.set_value("game", "sensitivity", sensitivity)
	cfg.set_value("game", "character", character)
	cfg.set_value("game", "relay", relay_url)
	cfg.save(PATH)


static func apply_volume() -> void:
	AudioServer.set_bus_mute(0, volume <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))


static func clean_name(text: String) -> String:
	return text.strip_edges().left(12)
