# You: walking, looking around, flying a car, and using doors, lifts, shops and people with the E key.
extends CharacterBody3D

const Layout = preload("res://city/layout.gd")
const Plan = preload("res://city/plan.gd")
const LIFT_TOP = Vector3(11.0, Layout.DECK_Y, -13.2)
const LIFT_STREET = Vector3(1.5, 0.15, -14.6)
const LINES = ["らーめん一杯 850円. The cook nods and slides a bowl across the counter.", "いらっしゃいませ! Bright lights, cold tea, and a cat asleep on the magazines.",
	"Closed. Somebody has written 'back before sunrise' on the shutter.", "The lanterns sway. Somebody inside laughs at an old joke.", "Coins, bleeps, and a high score that belongs to MEI.",
	"Posters layered so thick they hold the wall up.", "Wet lilies and moss. The whole street smells better here.", "Eleven minutes left on the dryer. It is the warmest seat in town.",
	"Second-hand stories, 100 yen each.", "Click. Thunk. A hot can of coffee.", "A locked door. The lamp above it hums in B flat.", "The bartender already knows what you will order."]
var cam
var body
var spring = 4.2
var turn = 0.0
var tilt = -0.06
var free = false        # false = the calm balcony view, true = you are walking
var car = null
var car_speed = Vector3.ZERO
var parked = []
var note = ""
var note_time = 0.0
var residents            # city/residents.gd
var hud                  # ui/hud.gd. While a menu is used, the keys do not move you
var world
var walking = 0.0
var always_run = false   # the R key
var air = 0.0            # 1 while jumping or falling
var lean = Vector2.ZERO  # into turns, and into starting and stopping
var gravity = 22.0
var who = 0
var people
var step = 0.0
var dance = 0.0

func _ready():
	var c = CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.shape.radius = 0.32
	c.shape.height = 1.75
	c.position.y = 0.875
	add_child(c)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4
	position = Vector3(4.95, Layout.DECK_Y + 0.02, -16.55)
	become(0)
	body.rotation.y = PI
	for i in 4:
		var empty = MeshInstance3D.new()
		empty.mesh = world.model("car_near")
		empty.material_override = world.part_look()
		world.add_child(empty)
		parked.append(empty)
	parked[0].position = Vector3(20.2, Layout.DECK_Y + 0.1, -15.2)
	parked[0].rotation.y = PI / 2.0

# Choose which character you are
func become(i):
	who = i % 8
	var turned = body.rotation.y if body else 0.0
	if body:
		body.queue_free()
	body = people.single(people.YOU + who, who, who)
	body.rotation.y = turned
	add_child(body)

# Keeps a few empty cars waiting at the kerb near you
func park():
	for i in range(1, parked.size()):
		var c = parked[i]
		if c != car and Vector2(c.position.x - position.x, c.position.z - position.z).length() > 130.0 and position.y < 90.0:
			var b = Plan.block_at(position) + [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0)][i - 1]
			var q = Plan.rect(b)
			c.position = Vector3(q.position.x - 1.5, 0.3, q.position.y + 16.0 + i * 5.0)  # the train needs the other kerb
			c.rotation = Vector3(0, PI / 2.0, 0)

func start_walking():
	if not free:
		free = true
		turn = 0.15
		tilt = -0.05

func say(text):
	note = text
	note_time = 6.0

func _unhandled_input(event):
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		turn -= event.relative.x * 0.0026
		tilt = clampf(tilt - event.relative.y * 0.0026, -1.25, 1.2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			start_walking()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring = max(1.6, spring * 0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring = min(14.0, spring * 1.1)
	elif event is InputEventKey and event.pressed and not event.echo and not (hud and hud.busy()):
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_E:
				use()
			KEY_TAB:
				become(who + 1)
				say("You are now %s." % people.NAMES[who])
			KEY_R:
				always_run = not always_run
				say("Running. Press R to walk again." if always_run else "Walking. Press R to run, or hold Shift.")
			KEY_C:
				free = not free
			KEY_W, KEY_A, KEY_S, KEY_D:
				start_walking()

func key(a, b = -1):
	return not (hud and hud.busy()) and (Input.is_physical_key_pressed(a) or (b >= 0 and Input.is_physical_key_pressed(b)))

func wish():
	return Vector2(float(key(KEY_D, KEY_RIGHT)) - float(key(KEY_A, KEY_LEFT)), float(key(KEY_S, KEY_DOWN)) - float(key(KEY_W, KEY_UP)))

# What the E key would do right now: [text, action], or null
func offer() -> Variant:
	if car:
		return ["get out", leave_car] if car.position.y < 3.0 else ["fly lower to get out", null]
	if position.distance_to(LIFT_TOP) < 2.4:
		return ["take the lift down to the street", func(): jump(LIFT_STREET, 0.0)]
	if position.distance_to(LIFT_STREET) < 2.6:
		return ["take the lift up to the balcony", func(): jump(LIFT_TOP, 0.4)]
	for r in residents.list:
		if r.node.visible and r.node.position.distance_to(position) < 2.6:
			return ["talk", func(): say(r.line)]
	for c in parked:
		if c.position.distance_to(position) < 4.2:
			return ["fly this car", func(): enter_car(c)]
	var plate = residents.plate_near(position) if position.y < 2.0 else ""
	if plate:
		return ["read the name plate", func(): say(plate)]
	var shop = world.shop_near(position) if position.y < 2.0 else -1
	if shop >= 0:
		return ["look inside", func(): say(LINES[shop])]
	return null

func use():
	var o: Variant = offer()
	if o and o[1]:
		o[1].call()

func jump(to, facing):
	position = to
	velocity = Vector3.ZERO
	turn = facing
	world.follow(to, true)

func enter_car(c):
	car = c
	car_speed = Vector3.ZERO
	body.hide()
	start_walking()
	say("W and S: faster, slower. Mouse: steer. Space: up. Shift: down. E: get out near the ground.")

func leave_car():
	position = car.position + car.basis.z * 2.4
	position.y = max(position.y, 0.3)
	velocity = Vector3.ZERO
	car = null
	body.show()

func _physics_process(delta):
	park()
	if car:
		drive(delta)
		position = car.position
		return
	var w = wish() if free else Vector2.ZERO
	var way = (Basis(Vector3.UP, turn) * Vector3(w.x, 0, w.y)).limit_length(1.0)
	var speed = 2.2 if key(KEY_SHIFT) == always_run else 6.8
	var want = way * speed
	# A body has weight: it needs a moment to get going and to stop, and steers less in the air
	var before = Vector2(velocity.x, velocity.z)
	var now = before.move_toward(Vector2(want.x, want.z), delta * ((22.0 if want == Vector3.ZERO else 16.0) if is_on_floor() else 6.0))
	velocity.x = now.x
	velocity.z = now.y
	velocity.y -= gravity * delta
	if is_on_floor() and free and key(KEY_SPACE):
		velocity.y = 7.4
	move_and_slide()
	if position.y < -3.0:
		jump(LIFT_STREET, 0.0)
	var flat = Vector2(velocity.x, velocity.z).length()
	walking = lerpf(walking, flat, 1.0 - exp(-delta * 12.0))
	air = move_toward(air, 0.0 if is_on_floor() else 1.0, delta * (9.0 if is_on_floor() else 5.0))
	step = fposmod(step + flat * people.stride(walking, people.TALL[who]) * delta * (1.0 - air), TAU)
	dance = lerpf(dance, clampf(people.energy * 1.6 - 0.35, 0.0, 1.0) if flat < 0.2 and free else 0.0, 1.0 - exp(-delta * 2.0))
	people.pose(body, people.YOU + who, step, clampf(walking / people.FAST, 0.0, 1.0), dance if air < 0.05 else -air)
	if flat > 0.3:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(velocity.x, velocity.z), 1.0 - exp(-delta * 9.0))
	var pull = Basis(Vector3.UP, -body.rotation.y) * Vector3(now.x - before.x, 0, now.y - before.y) / delta
	lean = lean.lerp(Vector2(clampf(pull.z * 0.011, -0.16, 0.16), clampf(-pull.x * 0.016, -0.20, 0.20)), 1.0 - exp(-delta * 7.0))
	body.rotation.x = lean.x
	body.rotation.z = lean.y
	people.swing(people.YOU + who, velocity if not is_on_floor() else Vector3(velocity.x, 0, velocity.z), body.rotation.y, step + (people.groove * PI if dance > 0.1 else 0.0), delta)

func drive(delta):
	var look = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt * 0.6)
	var w = wish()
	var push = look * Vector3(w.x * 0.5, 0, w.y) * 62.0
	push.y = push.y * 0.5 + (float(key(KEY_SPACE)) - float(key(KEY_SHIFT))) * 30.0
	car_speed = car_speed.lerp(push, 1.0 - exp(-delta * 1.1))
	var from = car.position
	var step = car_speed * delta
	# Feel ahead for buildings, and slide along them instead of going through
	var ray = PhysicsRayQueryParameters3D.create(from, from + step + car_speed.normalized() * 3.0, 1, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(ray) if car_speed.length() > 0.5 else {}
	if hit and hit.normal.y < 0.7:
		car_speed = car_speed.slide(hit.normal) * 0.8 + hit.normal * 2.0
		step = car_speed * delta
	car.position = from + step
	car.position.y = clampf(car.position.y, 0.35, 420.0)
	var nose = Vector3(car_speed.x, car_speed.y * 0.4, car_speed.z)
	var aim = nose.normalized() if nose.length() > 3.0 else look * Vector3.FORWARD
	aim = Vector3(aim.x, clampf(aim.y, -0.35, 0.35), aim.z).normalized()
	var lean = clampf(car.basis.x.signed_angle_to(aim, Vector3.UP), -0.6, 0.6)
	var side = aim.cross(Vector3.UP).normalized().rotated(aim, lean * 0.9)
	car.basis = car.basis.slerp(Basis(aim, side.cross(aim), side), 1.0 - exp(-delta * 3.0)).orthonormalized()

# Where you and the parked cars touch the ground: [place, size, turn]
func shadows():
	var list = []
	if not car:
		list.append([position, Vector2(1.15, 1.0), 0.0])
	for c in parked:
		if c.position.y < 0.8:
			list.append([Vector3(c.position.x, 0.05, c.position.z), Vector2(6.2, 3.3), c.rotation.y])
	return list

# Where the camera should be, and what it should look at
func view():
	var way = Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, tilt)
	var far = spring * (2.6 if car else 1.0)
	var middle = position + Vector3(0, 1.8 if car else 1.62, 0) + Basis(Vector3.UP, turn) * Vector3(0.0 if car else 0.45, 0, 0)
	var back = middle + way * Vector3(0, 0.3 * far * 0.2, far)
	var ray = PhysicsRayQueryParameters3D.create(middle, back, 1, [get_rid()])
	var hit = get_world_3d().direct_space_state.intersect_ray(ray)
	if hit:
		back = middle.lerp(hit.position, 0.92)
	back.y = max(back.y, 0.35)
	return [back, middle + way * Vector3(0, 0, -20.0)]
