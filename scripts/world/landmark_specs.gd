extends RefCounted
## Hand-placed landmarks for the new districts, described as specs for building_generator.gd.
## The generator builds the structure and street-level detail; a few small ornament pieces (a clock, a
## statue, a sign) can be supplied later as models and placed on top.


## The Argent Hotel: three stepped tiers, a columned entrance with a canopy, a crown sign and a blade sign.
## Planned for the Uptown and Government district (east of the current one). `front` is the street side.
static func argent_hotel(center: Vector3, front := Vector3(-1, 0, 0)) -> Dictionary:
	return {
		"name": "Argent Hotel", "style": "uptown", "seed": 1947, "center": center, "front": front,
		"sign_text": "ARGENT", "blade_text": "HOTEL",
		"tiers": [
			{"size": Vector2(23, 23), "floors": 3, "floor_height": 3.6, "ground_height": 4.6},
			{"size": Vector2(18, 18), "floors": 6, "floor_height": 3.2},
			{"size": Vector2(12, 12), "floors": 2, "floor_height": 3.2},
		],
	}
