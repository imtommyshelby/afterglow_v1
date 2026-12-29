# The composition. Everything is placed by where it should appear in the picture:
# u = across (0 left, 1 right), v = down (0 top, 1 bottom), then distance from the camera in metres.
extends RefCounted

const EYE = Vector3(0, 155, 0)
const FOV = 50.0
const PITCH = 3.0
const HALF_TALL = 0.4663
const HALF_WIDE = 0.829
const HORIZON = 0.556
const DECK_Y = 150.0
# Where the residents stand: across, down, distance
const TERRACE = [0.285, 0.90, 46.0]

# u, v of the roof, distance, width, depth, turn in degrees, window brightness
const HEROES = [
	[0.02, 0.40, 46.0, 13.0, 16.0, 14.0, 0.25],
	[0.115, -0.3, 105.0, 17.0, 20.0, 12.0, 0.35],
	[0.205, 0.02, 140.0, 20.0, 20.0, 6.0, 0.3],
	[0.305, 0.06, 165.0, 15.0, 18.0, 8.0, 0.5],
	[0.352, 0.11, 200.0, 17.0, 18.0, 0.0, 0.35],
	[0.70, -0.35, 185.0, 27.0, 22.0, -24.0, 0.45],
	[0.95, 0.27, 135.0, 25.0, 18.0, -12.0, 0.3],
	[0.735, 0.60, 160.0, 34.0, 16.0, -6.0, 0.3],
	[0.555, 0.30, 235.0, 26.0, 14.0, -5.0, 0.3],
	[0.89, 0.42, 260.0, 22.0, 22.0, 10.0, 0.6],
	[0.60, 0.19, 430.0, 42.0, 34.0, 8.0, 0.6],
	[0.83, 0.10, 560.0, 40.0, 40.0, 0.0, 0.7],
	[0.42, 0.24, 520.0, 36.0, 36.0, 0.0, 0.6],
	[0.03, 0.05, 330.0, 40.0, 30.0, 0.0, 0.6],
]
const ROUND = {"u": 0.452, "v": 0.265, "far": 220.0, "core": 9.0, "ring": 12.0}

# True if something at (u, v) and this distance would cover one of the areas we must keep clear.
# Each area is [u, v, distance, half width, half height].
static func covers(areas, u, v, far, half, above_only):
	for a in areas:
		if far < a[2] + 3.0 and absf(u - a[0]) < a[3] + half and v < a[1] + a[4] and (above_only or v > a[1] - a[4]):
			return true
	return false

static func across(metres, far):
	return metres / (2.0 * HALF_WIDE * far)

static func down(metres, far):
	return metres / (2.0 * HALF_TALL * far)

static func spot(u, v, far):
	return EYE + Vector3((u - 0.5) * 2.0 * HALF_WIDE * far, (HORIZON - v) * 2.0 * HALF_TALL * far, -far)

static func target():
	return EYE + Vector3(0, tan(deg_to_rad(PITCH)) * 100.0, -100.0)
