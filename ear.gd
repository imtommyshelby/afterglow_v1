# How the city hears music. Give it the loudness of four bands every frame, and it works out:
# bass, mids, highs (0 to 1), beats, the tempo, how full of energy this part of the song is, and drops.
# Everything is compared with the song itself, so quiet and loud recordings work the same.
extends RefCounted

const BANDS = [[25, 150], [300, 2000], [4000, 12000], [25, 12000]]   # in hertz. The last one is "everything"
const TICK = 0.02            # it thinks 50 times a second, whatever the frame rate is
const PULSE_GAP = 0.35       # seconds between pulses, so never more than 3 a second (photosensitive safety)
const RANGE = [22.0, 15.0, 22.0]   # decibels between "nothing" and "full" for bass, mids and highs
const SHORT = 45             # the longest and shortest beat it looks for, in ticks (67 to 187 beats a minute)
const FIRST = 15
const QUIET = -58.0          # softer than this counts as silence

var gains = [1.0, 1.0, 1.0]  # the three sliders
var auto = true
var bass = 0.0
var mids = 0.0
var highs = 0.0
var kick = 0.0               # jumps up on a beat, then fades
var beat = false             # true for one frame, on a beat
var energy = 0.0             # 0 = calm part, 1 = the biggest part
var awake = 0.0              # 0 = no music at all
var clock = 0.0              # counts beats, for dancing in time
var tempo = 0.6              # seconds between beats
var sure = 0.0               # how clear the rhythm is
var drop = false             # true for one frame, when a big part starts
var drop_age = 0.0           # how long ago that part really started

var left = 0.0
var now = [-80.0, -80.0, -80.0, -80.0]
var before = []              # the last few levels
var tops = [-80.0, -80.0, -80.0, -80.0]
var rises = PackedFloat32Array()     # sudden changes: 8 seconds
var still = PackedFloat32Array()     # a frozen copy of them
var usual = 0.0
var spread = 0.0
var last_beat = 9.0
var scores = PackedFloat32Array()
var lag = FIRST
var doubts = 0
var push = 0.0               # how far the beat clock still has to be moved
var power = []               # bass and everything, 0.2 second blocks
var block = [0.0, 0.0]
var in_block = 0
var recent = []              # bass and everything, the last 0.4 seconds
var past = [-80.0, -80.0]    # the loudest second of the last 5
var heard = 0.0
var since_drop = 99.0
var loud = [-80.0, -80.0]
var top_loud = -80.0
var punch = 0.0

func _init():
	restart()

# A new song. If it was played before, we know how loud its loudest part is
func restart(loudest = -80.0):
	before = []
	recent = []
	power = []
	block = [0.0, 0.0]
	in_block = 0
	rises.resize(400)
	rises.fill(0.0)
	scores.resize(SHORT + 2)
	scores.fill(0.0)
	tops = [-80.0, -80.0, -80.0, -80.0]
	past = [-80.0, -80.0]
	loud = [-80.0, -80.0]
	top_loud = loudest
	heard = 0.0
	energy = 0.0
	doubts = 0
	push = 0.0
	since_drop = 99.0
	usual = 0.0
	spread = 0.0
	punch = 0.0
	sure = 0.0

func listen(analyser, delta):
	hear(BANDS.map(func(b): return analyser.get_magnitude_for_frequency_range(b[0], b[1]).length()), delta)

func hear(sizes, delta):
	for i in 4:
		now[i] = maxf(linear_to_db(sizes[i] + 0.00001), -80.0)
	beat = false
	drop = false
	kick = move_toward(kick, 0.0, delta * 3.0)
	left += minf(delta, 0.2)
	while left >= TICK:
		left -= TICK
		tick()
	awake = move_toward(awake, 1.0 if now[3] > QUIET else 0.0, delta * (1.2 if now[3] > QUIET else 0.35))
	var v = []
	for i in 3:
		var most = tops[i] if auto else -12.0
		# A band that the song hardly uses stays small
		if auto:
			most = maxf(most, tops[3] - 30.0)
		v.append(clampf((now[i] - most + RANGE[i]) / RANGE[i], 0.0, 1.0) * gains[i] * awake)
	bass = follow(bass, minf(v[0], 1.0), delta, 22.0, 5.0)
	mids = follow(mids, minf(v[1], 1.0) * (0.30 + 0.70 * energy) * (0.82 + 0.18 * kick), delta, 9.0, 2.6)
	highs = follow(highs, minf(v[2], 1.0), delta, 20.0, 5.0)
	# The beat clock runs steadily, and is only ever pushed a little
	var fix = clampf(push, -0.3 * delta / tempo, 0.3 * delta / tempo)
	push -= fix
	clock += delta / tempo + fix

func follow(old, new, delta, up, down):
	return lerpf(old, new, 1.0 - exp(-delta * (up if new > old else down)))

func tick():
	last_beat += TICK
	since_drop += TICK
	if now[3] > QUIET:
		heard += TICK
	before.append(now.duplicate())
	if before.size() > 4:
		before.pop_front()
	for i in 4:
		tops[i] = maxf(now[i], tops[i] - TICK * 0.25)
	onset()
	tempo_step()
	sections()

# A beat is a sudden rise, most of all in the bass
func onset():
	var rise = 0.0
	for i in 3:
		if now[i] > maxf(tops[i], tops[3] - 24.0) - 20.0:
			# Louder hits count for more, so the drum wins from the bass notes between
			var size = clampf(1.0 + (now[i] - tops[i]) / 14.0, 0.0, 1.0)
			rise += clampf(now[i] - before[0][i], 0.0, 18.0) / 18.0 * size * [1.0, 0.45, 0.25][i]
	rises.remove_at(0)
	rises.append(rise)
	usual = lerpf(usual, rise, TICK / 1.5)
	spread = lerpf(spread, absf(rise - usual), TICK / 1.5)
	punch = lerpf(punch, rise, TICK / 2.0)
	# When the rhythm is clear, wait for the real beat instead of the notes between
	var off = absf(wrapf(clock + push, -0.5, 0.5))
	var need = (usual + spread * 0.9 + 0.11) * (1.0 - 0.35 * sure * smoothstep(0.2, 0.08, off)) + sure * smoothstep(0.15, 0.4, off) * 0.9
	if rise > need and last_beat >= PULSE_GAP and now[3] > QUIET:
		beat = true
		last_beat = 0.0
		kick = clampf(0.35 + rise * 0.75, 0.0, 1.0)

# How well the last 8 seconds match themselves, shifted by some ticks
func match_(shift):
	var sum = 0.0
	for i in range(shift, still.size()):
		sum += still[i] * still[i - shift]
	return sum / (still.size() - shift)

# Tries one possible beat length after another, one every tick, always on the same frozen copy
func tempo_step():
	if lag == FIRST:
		still.resize(rises.size())
		var average = 0.0
		for x in rises:
			average += x / rises.size()
		for i in rises.size():
			still[i] = 0.25 * rises[maxi(i - 1, 0)] + 0.5 * rises[i] + 0.25 * rises[mini(i + 1, rises.size() - 1)] - average
	# People feel beats near 120 a minute as the natural ones. A real beat also fits when it is counted double
	var octaves = log(lag * TICK / 0.5) / log(2.0)
	scores[lag] = (match_(lag) + 0.7 * match_(lag * 2)) * exp(-octaves * octaves * 0.7)
	lag += 1
	if lag <= SHORT:
		return
	lag = FIRST
	var best = FIRST + 1
	for i in range(FIRST + 1, SHORT):
		if scores[i] > scores[best]:
			best = i
	sure = clampf(scores[best] / maxf(match_(0) * 1.7, 0.0004) * 2.2 - 0.25, 0.0, 1.0) if heard > 3.0 else 0.0
	if sure < 0.1:
		return
	# Four beats show the exact length four times as well as one
	var exact = float(best)
	for many in [2, 4]:
		var middle = roundi(exact * many)
		var top = middle
		var levels = {}
		for i in range(middle - many, middle + many + 1):
			levels[i] = match_(i)
			if i == middle - many or levels[i] > levels[top]:
				top = i
		if top > middle - many and top < middle + many:
			var bend = levels[top - 1] - 2.0 * levels[top] + levels[top + 1]
			exact = (top + (0.5 * (levels[top - 1] - levels[top + 1]) / bend if bend < -0.000001 else 0.0)) / many
	tempo = exact * TICK
	# Which moment inside the beat is the strongest?
	var n = rises.size()
	var most = -1.0
	var place = 0
	var expected = fposmod(clock + push, 1.0) * exact
	for p in int(exact):
		var s = 0.0
		var k = 0
		while p + k * exact < n - 2 and k < 10:
			var i = n - 1 - roundi(p + k * exact)
			s += rises[i] + 0.5 * (rises[i - 1] + rises[mini(i + 1, n - 1)])
			k += 1
		s /= k
		# Keep to the beat it already follows, unless another one is clearly stronger
		if absf(wrapf((p - expected) / exact, -0.5, 0.5)) < 0.13:
			s *= 1.25
		if s > most:
			most = s
			place = p
	# One odd moment does not change the beat. Three in a row do
	doubts = doubts + 1 if absf(wrapf((place - expected) / exact, -0.5, 0.5)) > 0.2 else 0
	if doubts == 0 or doubts > 2 or heard < 6.0:
		push = wrapf(place / exact - clock, -0.5, 0.5)
		doubts = 0

# Is this part bigger than the last few seconds?
func sections():
	var p = [db_to_linear(now[0] * 2.0), db_to_linear(now[3] * 2.0)]
	recent.append(p)
	if recent.size() > 20:
		recent.pop_front()
	in_block += 1
	for k in 2:
		block[k] += p[k] / 10.0
	if in_block == 10:
		power.append(block)
		block = [0.0, 0.0]
		in_block = 0
		if power.size() > 28:
			power.pop_front()
		for k in 2:
			var most = 0.0
			for i in range(0, power.size() - 7):   # leaves out the newest half second
				var second = 0.0
				for j in 5:
					second += power[i + j][k] / 5.0
				most = maxf(most, second)
			past[k] = linear_to_db(most + 1e-9) / 2.0
	var level = [0.0, 0.0]
	for q in recent:
		level[0] += q[0] / recent.size()
		level[1] += q[1] / recent.size()
	for k in 2:
		level[k] = linear_to_db(level[k] + 1e-9) / 2.0
		loud[k] = lerpf(loud[k], level[k], TICK / 0.8)
	top_loud = maxf(loud[1], top_loud - TICK * 0.03)
	var more_bass = level[0] - past[0]
	var more = level[1] - past[1]
	if heard > 7.0 and since_drop > 10.0 and power.size() >= 27 and ((more_bass > 12.0 and more > 1.5) or (more_bass > 6.0 and more > 3.0) or (more > 4.5 and more_bass > 2.0)) and level[0] > level[1] - 14.0:
		drop = true
		since_drop = 0.0
		# The real start is the biggest rise of the last moments
		var best = rises.size() - 1
		for i in range(rises.size() - 30, rises.size()):
			if rises[i] > rises[best]:
				best = i
		drop_age = (rises.size() - 1 - best) * TICK
	var full = clampf((loud[1] - top_loud + 20.0) / 20.0, 0.0, 1.0)
	var deep = clampf((loud[0] - top_loud + 22.0) / 18.0, 0.0, 1.0)
	var want = (0.25 * full + 0.25 * deep + 0.5 * clampf(punch / 0.07, 0.0, 1.0)) if now[3] > QUIET else 0.0
	energy = lerpf(energy, smoothstep(0.35, 0.95, want), TICK / 0.9)
