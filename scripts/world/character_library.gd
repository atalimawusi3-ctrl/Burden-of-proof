extends RefCounted
## Which model plays which role. A role with a model file that exists gets a ModelFigure;
## every other role keeps the code-built CourtFigure, so a missing file never breaks a scene.
## To add a character: slim the model with tools/prep_model.gd, put the .glb in assets/characters/,
## add a line here, and add the credit to data/story/credits.json.

const CourtFigureScript := preload("res://scripts/world/court_figure.gd")
const ModelFigureScript := preload("res://scripts/world/model_figure.gd")

## role -> file, height in metres, and the courtroom kind it replaces (if any).
const ROLES := {
	"reed": {"file": "res://assets/characters/reed/reed.glb", "height": 1.82, "kind": "prosecutor"},
	"whitaker": {"file": "res://assets/characters/whitaker/whitaker.glb", "height": 1.88, "kind": "judge"},
	"mercer": {"file": "res://assets/characters/mercer/mercer.glb", "height": 1.86, "kind": ""},
	"receptionist": {"file": "res://assets/characters/receptionist/receptionist.glb", "height": 1.65, "kind": ""},
	"elias": {"file": "res://assets/characters/elias/elias_vale.glb", "height": 1.82, "kind": ""},
	"sloane": {"file": "res://assets/characters/sloane/sloane_rigged.glb", "height": 1.85, "kind": ""},
	"whitmore": {"file": "res://assets/characters/whitmore/whitmore.glb", "height": 1.78, "kind": ""},
	"officer": {"file": "res://assets/characters/officer/officer_rigged.glb", "height": 1.78, "kind": "bailiff"},
}

## Credits for these models are in data/story/credits.json (shown in the end credits).


static func info(role: String) -> Dictionary:
	var entry: Dictionary = ROLES.get(role, {})
	if entry.is_empty() or not ResourceLoader.exists(String(entry["file"])):
		return {}
	return entry


static func has_model(role: String) -> bool:
	return not info(role).is_empty()


## The role a courtroom kind plays in the story, or "" when it has no model.
static func role_for_kind(kind: String) -> String:
	for role in ROLES:
		if ROLES[role]["kind"] == kind and has_model(role):
			return role
	return ""


## A new figure for `role`: a ModelFigure when the model exists, else a CourtFigure of `kind`.
## The caller adds it to the tree and calls setup(kind, seed, seated, animated).
static func new_figure(role: String) -> Node3D:
	if has_model(role):
		var figure: Node3D = ModelFigureScript.new()
		figure.role = role
		return figure
	return CourtFigureScript.new()


## The figure for a courtroom kind (judge, prosecutor, juror...).
static func new_figure_for_kind(kind: String) -> Node3D:
	return new_figure(role_for_kind(kind))
