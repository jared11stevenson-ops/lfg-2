class_name Daily
extends RefCounted
## The world of the day: everyone who plays on the same date gets the same seed.
static func seed_for(y: int, m: int, d: int) -> int: return (y * 10000 + m * 100 + d) % 1000000
static func today_seed() -> int:
	var t := Time.get_date_dict_from_system()
	return seed_for(int(t["year"]), int(t["month"]), int(t["day"]))
static func label() -> String:
	var t := Time.get_date_dict_from_system()
	return "Daily %04d-%02d-%02d" % [int(t["year"]), int(t["month"]), int(t["day"])]
