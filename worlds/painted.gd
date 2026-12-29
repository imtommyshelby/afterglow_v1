extends "res://worlds/neon_shrine.gd"

const FOLDER = "user://painted"
const PAINT = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D art : source_color, filter_linear;
uniform float pulse = 0.0;
void fragment() {
	vec4 c = texture(art, UV);
	float sat = max(c.r, max(c.g, c.b)) - min(c.r, min(c.g, c.b));
	ALBEDO = c.rgb * (1.0 + smoothstep(0.3, 0.75, sat) * pulse);
	ALPHA = c.a;
}
"""

var stage
var beast
var last = {}
var people_art = []
var actors = []
var planes = []

func _ready():
	eye = Vector3(0, 0, 20)
	target = Vector3(0, 0, -40)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	weather()
	breath = flame(1.6, 700, 1.0, 11.0, 18.0, 2.0, [Color(1, 0.95, 0.6), Color(1, 0.4, 0.05, 0.8), Color(0.5, 0.02, 0.0, 0.0)])
	breath.process_material.direction = Vector3(-0.5, -0.4, 0.75).normalized()
	add_child(breath)
	build()

func build():
	if stage:
		stage.queue_free()
	stage = Node3D.new()
	add_child(stage)
	planes.clear()
	actors.clear()
	people_art.clear()
	beast = null
	var art = {}
	for file in DirAccess.get_files_at(FOLDER):
		var image = Image.load_from_file(FOLDER + "/" + file)
		if image:
			art[file.get_basename()] = ImageTexture.create_from_image(image)
	for key in art:
		if key.begins_with("character"):
			people_art.append(art[key])
	if art.has("backdrop"):
		layer(art["backdrop"], -60.0, 1.22)
	else:
		var note = words("Drag your backdrop picture onto this window", Vector3(0, 0, -20), Color.WHITE, 1.5)
		note.reparent(stage)
	if art.has("front"):
		layer(art["front"], -7.0, 1.08)
	if art.has("dragon"):
		beast = sprite(art["dragon"], Vector3(16, 9, -25), 18.0)
	residents(last)

func layer(tex, z, margin):
	var view = (eye.z - z) * 1.2 * margin
	var aspect = float(tex.get_width()) / tex.get_height()
	var width = max(view * 16.0 / 9.0, view * aspect)
	var quad = QuadMesh.new()
	quad.size = Vector2(width, width / aspect)
	var m = shade(PAINT, {"art": tex})
	planes.append(m)
	add_mesh(quad, Vector3(0, 0, z), m, stage)

func sprite(tex, at, height):
	var s = Sprite3D.new()
	s.texture = tex
	s.pixel_size = height / tex.get_height()
	s.position = at
	stage.add_child(s)
	return s

func poster(image, file = ""):
	var stem = file.get_file().get_basename().to_lower()
	for key in ["backdrop", "front", "dragon"]:
		if stem.begins_with(key):
			stem = key
	DirAccess.make_dir_recursive_absolute(FOLDER)
	image.save_png("%s/%s.png" % [FOLDER, stem])
	build()
	return true

# Each remembered song brings one of your characters into the scene
func residents(songs):
	last = songs
	for a in actors:
		a.queue_free()
	actors.clear()
	if people_art.is_empty():
		return
	var list = songs.values().slice(-8)
	var spots = [9.0, 15.0, -15.0, -9.0, 3.0, -3.0, 20.0, -20.0]
	for i in min(max(list.size(), people_art.size()), 8):
		var plays = 0
		if i < list.size():
			for n in list[i]["plays"].values():
				plays += n
		var tall = 11.0 + min(plays, 10) * 0.4
		var s = sprite(people_art[i % people_art.size()], Vector3(spots[i], -15.0 + tall * 0.5, -5.0 - i * 0.2), tall)
		if i < list.size():
			words(list[i]["title"].left(24), Vector3(0, tall * 0.52, 0), Color.WHITE, 0.7, s)
		actors.append(s)

func focus():
	return Vector3(0, 0, -40)

func react(t, bass, mid, high, kick, burning):
	soft = lerpf(soft, mid, 0.04)
	for m in planes:
		m.set_shader_parameter("pulse", soft * 0.6 + kick * 0.15)
	for i in actors.size():
		actors[i].position.z = -5.0 - i * 0.2 + sin(t * 2.0 + i) * bass * 0.4
		actors[i].offset.y = kick * 25.0
	breath.emitting = burning and beast != null
	if beast:
		swoop = move_toward(swoop, 1.0 if burning else 0.0, 0.012)
		var idle = Vector3(16.0 + sin(t * 0.35) * 10.0, 9.0 + sin(t * 0.8) * 2.0, -25.0)
		beast.position = idle.lerp(Vector3(5, 3, -12), swoop)
		breath.position = beast.position + Vector3(-3, -2, 0.5)
	if burning and kick == 1.0:
		burst()
