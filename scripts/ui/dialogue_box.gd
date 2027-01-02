extends Control
## Plays one story scene: letterbox bars, a bottom panel with the speaker and the line, choices,
## title cards, objective banners and the recorded voice. Tap or press E, Space or Enter to go on;
## number keys pick a choice.

signal finished(result: Dictionary)
## Fired as each beat appears, so a director can cut the camera to the speaker.
signal beat_shown(beat: Dictionary)

const RunnerScript := preload("res://scripts/story/dialogue_runner.gd")
const StoryDataScript := preload("res://scripts/story/story_data.gd")

const GOLD := Color("#d9b45a")
const PAPER := Color("#f1e8cf")
const DIM := Color("#8d8574")
const PANEL_RATIO := 0.40
const CHARS_PER_SECOND := 55.0
const AUTO_GAP := 0.7

## Seconds the camera gets to glide toward a new speaker before the line appears (0 = no wait).
## The story director sets it per scene.
var speaker_lead := 0.0
var _last_spk := ""
var _leading := false

var runner: RefCounted
## True when the scene plays over a live staged set: no dimming, wide bars, a lower subtitle panel.
var cinematic := false
var auto_advance := false
var current: Dictionary = {}
var done := false
var result: Dictionary = {}

var _back: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _panel: PanelContainer
var _name_label: Label
var _text_label: Label
var _cue_label: Label
var _hint: Label
var _choices: VBoxContainer
var _place_label: Label
var _card: Control
var _card_label: Label
var _banner: Label
var _auto_button: Button
var _skip_button: Button
var _voice: AudioStreamPlayer
var _clips: Array = []
var _typing: Tween
var _wait: Tween
var _pulse := 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func _build() -> void:
	_back = ColorRect.new()
	_back.color = Color(0.02, 0.02, 0.03, 0.55)
	_back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_back)
	_bar_top = _bar(true)
	_bar_bottom = _bar(false)
	_place_label = Label.new()
	_place_label.position = Vector2(28, 14)
	_place_label.add_theme_font_size_override("font_size", 20)
	_place_label.add_theme_color_override("font_color", DIM)
	_place_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_place_label)

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 1.0 - PANEL_RATIO
	_panel.anchor_bottom = 1.0
	_panel.offset_left = 20
	_panel.offset_right = -20
	_panel.offset_bottom = -16
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.04, 0.92)
	style.border_color = GOLD.darkened(0.4)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.gui_input.connect(_on_panel_input)
	add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)
	_cue_label = _label(18, DIM)
	_cue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_cue_label)
	_name_label = _label(26, GOLD)
	col.add_child(_name_label)
	_text_label = _label(27, PAPER)
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_text_label)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 6)
	col.add_child(_choices)
	_hint = _label(22, GOLD)
	_hint.text = "▼"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(_hint)

	_auto_button = _small_button("Auto: off", Vector2(-250, 12))
	_auto_button.pressed.connect(_toggle_auto)
	_skip_button = _small_button("Skip", Vector2(-110, 12))
	_skip_button.pressed.connect(skip_scene)

	_card = ColorRect.new()
	(_card as ColorRect).color = Color(0, 0, 0, 0.94)
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.visible = false
	add_child(_card)
	_card_label = Label.new()
	_card_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_card_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_card_label.add_theme_font_size_override("font_size", 44)
	_card_label.add_theme_color_override("font_color", PAPER)
	_card_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_card_label)

	_banner = Label.new()
	_banner.anchor_left = 0.1
	_banner.anchor_right = 0.9
	_banner.anchor_top = 0.12
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_banner.add_theme_font_size_override("font_size", 30)
	_banner.add_theme_color_override("font_color", GOLD)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_banner.add_theme_constant_override("outline_size", 8)
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_banner)

	_voice = AudioStreamPlayer.new()
	_voice.finished.connect(_on_voice_finished)
	add_child(_voice)


func _bar(top: bool) -> ColorRect:
	var bar := ColorRect.new()
	bar.color = Color.BLACK
	bar.anchor_right = 1.0
	if top:
		bar.anchor_bottom = 0.0
		bar.offset_bottom = 54
	else:
		bar.anchor_top = 1.0
		bar.anchor_bottom = 1.0
		bar.offset_top = -10
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	return bar


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _small_button(text: String, offset: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = offset.x
	b.offset_top = offset.y
	b.offset_right = offset.x + (130 if text.begins_with("Auto") else 90)
	b.offset_bottom = offset.y + 34
	b.add_theme_font_size_override("font_size", 18)
	b.focus_mode = Control.FOCUS_NONE
	add_child(b)
	return b


# ---- running ---------------------------------------------------------------

func setup(chapter: Dictionary, scene_id: String) -> bool:
	runner = RunnerScript.new()
	if not runner.start(chapter, scene_id):
		return false
	_apply_style()
	var scene: Dictionary = runner.scene
	_place_label.text = "%s · %s" % [String(scene["title"]), String(scene["place"])] if String(scene["place"]) != "" else String(scene["title"])
	# Voices and tweens need the box inside the tree, so a box set up early starts when it arrives.
	if is_node_ready():
		_advance_beat()
	else:
		ready.connect(_advance_beat, CONNECT_ONE_SHOT)
	return true


func _apply_style() -> void:
	_back.color.a = 0.0 if cinematic else 0.55
	_bar_top.offset_bottom = 64 if cinematic else 54
	_bar_bottom.offset_top = -64 if cinematic else -10
	_panel.offset_bottom = -72 if cinematic else -16
	_place_label.position.y = 20 if cinematic else 14
	_set_panel_height(false)


func _set_panel_height(for_choice: bool) -> void:
	var ratio := PANEL_RATIO
	if cinematic:
		ratio = 0.36 if for_choice else 0.27
	_panel.anchor_top = 1.0 - ratio


func _advance_beat() -> void:
	_stop_voice()
	_cancel_wait()
	_leading = false
	if done:
		return
	current = runner.next_beat()
	_card.visible = false
	_banner.visible = false
	beat_shown.emit(current)
	match String(current["kind"]):
		"line":
			_show_line()
		"choice":
			_show_choice()
		"title":
			_show_card(String(current["text"]), 2.4)
		"objective":
			_show_banner("NEW OBJECTIVE\n" + String(current["text"]))
		"interaction":
			_show_banner(String(current["text"]))
		"end":
			_finish(bool(current.get("failed", false)))


func _show_line() -> void:
	_choices_clear()
	_set_panel_height(false)
	_panel.visible = true
	_name_label.text = String(current["name"])
	_name_label.add_theme_color_override("font_color", GOLD if String(current["spk"]) != "NARR" else DIM)
	_cue_label.text = ", ".join(PackedStringArray(current["cues"]))
	_cue_label.visible = _cue_label.text != ""
	_text_label.text = String(current["text"])
	_text_label.visible_characters = 0
	_hint.visible = false
	var spk := String(current["spk"])
	var lead := speaker_lead if (_last_spk != "" and spk != _last_spk) else 0.0
	_last_spk = spk
	var pause := float(current["pause"])
	if lead > 0.0:
		# The camera turns to the new speaker first; the words come a moment later.
		_leading = true
		_panel.visible = false
		_wait = create_tween()
		_wait.tween_interval(lead)
		_wait.tween_callback(_end_lead)
		if pause > 0.0:
			_wait.tween_interval(minf(pause, 3.0))
		_wait.tween_callback(_begin_line)
	elif pause > 0.0:
		_wait = create_tween()
		_wait.tween_interval(minf(pause, 3.0))
		_wait.tween_callback(_begin_line)
	else:
		_begin_line()


func _end_lead() -> void:
	_leading = false
	_panel.visible = true


func _begin_line() -> void:
	_clips = (current["clips"] as Array).duplicate()
	_play_next_clip()
	var count := String(current["text"]).length()
	var seconds := count / CHARS_PER_SECOND
	if _clips.size() > 0 and _voice.stream != null:
		seconds = maxf(seconds, _voice.stream.get_length() * 0.9)
	_typing = create_tween()
	_typing.tween_property(_text_label, "visible_characters", count, seconds)
	_typing.tween_callback(_line_ready)


func _line_ready() -> void:
	_text_label.visible_characters = -1
	_hint.visible = true
	if auto_advance and not _voice.playing:
		_auto_wait()


func _play_next_clip() -> void:
	if _clips.is_empty():
		return
	var path := String(_clips.pop_front())
	var stream = load(path)
	if stream is AudioStream:
		_voice.stream = stream
		_voice.play()
	else:
		_play_next_clip()


func _on_voice_finished() -> void:
	if not _clips.is_empty():
		_play_next_clip()
	elif auto_advance and current.get("kind", "") == "line" and not _typing_running():
		_auto_wait()


func _typing_running() -> bool:
	return _typing != null and _typing.is_valid() and _typing.is_running()


func _auto_wait() -> void:
	_cancel_wait()
	_wait = create_tween()
	_wait.tween_interval(AUTO_GAP)
	_wait.tween_callback(advance)


func _show_choice() -> void:
	_set_panel_height(true)
	_panel.visible = true
	_name_label.text = "Arthur Bell"
	_name_label.add_theme_color_override("font_color", GOLD)
	_cue_label.visible = false
	_text_label.text = "What do you say?"
	_text_label.visible_characters = -1
	_hint.visible = false
	_choices_clear()
	var options: Array = current["options"]
	for i in options.size():
		var b := Button.new()
		b.text = "%d.  %s" % [i + 1, options[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 23)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(choose.bind(i))
		_choices.add_child(b)


func _choices_clear() -> void:
	for c in _choices.get_children():
		c.queue_free()
		_choices.remove_child(c)


func _show_card(text: String, seconds: float) -> void:
	_panel.visible = false
	_card_label.text = text
	_card.visible = true
	_cancel_wait()
	_wait = create_tween()
	_wait.tween_interval(seconds)
	_wait.tween_callback(advance)


func _show_banner(text: String) -> void:
	_set_panel_height(false)
	_banner.text = text
	_banner.visible = true
	_cue_label.visible = false
	_text_label.text = ""
	_hint.visible = true
	_name_label.text = ""
	_choices_clear()
	_panel.visible = true


func _finish(failed: bool) -> void:
	done = true
	_stop_voice()
	result = {"scene_id": String(runner.scene["id"]), "flags": runner.flags,
			"objectives": runner.objectives, "failed": failed}
	finished.emit(result)


# ---- input -----------------------------------------------------------------

## Go on: finish typing the line first, then move to the next beat.
func advance() -> void:
	if done:
		return
	var kind := String(current.get("kind", ""))
	if kind == "choice":
		return
	if _leading:
		_cancel_wait()
		_end_lead()
		_begin_line()
		return
	if kind == "line" and _typing_running():
		_typing.kill()
		_line_ready_manual()
		return
	_advance_beat()


func _line_ready_manual() -> void:
	_text_label.visible_characters = -1
	_hint.visible = true


func choose(index: int) -> void:
	if String(current.get("kind", "")) != "choice":
		return
	runner.choose(index, current["options"])
	_advance_beat()


func skip_scene() -> void:
	if done:
		return
	_cancel_wait()
	_stop_voice()
	while not runner.is_finished():
		var beat: Dictionary = runner.next_beat()
		if String(beat["kind"]) == "choice":
			runner.choose(0, beat["options"])
	_finish(false)


func _toggle_auto() -> void:
	auto_advance = not auto_advance
	_auto_button.text = "Auto: on" if auto_advance else "Auto: off"
	if auto_advance and current.get("kind", "") == "line" and not _typing_running() and not _voice.playing:
		_auto_wait()


func _on_panel_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		advance()
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		advance()
		get_viewport().set_input_as_handled()
	elif key >= KEY_1 and key <= KEY_9 and String(current.get("kind", "")) == "choice":
		var idx := key - KEY_1
		if idx < (current["options"] as Array).size():
			choose(idx)
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_pulse += delta
	if _hint != null and _hint.visible:
		_hint.modulate.a = 0.55 + 0.45 * sin(_pulse * 4.0)


func _stop_voice() -> void:
	_clips = []
	if _voice != null and _voice.playing:
		_voice.stop()


func _cancel_wait() -> void:
	if _wait != null and _wait.is_valid():
		_wait.kill()


## What a test (or a screenshot) wants to know.
func shown_text() -> String:
	return "%s: %s" % [_name_label.text, _text_label.text]
