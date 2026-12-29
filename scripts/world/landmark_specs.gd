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


## The County Detention Office: a heavy civic building, three storeys with a set-back upper block, columned
## entrance. The story's detention-office missions happen here. Planned for the east district.
static func detention_office(center: Vector3, front := Vector3(0, 0, 1)) -> Dictionary:
	return {
		"name": "Detention Office", "style": "civic", "seed": 1948, "center": center, "front": front,
		"sign_text": "DETENTION", "ground_windows": false,
		"tiers": [
			{"size": Vector2(22, 22), "floors": 3, "floor_height": 4.0, "ground_height": 5.4},
			{"size": Vector2(15, 15), "floors": 2, "floor_height": 3.6},
		],
	}


## The Hall of Records: wide and low, one big tier and a small drum of a top, columned entrance on the avenue.
static func hall_of_records(center: Vector3, front := Vector3(-1, 0, 0)) -> Dictionary:
	return {
		"name": "Hall of Records", "style": "civic", "seed": 1949, "center": center, "front": front,
		"sign_text": "RECORDS", "ground_windows": false,
		"tiers": [
			{"size": Vector2(23, 23), "floors": 4, "floor_height": 4.0, "ground_height": 5.6},
			{"size": Vector2(13, 13), "floors": 1, "floor_height": 3.6},
		],
	}
