extends Node
## Connects the case systems to the world.
##   Law Office door (street) : interact walks you into the office interior.
##   In the office            : door = leave, desk = the case book, shelf = the law book.
##   Courthouse               : interact opens the courtroom for the active case.
## While a book or screen is open, GameInput is locked so the player stands still.

signal errand_changed(site_id: String, text: String)
signal case_changed
signal overlay_opened
signal overlay_closed
signal case_finished(verdict: Dictionary)
signal office_entered
signal office_left
signal story_scene_finished(result: Dictionary)
signal credits_finished

const CaseGeneratorScript := preload("res://scripts/cases/case_generator.gd")
const CaseBookScreenScript := preload("res://scripts/ui/case_book_screen.gd")
const LawBookScreenScript := preload("res://scripts/ui/law_book_screen.gd")
const CourtroomScreenScript := preload("res://scripts/ui/courtroom_screen.gd")
const InteractPromptScript := preload("res://scripts/ui/interact_prompt.gd")
const SaveGameScript := preload("res://scripts/cases/save_game.gd")
const DialogueBoxScript := preload("res://scripts/ui/dialogue_box.gd")
const CreditsScreenScript := preload("res://scripts/ui/credits_screen.gd")
const StoryDataScript := preload("res://scripts/story/story_data.gd")
const GameDataScript := preload("res://scripts/cases/game_data.gd")
const RecordsJobsScript := preload("res://scripts/cases/records_jobs.gd")
const RecordsScreenScript := preload("res://scripts/ui/records_screen.gd")
const ErrandsScript := preload("res://scripts/cases/errands.gd")
const ErrandScreenScript := preload("res://scripts/ui/errand_screen.gd")
const HomeScreenScript := preload("res://scripts/ui/home_screen.gd")
const OutfitsScript := preload("res://scripts/cases/outfits.gd")
const InterviewScript := preload("res://scripts/cases/interview.gd")
const InterviewScreenScript := preload("res://scripts/ui/interview_screen.gd")
const SceneSearchScreenScript := preload("res://scripts/ui/scene_search_screen.gd")
const GuiltyOptionsScreenScript := preload("res://scripts/ui/guilty_options_screen.gd")

const OFFICE_SITE := "Office"
const COURT_SITE := "Courthouse"
const HOME_SITE := "WitnessHome"   ## shown as "Rooms to Let": the lawyer's own room
const HOME_NEAR_DISTANCE := 40.0
## A trial that starts late finds the evidence stale: the jury starts this much lower for each day, up to the cap.
const LATE_PENALTY_PER_DAY := 6
const LATE_PENALTY_CAP := 18
## A client's secret, sprung by the prosecutor, costs the jury's trust at the start.
const LIE_PENALTY := 10
const PLEA_REPUTATION := 3
const PLEA_MONEY := 70
const WITHDRAW_REPUTATION := -3
const REST_UNTIL_HOUR := 7.0
const AUTOSAVE_SLOT := "auto"
const MANUAL_SLOTS := ["slot1", "slot2", "slot3"]
## A tap that closes a screen or ends a walk through a door must not immediately trigger again.
const REOPEN_COOLDOWN_MSEC := 300
const TOAST_SECONDS := 3.0
const LEDGER_LIMIT := 30
## A player this close to the office interior is inside it (used when loading a save).
const OFFICE_NEAR_DISTANCE := 40.0
const FADE_OUT_SECONDS := 0.2
const FADE_IN_SECONDS := 0.3
## How long the title card stays up while the screen is dark on the way into court.
const COURT_TITLE_SECONDS := 1.6

var input: Node  ## GameInput; set before adding to the tree to override
var city: Node   ## needs site_entered / site_exited signals
var layer: CanvasLayer
var player: Node3D           ## its position and facing are saved and restored
var office: Node3D           ## the law office interior (hotspot signals, spawn point)
var home: Node3D             ## the Rooms to Let interior (optional; same hotspot signals)
var home_exit := Vector3.ZERO   ## where you stand when you walk out of the room
var courtroom: Node3D
var director: Node  ## stages story scenes in the world (null in tests)        ## the 3D courtroom (optional; without it the trial is just the screen)
var rain: Node               ## switched off indoors (needs an `emitting` property)
var atmosphere: Node         ## switched to the indoor look (needs set_interior)
var taxi: Node               ## optional reusable story taxi
var vehicles: Node           ## optional driving system (get in and out of the street's vehicles)
var clock: Node              ## the WorldClock: its time and weather are saved and restored (optional)
var street_exit := Vector3.ZERO   ## where you stand when you walk out of the office
var street_exit_yaw := 0.0
var autosave_enabled := true
var load_autosave_on_ready := true
var transitions_enabled := true   ## tests turn the fade off

var case_data: Dictionary = {}
var collected: Array = []
var reputation := 0  ## placeholder totals until the reputation system exists
var money := 0
var closed_cases: Array = []   ## the ledger: {seed, crime, result}
var integrity := 0                 ## how honest the lawyer has been; the endings will read it
var interviews: Dictionary = {}    ## who has been questioned: see interview.gd
var spots_searched: Array = []     ## ids of the scene spots already searched in the open case
var trial_day := 0                 ## the clock day the trial is set for
var active_site := ""
var active_hotspot := ""
var inside_office := false
var inside_home := false
var records_done: Array = []       ## ids of the records jobs finished
var errand: String = ""            ## id of the errand being carried, or ""
var errands_done: Array = []       ## ids of the errands delivered
var outfit := "charcoal"           ## the suit being worn
var outfits_owned: Array = []      ## bought suits (the first one is always owned)
var last_toast := ""
var autosave_count := 0

var _overlay: Control
var _pending_trial: Dictionary = {}   ## the trial about to be opened: {case, collected, late}
var _in_court := false
var _screen: Control
var _prompt: PanelContainer
var _toast: Label
var _toast_tween: Tween
var _fade: ColorRect
var _title: Label
var _busy := false
var _closed_at_msec := -10000
var _loading := false
var _story_queue: Array[String] = []
var _queued_scene_id := ""
var _story_gap := false  ## true during the short pause between two chained story scenes


func _ready() -> void:
	if input == null:
		input = get_node("/root/GameInput")
	input.interact_requested.connect(_on_interact)
	if city != null:
		city.site_entered.connect(_on_site_entered)
		city.site_exited.connect(_on_site_exited)
	if office != null:
		office.hotspot_entered.connect(_on_hotspot_entered)
		office.hotspot_exited.connect(_on_hotspot_exited)
	if home != null:
		home.hotspot_entered.connect(_on_hotspot_entered)
		home.hotspot_exited.connect(_on_hotspot_exited)
	if layer != null:
		_prompt = InteractPromptScript.new()
		layer.add_child(_prompt)
	# The street view is the default; the courtroom's camera only takes over during a trial.
	if player != null and player.get("camera") != null:
		player.camera.make_current()
	case_changed.connect(_on_case_changed)
	_update_hint()
	if load_autosave_on_ready and SaveGameScript.slot_exists(AUTOSAVE_SLOT):
		load_slot(AUTOSAVE_SLOT, false)


func has_case() -> bool:
	return not case_data.is_empty()


func has_overlay() -> bool:
	return _overlay != null


func current_screen() -> Control:
	return _screen


## What the prompt shows right here: {verb, detail, available}, or an empty dictionary for nothing.
func prompt_info() -> Dictionary:
	if _overlay != null or _busy:
		return {}
	if vehicles != null:
		var vehicle_info: Dictionary = vehicles.prompt_info()
		if not vehicle_info.is_empty():
			return vehicle_info
	if taxi != null:
		var taxi_info: Dictionary = taxi.prompt_info()
		if not taxi_info.is_empty():
			return taxi_info
	if inside_office:
		match active_hotspot:
			"door":
				return _info("Leave the office")
			"desk":
				return _info("Open the case book", "Take a case or review yours")
			"shelf":
				return _info("Read the law book")
		return {}
	if inside_home:
		match active_hotspot:
			"door":
				return _info("Leave your room")
			"bed":
				return _info("Use the bed", "Rest until morning or save your game")
			"wardrobe":
				return _info("Open the wardrobe", "Change your suit")
		return {}
	if active_site == OFFICE_SITE:
		return _info("Enter the law office")
	if active_site == HOME_SITE and home != null:
		return _info("Enter your room")
	var scene_here := _scene_here()
	if not scene_here.is_empty():
		return _info("Search the scene", String(scene_here["name"]))
	var errand_prompt := _errand_prompt()
	if not errand_prompt.is_empty():
		return errand_prompt
	if RecordsJobsScript.is_records_site(active_site):
		var site_info := RecordsJobsScript.site_info(active_site)
		var why := records_closed_reason(active_site)
		if why != "":
			return _info(String(site_info["name"]), why, false)
		return _info("Take a records request", String(RecordsJobsScript.next_job(active_site, records_done)["title"]))
	if active_site == COURT_SITE:
		if not has_case():
			return _info("Enter court", "No case on the docket. Take one at your office.", false)
		if collected.is_empty():
			return _info("Enter court", "You need evidence first.", false)
		return _info("Enter court", "Defend your client")
	return {}


func _info(verb: String, detail := "", available := true) -> Dictionary:
	return {"verb": verb, "detail": detail, "available": available}


## Plain-text version of the prompt (used by tests and as a fallback).
func hint_text() -> String:
	var info := prompt_info()
	if info.is_empty():
		return ""
	return "Tap or press E: " + String(info["verb"]).to_lower()


# ---- case state ----------------------------------------------------------

func take_case(seed_value: int) -> bool:
	var generated: Dictionary = CaseGeneratorScript.generate(seed_value)
	if generated.is_empty():
		show_toast("The clerk could not file that case.")
		return false
	case_data = generated
	_reset_case_work()
	trial_day = _day() + int(generated.get("trial_days", 4))
	case_changed.emit()
	return true


## Takes a hand-written story case (data/story/<id>_case.json) instead of a generated one.
func take_story_case(story_id: String) -> bool:
	var seed_value: int = CaseGeneratorScript.story_seed(story_id)
	if seed_value == 0:
		return false
	return take_case(seed_value)


func has_story_case(story_id: String) -> bool:
	var seed_value: int = CaseGeneratorScript.story_seed(story_id)
	return seed_value != 0 and not case_data.is_empty() and int(case_data.get("seed", 0)) == seed_value


## True once the story case has gone to a verdict (or been settled) and is in the ledger.
func story_case_closed(story_id: String) -> bool:
	var seed_value: String = str(CaseGeneratorScript.story_seed(story_id))
	for entry in closed_cases:
		if String(entry["seed"]) == seed_value:
			return true
	return false


## Hands the player a clue the story gives them (an envelope left at the desk, say).
func grant_clue(clue_id: String) -> void:
	if clue_id in collected:
		return
	for clue in case_data.get("clues", []):
		if clue["id"] == clue_id:
			collected.append(clue_id)
			case_changed.emit()
			return


func _reset_case_work() -> void:
	collected = []
	interviews = {}
	spots_searched = []
	trial_day = 0


## Whole days passed in the world (0 without a clock).
func _day() -> int:
	return int(clock.day) if clock != null else 0


## Days until the trial; negative once it is overdue.
func days_to_trial() -> int:
	return trial_day - _day()


func collect_all_evidence() -> void:
	collected = []
	for clue in case_data.get("clues", []):
		collected.append(clue["id"])
	case_changed.emit()


func drop_case() -> void:
	case_data = {}
	_reset_case_work()
	case_changed.emit()


# ---- the office ----------------------------------------------------------

func enter_office() -> void:
	if office == null or player == null:
		open_case_book()   # no interior in this scene: go straight to the case book
		return
	_transition(func():
		_place_player(office.spawn_position(), office.spawn_yaw())
		_set_interior(true))


func exit_office() -> void:
	_transition(func():
		_place_player(street_exit, street_exit_yaw)
		_set_interior(false))


func _set_interior(inside: bool) -> void:
	var changed := inside != inside_office
	inside_office = inside
	active_hotspot = ""
	active_site = ""
	if rain != null:
		if "indoors" in rain:
			rain.indoors = inside
		rain.emitting = not inside
	if atmosphere != null:
		atmosphere.set_interior(inside)
	if changed:
		if inside:
			office_entered.emit()
		else:
			office_left.emit()
	_update_hint()


# ---- the lawyer's room (Rooms to Let) -----------------------------------

func enter_home() -> void:
	if home == null or player == null:
		return
	_transition(func():
		_place_player(home.spawn_position(), home.spawn_yaw())
		_set_home_interior(true))


func exit_home() -> void:
	_transition(func():
		_place_player(home_exit, 0.0)
		_set_home_interior(false))


func _set_home_interior(inside: bool) -> void:
	inside_home = inside
	active_hotspot = ""
	active_site = ""
	if rain != null:
		if "indoors" in rain:
			rain.indoors = inside
		rain.emitting = not inside
	if atmosphere != null:
		atmosphere.set_interior(inside)
	_update_hint()


func _home_state() -> Dictionary:
	var rows: Array = []
	for slot in [AUTOSAVE_SLOT] + MANUAL_SLOTS:
		var result: Dictionary = SaveGameScript.read_slot(slot)
		rows.append({
			"slot": slot, "label": slot_label(slot), "status": result["status"],
			"summary": SaveGameScript.describe(result["data"]) if result["status"] == "ok" else "",
			"can_save": slot != AUTOSAVE_SLOT,
		})
	return {
		"money": money, "outfit": outfit, "owned": outfits_owned, "saves": rows,
		"hour_text": RecordsJobsScript.hour_text(clock.hour) if clock != null else "",
	}


func open_bed() -> void:
	var screen: Control = HomeScreenScript.new()
	screen.configure("bed", _home_state())
	screen.rest_requested.connect(rest_until_morning)
	screen.save_requested.connect(func(slot: String):
		save_slot(slot)
		screen.refresh(_home_state()))
	screen.closed.connect(close_overlay)
	_open_overlay(screen, false)


func open_wardrobe() -> void:
	var screen: Control = HomeScreenScript.new()
	screen.configure("wardrobe", _home_state())
	screen.outfit_requested.connect(func(outfit_id: String):
		choose_outfit(outfit_id)
		screen.refresh(_home_state()))
	screen.closed.connect(close_overlay)
	_open_overlay(screen, false)


## Sleeps until REST_UNTIL_HOUR. Saves, because the room is the save point.
func rest_until_morning() -> void:
	if clock != null:
		clock.sleep_until(REST_UNTIL_HOUR)
	close_overlay()
	show_toast("You sleep until %s." % RecordsJobsScript.hour_text(REST_UNTIL_HOUR))
	case_changed.emit()


## Wears an owned suit, or buys it first when there is enough money. Returns true when it is now worn.
func choose_outfit(outfit_id: String) -> bool:
	var found: Dictionary = OutfitsScript.find(outfit_id)
	if found.is_empty():
		return false
	var price := int(found["price"])
	if price > 0 and not outfits_owned.has(outfit_id):
		if money < price:
			show_toast("You cannot afford that suit.")
			return false
		money -= price
		outfits_owned.append(outfit_id)
	outfit = outfit_id
	_apply_outfit()
	case_changed.emit()
	return true


func _apply_outfit() -> void:
	if player != null and player.has_method("set_outfit_tint"):
		player.set_outfit_tint(OutfitsScript.tint_for(outfit))


# ---- city errands ---------------------------------------------------------

## Prompt for the errand at this place (delivery first, then a pickup), or {} when there is none.
func _errand_prompt() -> Dictionary:
	var carried := ErrandsScript.job_by_id(errand)
	if not carried.is_empty() and active_site == carried["to"]:
		var why := errand_closed_reason(active_site)
		if why != "":
			return _info(ErrandsScript.site_name(active_site), why, false)
		return _info("Deliver the package", String(carried["title"]))
	if carried.is_empty() and not ErrandsScript.next_job(active_site, errands_done).is_empty():
		var why := errand_closed_reason(active_site)
		if why != "":
			return _info(ErrandsScript.site_name(active_site), why, false)
		return _info("Take an errand", String(ErrandsScript.next_job(active_site, errands_done)["title"]))
	return {}


func errand_closed_reason(site_id: String) -> String:
	if clock != null and not ErrandsScript.is_open(site_id, clock.hour):
		return ErrandsScript.closed_text(site_id)
	return ""


## Place the carried errand is going to, or "".
func errand_site() -> String:
	return String(ErrandsScript.job_by_id(errand).get("to", ""))


func _announce_errand() -> void:
	errand_changed.emit(errand_site(), errand_summary())


## One line for the player about the errand being carried, or "".
func errand_summary() -> String:
	var job := ErrandsScript.job_by_id(errand)
	if job.is_empty():
		return ""
	return "Deliver %s to %s" % [job["item"], ErrandsScript.site_name(String(job["to"]))]


func open_errand(site_id: String) -> void:
	var carried := ErrandsScript.job_by_id(errand)
	var delivering: bool = not carried.is_empty() and site_id == carried["to"]
	var job: Dictionary = carried if delivering else ErrandsScript.next_job(site_id, errands_done)
	if job.is_empty() or (not delivering and not carried.is_empty()):
		return
	var why := errand_closed_reason(site_id)
	if why != "":
		show_toast(why)
		return
	var screen: Control = ErrandScreenScript.new()
	screen.configure(job, delivering)
	screen.finished.connect(_on_errand_finished.bind(job, delivering))
	_open_overlay(screen, false)


func _on_errand_finished(accepted: bool, job: Dictionary, delivering: bool) -> void:
	close_overlay()
	if delivering:
		money += int(job["reward"]["money"])
		reputation += int(job["reward"]["reputation"])
		errand = ""
		if not errands_done.has(job["id"]):
			errands_done.append(String(job["id"]))
		show_toast("Errand done: $%d." % int(job["reward"]["money"]))
	elif accepted:
		errand = String(job["id"])
		show_toast(errand_summary() + ".")
	else:
		return
	_announce_errand()
	case_changed.emit()


# ---- records research ----------------------------------------------------

## "" when the office will take the player now, otherwise why not.
func records_closed_reason(site_id: String) -> String:
	if clock != null and not RecordsJobsScript.is_open(site_id, clock.hour):
		return RecordsJobsScript.closed_text(site_id)
	if RecordsJobsScript.next_job(site_id, records_done).is_empty():
		return "No requests today."
	return ""


func open_records(site_id: String) -> void:
	var why := records_closed_reason(site_id)
	if why != "":
		show_toast(why)
		return
	var screen: Control = RecordsScreenScript.new()
	screen.configure(site_id, RecordsJobsScript.next_job(site_id, records_done))
	screen.finished.connect(_on_records_finished)
	_open_overlay(screen, false)


func _on_records_finished(result: Dictionary) -> void:
	close_overlay()
	if clock != null and int(result["minutes"]) > 0:
		clock.pass_hours(float(result["minutes"]) / 60.0)
	if bool(result["completed"]):
		money += int(result["money"])
		reputation += int(result["reputation"])
		if not records_done.has(result["job_id"]):
			records_done.append(String(result["job_id"]))
		show_toast("Records job done: $%d" % int(result["money"]) + (" and +%d reputation." % int(result["reputation"]) if int(result["reputation"]) > 0 else "."))
	else:
		show_toast("You left the records unfinished.")
	case_changed.emit()


func _place_player(pos: Vector3, yaw: float) -> void:
	player.position = pos
	if "yaw" in player:
		player.yaw = yaw
	player.rotation.y = yaw
	if player is CharacterBody3D:
		player.velocity = Vector3.ZERO


## Fades to black, runs the action while the screen is dark, waits `hold` seconds, runs `then`
## (also in the dark), and fades back in.
func _transition(action: Callable, hold := 0.0, then := Callable()) -> void:
	if not transitions_enabled or layer == null or not is_inside_tree():
		action.call()
		if then.is_valid():
			then.call()
		_closed_at_msec = Time.get_ticks_msec()
		return
	_busy = true
	input.locked = true
	_update_hint()
	_ensure_fade()
	layer.move_child(_fade, -1)
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, FADE_OUT_SECONDS)
	tween.tween_callback(action)
	if hold > 0.0:
		tween.tween_interval(hold)
	if then.is_valid():
		tween.tween_callback(func():
			then.call()
			layer.move_child(_fade, -1))   # whatever `then` opened must not draw over the black
	tween.tween_property(_fade, "color:a", 0.0, FADE_IN_SECONDS)
	tween.tween_callback(func():
		_busy = false
		input.locked = _overlay != null
		_closed_at_msec = Time.get_ticks_msec()
		_update_hint())


func _ensure_fade() -> void:
	if _fade != null:
		return
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.anchor_right = 1.0
	_fade.anchor_bottom = 1.0
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_fade)
	_title = Label.new()
	_title.anchor_right = 1.0
	_title.anchor_bottom = 1.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.add_theme_font_size_override("font_size", 46)
	_title.add_theme_color_override("font_color", Color("#e9dfc4"))
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.visible = false
	_fade.add_child(_title)


func _show_title(text: String) -> void:
	if _title != null:
		_title.text = text
		_title.visible = true


func _hide_title() -> void:
	if _title != null:
		_title.visible = false


# ---- books and screens ---------------------------------------------------

func open_case_book(tab := "") -> void:
	StoryDataScript.set_case_file_examined(true)
	if taxi != null:
		taxi.case_file_examined = true
	var book: Control = CaseBookScreenScript.new()
	book.configure(_case_book_context(), tab)
	book.take_case_requested.connect(func(seed_value: int):
		take_case(seed_value)
		open_case_book("docket"))
	book.investigate_requested.connect(func():
		collect_all_evidence()
		open_case_book("evidence"))
	book.question_requested.connect(func(person_id: String):
		close_overlay()
		open_interview(person_id))
	book.drop_case_requested.connect(func():
		drop_case()
		open_case_book("docket"))
	book.save_requested.connect(func(slot: String):
		save_slot(slot)
		open_case_book("save"))
	book.load_requested.connect(func(slot: String): load_slot(slot))
	book.play_scene_requested.connect(func(scene_id: String):
		close_overlay()
		play_scene(scene_id))
	book.closed.connect(close_overlay)
	_set_book_on_desk(false)
	_open_overlay(book, true)


## Plays one scene of the story. With a director and a built set it plays as a cutscene in the
## world; otherwise as subtitles over a dark card.
func play_scene(scene_id: String, chapter_name := "ch01") -> bool:
	if _overlay != null or _busy:
		return false
	var chapter := StoryDataScript.load_chapter(chapter_name)
	if StoryDataScript.find_scene(chapter, scene_id).is_empty():
		show_toast("That scene is missing from the script.")
		return false
	var box: Control = DialogueBoxScript.new()
	var staged: bool = director != null and director.has_set(scene_id)
	box.finished.connect(_on_story_dialogue_finished.bind(scene_id, chapter, staged), CONNECT_ONE_SHOT)
	if staged:
		_transition(Callable(director, "prepare").bind(scene_id), 0.5,
			Callable(self, "_open_story_dialogue").bind(box, chapter, scene_id, staged))
	else:
		_open_story_dialogue(box, chapter, scene_id, staged)
	return true


func _open_story_dialogue(box: Control, chapter: Dictionary, scene_id: String, staged: bool) -> void:
	box.cinematic = staged
	if staged:
		box.speaker_lead = director.speaker_lead(scene_id)
		box.beat_shown.connect(director.on_beat)
	box.setup(chapter, scene_id)
	_set_book_on_desk(false)
	_open_overlay(box, false, true)


func _on_story_dialogue_finished(result: Dictionary, scene_id: String, chapter: Dictionary, staged: bool) -> void:
	if staged:
		_transition(Callable(self, "_cleanup_story_scene").bind(scene_id), 0.2,
			Callable(self, "_complete_story_scene").bind(result, chapter, scene_id))
	else:
		close_overlay()
		_complete_story_scene(result, chapter, scene_id)


func _cleanup_story_scene(scene_id: String) -> void:
	close_overlay()
	director.cleanup(scene_id)


func _complete_story_scene(result: Dictionary, chapter: Dictionary, scene_id: String) -> void:
	story_scene_finished.emit(result)
	_maybe_credits(chapter, scene_id)


## A chapter marks the scene that ends the story with "credits_after": "<scene id>" in its data.
func _maybe_credits(chapter: Dictionary, scene_id: String) -> void:
	if String(chapter.get("credits_after", "")) == scene_id and is_inside_tree():
		await get_tree().create_timer(1.0).timeout
		play_credits()


## Rolls the end credits over black. Returns false if another screen is open.
func play_credits() -> bool:
	if _overlay != null or _busy:
		return false
	var credits: Control = CreditsScreenScript.new()
	credits.finished.connect(func():
		close_overlay()
		credits_finished.emit())
	_set_book_on_desk(false)
	_open_overlay(credits, false, true)
	return true


## Plays scenes one after another, recording each as seen.
func play_story(scene_ids: Array) -> void:
	_story_queue.clear()
	for scene_id in scene_ids:
		_story_queue.append(String(scene_id))
	_play_next_story_scene()


## Whether a story scene could start right now: no screen open, no fade, no trial, and no chain of
## scenes under way (including the pause between two scenes). The story missions ask this.
func can_play_story() -> bool:
	return _overlay == null and not _busy and not _in_court and _queued_scene_id.is_empty() and not _story_gap


func _play_next_story_scene() -> void:
	if _story_queue.is_empty():
		_queued_scene_id = ""
		return
	_queued_scene_id = _story_queue.pop_front()
	if not play_scene(_queued_scene_id):
		_story_queue.push_front(_queued_scene_id)
		return
	story_scene_finished.connect(_on_story_queue_scene_finished, CONNECT_ONE_SHOT)


func _on_story_queue_scene_finished(_result: Dictionary) -> void:
	if not _queued_scene_id.is_empty():
		StoryDataScript.mark_seen(_queued_scene_id)
	_queued_scene_id = ""
	if not _story_queue.is_empty():
		_story_gap = true
		await get_tree().create_timer(1.2).timeout
		_story_gap = false
		_play_next_story_scene()


## The opening of the game: the first two scenes of Chapter One, once.
func play_opening_if_new() -> void:
	var seen := StoryDataScript.seen_scenes()
	var todo: Array = []
	for id in ["scene01", "scene02"]:
		if not (id in seen):
			todo.append(id)
	play_story(todo)


## The director's way in and out of the sets (the manager owns the interior and court state).
func enter_stage_courtroom() -> void:
	_enter_courtroom_view()


func leave_stage_courtroom() -> void:
	_leave_courtroom_view()


var _set_was_inside := false


func enter_stage_office() -> void:
	_set_street_rendered(false)
	_set_interior(true)
	_apply_indoor_look(true)


## Small story sets (hotel lobby, Sloane's office): the street and player are hidden and the look is indoor.
func enter_stage_set() -> void:
	_set_was_inside = inside_office
	_set_street_rendered(false)
	_set_interior(true)
	_apply_indoor_look(true)


func leave_stage_set() -> void:
	_set_street_rendered(true)
	_set_interior(_set_was_inside)
	_apply_indoor_look(_set_was_inside)
	restore_player_camera()


## After the office scene: the player stands in the office with control and the case file on the desk.
func finish_office_cutscene() -> void:
	_set_street_rendered(true)
	_place_player(office.spawn_position(), office.spawn_yaw())
	_set_interior(true)
	_apply_indoor_look(true)
	restore_player_camera()


func restore_player_camera() -> void:
	if player != null and player.get("camera") != null:
		player.camera.make_current()


func open_law_book() -> void:
	var law = GameDataScript.load_json("law_book")
	if law == null:
		show_toast("The law book is missing from the shelf.")
		return
	var book: Control = LawBookScreenScript.new()
	book.configure(law)
	book.closed.connect(close_overlay)
	_set_prop_visible("law", false)
	_open_overlay(book, true)


func enter_court() -> void:
	if not has_case():
		show_toast("No case on the docket. Take one at your office.")
		return
	if collected.is_empty():
		show_toast("You have no evidence yet. Gather it first.")
		return
	if bool(case_data.get("client_guilty", false)):
		if not InterviewScript.knows_guilt(case_data, interviews, collected):
			show_toast("Your client's story does not add up. Question them first.")
			return
		open_guilty_options()
		return
	start_trial("innocent")


## What the trial starts from: the case with the trial mode, the jury's head start and the evidence you may use.
func trial_setup(mode: String) -> Dictionary:
	var c: Dictionary = case_data.duplicate(true)
	var t: Dictionary = c["trial"]
	t["mode"] = mode
	var start := float(t["start_jury"])
	if mode == "facts":
		start = float(t["facts_start"])
	elif mode == "tricks":
		start = float(t["tricks_start"])
	var late := clampi((_day() - trial_day) * LATE_PENALTY_PER_DAY, 0, LATE_PENALTY_CAP) if trial_day > 0 else 0
	start -= late
	if String(case_data.get("client_profile", {}).get("lie", "")) != "" and not InterviewScript.lie_caught(interviews):
		start -= LIE_PENALTY
	t["start_jury"] = maxf(0.0, start)
	var usable: Array = []
	for id in collected:
		var keep := true
		if mode != "innocent":
			for clue in case_data["clues"]:
				if clue["id"] == id and clue["role"] == "key" and String(clue["flaw"]) == "":
					keep = false
		if keep:
			usable.append(id)
	return {"case": c, "collected": usable, "late": late}


func start_trial(mode: String) -> void:
	_pending_trial = trial_setup(mode)
	if courtroom == null:
		_open_court_screen()
		return
	var title := "THE PEOPLE\nv.\n%s" % String(case_data["client"]["name"]).to_upper()
	_transition(func():
		_enter_courtroom_view()
		_show_title(title),
		COURT_TITLE_SECONDS,
		func():
			_hide_title()
			_open_court_screen())


func _open_court_screen() -> void:
	var court: Control = CourtroomScreenScript.new()
	court.finished.connect(_on_verdict)
	if courtroom != null:
		court.staged.connect(courtroom.stage_event)
	if _pending_trial.is_empty():
		_pending_trial = trial_setup("innocent")
	court.setup(_pending_trial["case"], _pending_trial["collected"])
	_open_overlay(court, courtroom != null, courtroom != null)


# ---- a guilty client -----------------------------------------------------

func open_guilty_options() -> void:
	var screen: Control = GuiltyOptionsScreenScript.new()
	screen.configure(String(case_data["client"]["name"]))
	screen.chosen.connect(resolve_guilty)
	screen.closed.connect(close_overlay)
	_open_overlay(screen, false)


## The four ways out of a case you know you cannot honestly win. The trial ones start a trial.
func resolve_guilty(kind: String) -> void:
	match kind:
		"plead":
			_close_case_without_trial("plea", PLEA_REPUTATION, PLEA_MONEY, 1,
					"The deal is struck. %s pleads, takes the lesser charge, and you get a small fee." % case_data["client"]["name"])
		"withdraw":
			_close_case_without_trial("withdrawn", WITHDRAW_REPUTATION, 0, 1,
					"You withdraw. No fee, but you can look yourself in the mirror.")
		"facts":
			close_overlay()
			start_trial("facts")
		"tricks":
			close_overlay()
			start_trial("tricks")


func _close_case_without_trial(result: String, rep_delta: int, money_delta: int, integrity_delta: int, text: String) -> void:
	reputation += rep_delta
	money += money_delta
	integrity += integrity_delta
	var verdict := {"result": result, "text": text, "reputation_delta": rep_delta,
			"money_delta": money_delta, "integrity_delta": integrity_delta}
	_record_closed(result)
	close_overlay()
	case_changed.emit()
	case_finished.emit(verdict)
	show_toast(text)


func _record_closed(result: String) -> void:
	closed_cases.append({"seed": str(case_data["seed"]), "crime": String(case_data["crime"]["label"]), "result": result})
	while closed_cases.size() > LEDGER_LIMIT:
		closed_cases.pop_front()
	case_data = {}
	_reset_case_work()
	_pending_trial = {}


# ---- questioning ---------------------------------------------------------

func open_interview(person_id: String) -> void:
	if not has_case():
		return
	var p := InterviewScript.person(case_data, person_id)
	if p.is_empty():
		return
	var screen: Control = InterviewScreenScript.new()
	screen.configure(p, InterviewScript.opening(case_data, person_id),
			InterviewScript.is_clammed(interviews, person_id, _day()))
	screen.tone_chosen.connect(func(tone: String):
		screen.show_reply(tone, ask_person(person_id, tone)))
	screen.closed.connect(func():
		close_overlay()
		open_case_book("witnesses"))
	_open_overlay(screen, false)


## One question to a witness or the client. A new exhibit is added to the case when the story changes.
func ask_person(person_id: String, tone: String) -> Dictionary:
	var result := InterviewScript.ask(case_data, person_id, tone, interviews, _day())
	var clue_id := String(result["clue_id"])
	if clue_id != "" and not collected.has(clue_id):
		collected.append(clue_id)
		result["text"] = String(result["text"]) + "\n(New exhibit added to your case.)"
	case_changed.emit()
	return result


# ---- searching scenes ----------------------------------------------------

## The scene of the open case at the place you are standing, if it still has spots left to search.
func _scene_here() -> Dictionary:
	if not has_case() or active_site == "":
		return {}
	for scene in case_data["scenes"]:
		if String(scene.get("site", "")) == active_site:
			for spot in scene["spots"]:
				if not spots_searched.has(spot["id"]):
					return scene
	return {}


func scene_by_id(scene_id: String) -> Dictionary:
	for scene in case_data.get("scenes", []):
		if scene["id"] == scene_id:
			return scene
	return {}


func open_scene_search(scene_id: String) -> void:
	var scene := scene_by_id(scene_id)
	if scene.is_empty():
		return
	var screen: Control = SceneSearchScreenScript.new()
	screen.configure(scene, _spot_results(scene))
	screen.spot_chosen.connect(func(spot_id: String):
		var r := search_spot(scene_id, spot_id)
		screen.show_result(spot_id, String(r["text"])))
	screen.closed.connect(close_overlay)
	_open_overlay(screen, false)


func _spot_results(scene: Dictionary) -> Dictionary:
	var out := {}
	for spot in scene["spots"]:
		if spots_searched.has(spot["id"]):
			var clue_id := String(spot["clue_id"])
			out[spot["id"]] = "You found something. It is in your evidence." if clue_id != "" else String(spot["empty"])
	return out


## Searches one spot. Some cost an hour. Returns {found, text, clue_id}.
func search_spot(scene_id: String, spot_id: String) -> Dictionary:
	var scene := scene_by_id(scene_id)
	for spot in scene.get("spots", []):
		if spot["id"] != spot_id:
			continue
		if spots_searched.has(spot_id):
			return {"found": false, "text": "You have already searched there.", "clue_id": ""}
		spots_searched.append(spot_id)
		if float(spot["cost"]) > 0.0 and clock != null:
			clock.pass_hours(float(spot["cost"]))
		var clue_id := String(spot["clue_id"])
		var result := {"found": false, "text": String(spot["empty"]), "clue_id": ""}
		if clue_id != "":
			if not collected.has(clue_id):
				collected.append(clue_id)
			var text := ""
			for clue in case_data["clues"]:
				if clue["id"] == clue_id:
					text = String(clue["text"])
			result = {"found": true, "text": "Found: %s" % text, "clue_id": clue_id}
		case_changed.emit()
		return result
	return {"found": false, "text": "There is nothing there.", "clue_id": ""}


## Switches the view to the 3D courtroom (camera, indoor light, no rain).
func _enter_courtroom_view() -> void:
	_in_court = true
	_set_street_rendered(false)
	_apply_indoor_look(true)
	courtroom.make_camera_current()
	courtroom.cut_to("wide", 0.0)


func _leave_courtroom_view() -> void:
	_in_court = false
	_set_street_rendered(true)
	if player != null and player.get("camera") != null:
		player.camera.make_current()
	_apply_indoor_look(inside_office)


## The street is out of sight in court, so it is not drawn or updated there (saves a lot on a phone).
func _set_street_rendered(on: bool) -> void:
	for node in [city, player]:
		if node != null and is_instance_valid(node) and node is Node3D:
			node.visible = on
			node.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


func _apply_indoor_look(inside: bool) -> void:
	if rain != null:
		if "indoors" in rain:
			rain.indoors = inside
		rain.emitting = not inside
	if atmosphere != null:
		atmosphere.set_interior(inside)


func close_overlay() -> void:
	if _overlay == null:
		return
	if _in_court:
		_leave_courtroom_view()
	_overlay.queue_free()
	_overlay = null
	_screen = null
	_set_prop_visible("case", true)
	_set_prop_visible("law", true)
	input.locked = _busy
	_closed_at_msec = Time.get_ticks_msec()
	overlay_closed.emit()
	_update_hint()


func show_toast(text: String) -> void:
	last_toast = text
	if layer == null:
		return
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	if _toast != null and is_instance_valid(_toast):
		_toast.queue_free()
	var label := _make_label(0.78, 0.88)
	label.text = text
	layer.add_child(label)
	_toast = label
	_toast_tween = create_tween()
	_toast_tween.tween_interval(TOAST_SECONDS)
	_toast_tween.tween_callback(_clear_toast)


func _clear_toast() -> void:
	if _toast != null and is_instance_valid(_toast):
		_toast.queue_free()
	_toast = null
	_toast_tween = null


func _case_book_context() -> Dictionary:
	var rows: Array = []
	for slot in [AUTOSAVE_SLOT] + MANUAL_SLOTS:
		var result: Dictionary = SaveGameScript.read_slot(slot)
		rows.append({
			"slot": slot, "label": slot_label(slot), "status": result["status"],
			"summary": SaveGameScript.describe(result["data"]) if result["status"] == "ok" else "",
			"can_save": slot != AUTOSAVE_SLOT,
		})
	var chapter := StoryDataScript.load_chapter("ch01")
	var scenes: Array = []
	for scene in StoryDataScript.scene_list(chapter):
		scenes.append({"id": scene["id"], "label": "%d. %s" % [scene["number"], scene["title"]]})
	return {"case": case_data, "collected": collected, "reputation": reputation,
			"money": money, "closed_cases": closed_cases, "saves": rows,
			"day_text": trial_text(), "client_known_guilty": InterviewScript.knows_guilt(case_data, interviews, collected) if has_case() else false,
			"interviewed": interviews.keys(), "integrity": integrity,
			"scenes": [], "story_title": String(chapter.get("subtitle", ""))}


## "Trial in 4 days", "Trial today" or "Trial overdue by 2 days".
func trial_text() -> String:
	if not has_case():
		return ""
	var d := days_to_trial()
	if d > 1:
		return "Trial in %d days" % d
	if d == 1:
		return "Trial tomorrow"
	if d == 0:
		return "Trial today"
	return "Trial overdue by %d %s" % [-d, "day" if d == -1 else "days"]


func _set_book_on_desk(shown: bool) -> void:
	_set_prop_visible("case", shown)


func _set_prop_visible(book_id: String, shown: bool) -> void:
	if office != null:
		office.set_book_visible(book_id, shown)


# ---- saving and loading --------------------------------------------------
## A save holds reputation, money, the ledger of closed cases, the active case as its
## seed plus the evidence collected, and where the player stands. The case itself is
## rebuilt from the seed. An open trial is not saved: leaving court means it starts again.

func make_snapshot() -> Dictionary:
	var snap := {
		"version": SaveGameScript.VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"reputation": reputation,
		"money": money,
		"ledger": closed_cases.duplicate(true),
		"case": null,
		"records_done": records_done.duplicate(),
		"outfit": outfit,
		"outfits_owned": outfits_owned.duplicate(),
		"errand": errand,
		"errands_done": errands_done.duplicate(),
		"integrity": integrity,
	}
	if has_case():
		snap["case"] = {
			"seed": str(case_data["seed"]),
			"collected": collected.duplicate(),
			"interviews": interviews.duplicate(true),
			"spots": spots_searched.duplicate(),
			"trial_day": trial_day,
			"fingerprint": SaveGameScript.fingerprint(case_data),
		}
	if clock != null:
		snap["world"] = clock.get_state()
	if player != null:
		var yaw := 0.0
		if "yaw" in player:
			yaw = float(player.yaw)
		snap["player"] = {"x": player.position.x, "y": player.position.y,
				"z": player.position.z, "yaw": yaw}
	return snap


func save_slot(slot: String, announce := true) -> bool:
	var err := SaveGameScript.write_slot(slot, make_snapshot())
	if err != OK:
		show_toast("Could not save (error %d)." % err)
		return false
	if announce:
		show_toast("Saved to %s." % slot_label(slot))
	return true


func autosave() -> void:
	autosave_count += 1
	save_slot(AUTOSAVE_SLOT, false)


func load_slot(slot: String, announce := true) -> bool:
	var result: Dictionary = SaveGameScript.read_slot(slot)
	if result["status"] == "empty":
		show_toast("%s is empty." % slot_label(slot))
		return false
	if result["status"] == "damaged":
		show_toast("%s is damaged (%s). Nothing was changed." % [slot_label(slot), result["error"]])
		return false
	_loading = true
	var note := _apply_snapshot(result["data"])
	_loading = false
	close_overlay()
	if announce or note != "":
		show_toast(note if note != "" else "Loaded %s." % slot_label(slot))
	return true


func slot_label(slot: String) -> String:
	if slot == AUTOSAVE_SLOT:
		return "Autosave"
	return "Slot " + slot.trim_prefix("slot")


## Returns a note for the player when something in the save no longer matches the game data.
func _apply_snapshot(data: Dictionary) -> String:
	var note := ""
	if clock != null and data.get("world") is Dictionary:
		clock.set_state(data["world"])
	reputation = int(data["reputation"])
	money = int(data["money"])
	records_done = []
	for id in data.get("records_done", []):
		records_done.append(String(id))
	errands_done = []
	for id in data.get("errands_done", []):
		errands_done.append(String(id))
	errand = String(data.get("errand", ""))
	if ErrandsScript.job_by_id(errand).is_empty() or errands_done.has(errand):
		errand = ""
	outfits_owned = []
	for id in data.get("outfits_owned", []):
		if OutfitsScript.is_known(String(id)):
			outfits_owned.append(String(id))
	outfit = String(data.get("outfit", OutfitsScript.DEFAULT_ID))
	if not OutfitsScript.is_known(outfit):
		outfit = OutfitsScript.DEFAULT_ID
	_apply_outfit()
	integrity = int(data.get("integrity", 0))
	closed_cases = []
	for entry in data.get("ledger", []):
		closed_cases.append({"seed": String(entry["seed"]), "crime": String(entry["crime"]), "result": String(entry["result"])})
	case_data = {}
	_reset_case_work()
	var saved_case = data.get("case")
	if saved_case != null:
		var rebuilt: Dictionary = CaseGeneratorScript.generate(int(String(saved_case["seed"])))
		if rebuilt.is_empty():
			note = "The saved case could not be rebuilt, so it was dropped."
		else:
			case_data = rebuilt
			var valid_ids := {}
			for clue in rebuilt["clues"]:
				valid_ids[clue["id"]] = true
			for id in saved_case["collected"]:
				if valid_ids.has(id) and not collected.has(id):
					collected.append(id)
			trial_day = int(saved_case.get("trial_day", 0))
			var known_spots := {}
			for scene in rebuilt["scenes"]:
				for spot in scene["spots"]:
					known_spots[spot["id"]] = true
			for id in saved_case.get("spots", []):
				if known_spots.has(id) and not spots_searched.has(id):
					spots_searched.append(id)
			var saved_log = saved_case.get("interviews", {})
			if saved_log is Dictionary:
				for who in saved_log:
					if InterviewScript.person(rebuilt, String(who)).is_empty():
						continue
					var e: Dictionary = InterviewScript.entry(interviews, String(who))
					var row: Dictionary = saved_log[who]
					e["clam_day"] = int(row.get("clam_day", -1))
					e["confessed"] = bool(row.get("confessed", false))
					e["lie_caught"] = bool(row.get("lie_caught", false))
					for id in row.get("revealed", []):
						if valid_ids.has(id):
							e["revealed"].append(String(id))
			if SaveGameScript.fingerprint(rebuilt) != String(saved_case["fingerprint"]):
				note = "The case file was updated since you saved. Evidence was matched up as far as possible."
	var p = data.get("player")
	if player != null and p != null:
		_place_player(Vector3(float(p["x"]), float(p["y"]), float(p["z"])), float(p["yaw"]))
	if player != null and office != null:
		_set_interior(player.position.distance_to(office.position) < OFFICE_NEAR_DISTANCE)
	if player != null and home != null:
		var near_home := player.position.distance_to(home.position) < HOME_NEAR_DISTANCE
		if near_home or inside_home:
			_set_home_interior(near_home)
	case_changed.emit()
	_announce_errand()
	return note


func _on_case_changed() -> void:
	if autosave_enabled and not _loading:
		autosave()


func _notification(what: int) -> void:
	# Android: the app being backgrounded or closed is the last chance to save.
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if autosave_enabled and not _loading and is_inside_tree():
			autosave()


# ---- internals -----------------------------------------------------------

func _on_interact() -> void:
	if _overlay != null or _busy:
		return
	if vehicles != null and vehicles.interact():
		return
	if taxi != null and not taxi.prompt_info().is_empty():
		taxi.begin_trip()
		return
	if Time.get_ticks_msec() - _closed_at_msec < REOPEN_COOLDOWN_MSEC:
		return
	if inside_office:
		if active_hotspot == "door":
			exit_office()
		elif active_hotspot == "desk":
			open_case_book()
		elif active_hotspot == "shelf":
			open_law_book()
	elif inside_home:
		if active_hotspot == "door":
			exit_home()
		elif active_hotspot == "bed":
			open_bed()
		elif active_hotspot == "wardrobe":
			open_wardrobe()
	elif active_site == OFFICE_SITE:
		enter_office()
	elif active_site == HOME_SITE and home != null:
		enter_home()
	elif not _scene_here().is_empty():
		open_scene_search(String(_scene_here()["id"]))
	elif _is_errand_stop():
		open_errand(active_site)
	elif RecordsJobsScript.is_records_site(active_site):
		open_records(active_site)
	elif active_site == COURT_SITE:
		enter_court()


func _is_errand_stop() -> bool:
	return not _errand_prompt().is_empty()


func _on_site_entered(site_id: String) -> void:
	active_site = site_id
	_update_hint()


func _on_site_exited(site_id: String) -> void:
	if active_site == site_id:
		active_site = ""
	_update_hint()


func _on_hotspot_entered(hotspot_id: String) -> void:
	active_hotspot = hotspot_id
	_update_hint()


func _on_hotspot_exited(hotspot_id: String) -> void:
	if active_hotspot == hotspot_id:
		active_hotspot = ""
	_update_hint()


## Closes the open screen. Leaving the courtroom fades; `after` runs once the street is back.
func _close_with_fade(after := Callable()) -> void:
	if _busy:
		return
	if _in_court:
		_transition(close_overlay, 0.0, after)
	else:
		close_overlay()
		if after.is_valid():
			after.call()


func _on_verdict(verdict: Dictionary) -> void:
	reputation += int(verdict["reputation_delta"])
	money += int(verdict["money_delta"])
	integrity += int(verdict.get("integrity_delta", 0))
	_record_closed(String(verdict["result"]))
	case_changed.emit()
	_close_with_fade(func():
		case_finished.emit(verdict)
		show_toast(String(verdict["text"])))


func _open_overlay(screen: Control, is_book: bool, bare := false) -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	_screen = screen
	_overlay = _wrap_book(screen) if (is_book or bare) else _wrap_dim(screen)
	if layer != null:
		layer.add_child(_overlay)
	input.locked = true
	overlay_opened.emit()
	_update_hint()


func _unhandled_key_input(event: InputEvent) -> void:
	if _overlay == null:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_close_with_fade()
		get_viewport().set_input_as_handled()


## Books fill the screen themselves (dark desk, lamplight), so they only need a full-screen holder.
func _wrap_book(screen: Control) -> Control:
	var root := Control.new()
	root.name = "BookOverlay"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.anchor_right = 1.0
	root.anchor_bottom = 1.0
	var th := Theme.new()
	th.default_font_size = 22
	root.theme = th
	root.add_child(screen)
	return root


func _wrap_dim(screen: Control) -> Control:
	var root := Control.new()
	root.name = "CaseOverlay"
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	var th := Theme.new()
	th.default_font_size = 24
	root.theme = th
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.07, 0.88)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_child(screen)
	root.add_child(margin)
	return root


func _make_label(top: float, bottom: float) -> Label:
	var label := Label.new()
	label.anchor_left = 0.1
	label.anchor_right = 0.9
	label.anchor_top = top
	label.anchor_bottom = bottom
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## The prompt depends on where you stand (the car's reach, a site), so it is re-checked every frame
## and only redrawn when what it should say has changed.
var _shown_prompt: Dictionary = {}


func _process(_delta: float) -> void:
	if _prompt == null:
		return
	if prompt_info() != _shown_prompt:
		_update_hint()


func _update_hint() -> void:
	if _prompt == null:
		return
	var info := prompt_info()
	_shown_prompt = info
	if info.is_empty():
		_prompt.clear()
	else:
		_prompt.show_prompt(info["verb"], info["detail"], info["available"])
