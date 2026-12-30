extends RefCounted
## The wardrobe: the lawyer's suits. Each outfit tints the character's suit; the first is owned from the start.
## Bought outfits are kept in the save.

const DEFAULT_ID := "charcoal"

const OUTFITS := [
	{"id": "charcoal", "name": "Charcoal suit", "price": 0, "tint": Color(1.0, 1.0, 1.0)},
	{"id": "brown_tweed", "name": "Brown tweed", "price": 40, "tint": Color(0.98, 0.8, 0.64)},
	{"id": "grey_flannel", "name": "Grey flannel", "price": 40, "tint": Color(1.35, 1.35, 1.4)},
	{"id": "blue_serge", "name": "Blue serge", "price": 60, "tint": Color(0.72, 0.86, 1.2)},
]


static func find(outfit_id: String) -> Dictionary:
	for outfit: Dictionary in OUTFITS:
		if outfit["id"] == outfit_id:
			return outfit
	return {}


static func tint_for(outfit_id: String) -> Color:
	var outfit := find(outfit_id)
	return outfit["tint"] if not outfit.is_empty() else Color.WHITE


static func is_known(outfit_id: String) -> bool:
	return not find(outfit_id).is_empty()
