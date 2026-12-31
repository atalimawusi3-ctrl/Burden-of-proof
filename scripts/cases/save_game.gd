extends RefCounted
## Save files: one JSON file per slot under user://saves.
## Files are written to a temp file and renamed, so a crash mid-save cannot
## destroy the previous save. Anything read back is validated before use.

const VERSION := 1
const MAX_COORD := 1000.0
const MAX_LEDGER := 100
const MAX_RECORDS := 200
const MAX_OUTFITS := 20

static var base_dir := "user://saves"


static func path_for(slot: String) -> String:
	return "%s/%s.json" % [base_dir, slot]


static func valid_slot_name(slot: String) -> bool:
	return slot.is_valid_identifier()


static func slot_exists(slot: String) -> bool:
	return valid_slot_name(slot) and FileAccess.file_exists(path_for(slot))


static func write_slot(slot: String, data: Dictionary) -> Error:
	if not valid_slot_name(slot):
		return ERR_INVALID_PARAMETER
	var err := DirAccess.make_dir_recursive_absolute(base_dir)
	if err != OK:
		return err
	var final_path := path_for(slot)
	var tmp_path := final_path + ".tmp"
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
	return DirAccess.rename_absolute(tmp_path, final_path)


## Returns {"status": "empty" | "ok" | "damaged", "data": Dictionary, "error": String}.
static func read_slot(slot: String) -> Dictionary:
	if not slot_exists(slot):
		return {"status": "empty", "data": {}, "error": ""}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path_for(slot)))
	if not (parsed is Dictionary):
		return {"status": "damaged", "data": {}, "error": "not a save file"}
	var problem := validate(parsed)
	if problem != "":
		return {"status": "damaged", "data": {}, "error": problem}
	return {"status": "ok", "data": parsed, "error": ""}


static func delete_slot(slot: String) -> void:
	if slot_exists(slot):
		DirAccess.remove_absolute(path_for(slot))


## Returns "" when the data is usable, otherwise a short reason.
static func validate(d: Dictionary) -> String:
	if not _is_number(d.get("version")) or int(d["version"]) != VERSION:
		return "unsupported save version"
	if not _is_number(d.get("saved_at")):
		return "missing save time"
	if not _is_number(d.get("reputation")) or not _is_number(d.get("money")):
		return "missing reputation or money"
	var c = d.get("case")
	if c != null:
		if not (c is Dictionary):
			return "bad case entry"
		if not (c.get("seed") is String) or not String(c["seed"]).is_valid_int():
			return "bad case seed"
		if not (c.get("fingerprint") is String):
			return "bad case fingerprint"
		if not (c.get("collected") is Array):
			return "bad evidence list"
		for id in c["collected"]:
			if not (id is String):
				return "bad evidence id"
		if c.get("spots") != null and not (c.get("spots") is Array and c["spots"].size() <= MAX_RECORDS):
			return "bad spot list"
		if c.get("interviews") != null and not (c.get("interviews") is Dictionary and c["interviews"].size() <= 20):
			return "bad interview log"
		if c.get("trial_day") != null and not _is_number(c.get("trial_day")):
			return "bad trial day"
	var ledger = d.get("ledger")
	if ledger != null:
		if not (ledger is Array) or ledger.size() > MAX_LEDGER:
			return "bad ledger"
		for entry in ledger:
			if not (entry is Dictionary) or not (entry.get("seed") is String) or not String(entry["seed"]).is_valid_int():
				return "bad ledger entry"
			if not (entry.get("crime") is String) or not (entry.get("result") is String):
				return "bad ledger entry"
			if not ["won", "lost", "plea", "withdrawn"].has(entry["result"]):
				return "bad ledger result"
	var records = d.get("records_done")
	if records != null:
		if not (records is Array) or records.size() > MAX_RECORDS:
			return "bad records list"
		for id in records:
			if not (id is String):
				return "bad records entry"
	var errands = d.get("errands_done")
	if errands != null:
		if not (errands is Array) or errands.size() > MAX_RECORDS:
			return "bad errand list"
		for id in errands:
			if not (id is String):
				return "bad errand entry"
	if d.get("integrity") != null and not _is_number(d.get("integrity")):
		return "bad integrity"
	if d.get("errand") != null and not (d.get("errand") is String):
		return "bad errand"
	var owned = d.get("outfits_owned")
	if owned != null:
		if not (owned is Array) or owned.size() > MAX_OUTFITS:
			return "bad outfit list"
		for id in owned:
			if not (id is String):
				return "bad outfit entry"
	if d.get("outfit") != null and not (d.get("outfit") is String):
		return "bad outfit"
	var p = d.get("player")
	if p != null:
		if not (p is Dictionary):
			return "bad player entry"
		for key in ["x", "y", "z", "yaw"]:
			if not _is_number(p.get(key)) or absf(float(p[key])) > MAX_COORD:
				return "bad player position"
	return ""


## Short stable id of a generated case, used to notice when the game data changed after a save.
static func fingerprint(case_data: Dictionary) -> String:
	return JSON.stringify(case_data).sha256_text().substr(0, 16)


static func describe(d: Dictionary) -> String:
	var parts: PackedStringArray = []
	parts.append("Reputation %d  ·  $%d" % [int(d["reputation"]), int(d["money"])])
	var c = d.get("case")
	if c == null:
		parts.append("No case open")
	else:
		var n: int = c["collected"].size()
		parts.append("Case no. %s, %d %s" % [c["seed"], n, "exhibit" if n == 1 else "exhibits"])
	parts.append(_when(int(d["saved_at"])))
	return "  ·  ".join(parts)


static func _when(unix_time: int) -> String:
	var t := Time.get_datetime_dict_from_unix_time(unix_time)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%s %d, %02d:%02d" % [months[int(t["month"]) - 1], int(t["day"]), int(t["hour"]), int(t["minute"])]


static func _is_number(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v))
