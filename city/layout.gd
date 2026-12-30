# The balcony view: where the camera stands and how high the balcony is. Scale is 1 unit = 1 metre.
extends RefCounted

const EYE = Vector3(0, 155, 0)
const FOV = 50.0
const PITCH = 3.0
const DECK_Y = 150.0

static func target():
	return EYE + Vector3(0, tan(deg_to_rad(PITCH)) * 100.0, -100.0)
