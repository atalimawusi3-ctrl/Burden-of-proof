extends "res://scripts/ui/book_view.gd"
## The law book from the bookcase. Chapters and entries come from data/cases/law_book.json.
## An entry with empty text shows a blank ruled page: the wording is only filled in once the
## rules for 1940s New York have been checked.

const COVER := Color("#5a1f26")
const EMPTY_NOTE := "This page is still blank. The revised pages for this section have not been bound in yet."

var _law: Dictionary = {}


func configure(law: Dictionary) -> void:
	_law = law
	var tabs: Array = [{"id": "contents", "label": "Contents", "color": Color("#8c6a2b")}]
	var spreads: Array = [{"tab": "contents", "build": _build_contents}]
	var pages: Array = []   # every entry page, in order, with the chapter it belongs to
	for chapter in law["chapters"]:
		tabs.append({"id": chapter["id"], "label": chapter["title"], "color": Color("#2f5d8a")})
		for entry in chapter["entries"]:
			pages.append({"chapter": chapter["id"], "entry": entry})
	for i in range(0, pages.size(), 2):
		var pair: Array = [pages[i]]
		if i + 1 < pages.size():
			pair.append(pages[i + 1])
		spreads.append({"tab": pair[0]["chapter"], "build": _build_entries.bind(pair, i)})
	set_content(COVER, tabs, spreads, "contents")


## Page numbers: the contents spread is pages 1 and 2, so the first entry is page 3.
func entry_page_number(entry_id: String) -> int:
	var n := 3
	for chapter in _law["chapters"]:
		for entry in chapter["entries"]:
			if entry["id"] == entry_id:
				return n
			n += 1
	return -1


func _build_contents() -> Array:
	var left := BookKit.page_column()
	var lc: VBoxContainer = left[1]
	lc.add_child(BookKit.gap(40))
	var title := BookKit.heading(String(_law["title"]).to_upper())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc.add_child(title)
	var sub := BookKit.subheading(String(_law["subtitle"]))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc.add_child(sub)
	lc.add_child(BookKit.rule())
	var owner := BookKit.note("Property of the law office. Please return it to the shelf.")
	owner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lc.add_child(owner)

	var right := BookKit.page_column()
	var rc: VBoxContainer = right[1]
	rc.add_child(BookKit.heading("Contents"))
	for chapter in _law["chapters"]:
		rc.add_child(BookKit.subheading(String(chapter["title"])))
		for entry in chapter["entries"]:
			rc.add_child(BookKit.typed("%s .... %d" % [entry["title"], entry_page_number(entry["id"])]))
	return [left[0], right[0]]


func _build_entries(pair: Array, _first: int) -> Array:
	var pages: Array = []
	for item in pair:
		pages.append(_entry_page(item["entry"]))
	while pages.size() < 2:
		pages.append(BookKit.blank_page())
	return pages


func _entry_page(entry: Dictionary) -> Control:
	var page := BookKit.page_column()
	var pc: VBoxContainer = page[1]
	pc.add_child(BookKit.heading(String(entry["title"])))
	pc.add_child(BookKit.rule())
	if String(entry["text"]) == "":
		pc.add_child(BookKit.note(EMPTY_NOTE))
		return BookKit.ruled_page(page[0])
	pc.add_child(BookKit.body(String(entry["text"])))
	return page[0]
