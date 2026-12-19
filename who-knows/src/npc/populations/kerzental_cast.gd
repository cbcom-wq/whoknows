class_name KerzentalCast
extends RefCounted

## The people of Kerzental (docs/superpowers/specs/2026-12-13-kerzental-people-design.md §4): the
## eighteen of the concept's v7 cast, each a record with a name, a model (assets/kerzental_folk/<model>.glb,
## made by docs/concepts/kindl-people/index.html `__export` and tools/blender/kerzental_rig.py), a role
## and a place in the market square. Pure: the same layout always makes the same records, ids
## "kerzental:<model>".
##
## The first cut (the base the rest builds on): once the village is restored they stand about the
## square, talking, nodding, drinking, minding the stalls, and eight of them walk or jog round the
## tree. Under attack nobody is out (the inn and the rest of the days are later work, spec §5).
##
## The mayor takes the Krampus's bell (the mission, Krampus design §7). Four of the key people take an offering (`takes`): venison (a deer hunted in Kindl's forests) from Sepp and
## Korbinian, edelweiss (grown near its summits) from Marlene and Anselm.
## A person: `spot` [east, north] m in the place's frame, `face` (a point [east, north], or a bearing
## deg clockwise from north), `action` (what the look plays standing: "", hips, relaxed, talk, watch, nod,
## drink); a walker has `ring` [radius m round the tree, start bearing deg, +1 clockwise / -1 anticlockwise]
## and `pace` (walk, carry, jog).

const SITE := &"kerzental"
## Every person is of one herd, the town, so its director lists them together.
const HERD := 0
const ID := "kerzental:%s"
## The market tree, [east, north] m: the walkers' circle's middle.
const TREE := Vector2(0.0, 28.0)

const PEOPLE := [
	{"id": "rosa", "name": "Rosa Hagn", "title": "Bürgermeisterin Hagn", "role": &"key", "takes": [&"bell"], "spot": [-4.6, 41.8], "face": [-3.6, 41.8], "action": &"hips"},
	{"id": "liesl", "name": "Liesl Huber", "title": "Liesl", "role": &"key", "spot": [-3.0, 42.6], "face": [-3.6, 41.8], "action": &"talk"},
	{"id": "sepp", "name": "Sepp Huber", "title": "Sepp", "role": &"key", "takes": [&"venison"], "spot": [-3.2, 40.9], "face": [-3.6, 41.8], "action": &"talk"},
	{"id": "anselm", "name": "Pfarrer Anselm", "title": "Pfarrer Anselm", "role": &"key", "takes": [&"edelweiss"], "spot": [2.6, 40.6], "face": [3.7, 41.2], "action": &"talk"},
	{"id": "korbinian", "name": "Korbinian", "title": "Korbinian", "role": &"key", "takes": [&"venison"], "ring": [10.0, -40.0, 1], "pace": &"walk"},
	{"id": "marlene", "name": "Marlene", "title": "Marlene", "role": &"key", "takes": [&"edelweiss"], "spot": [7.9, 39.6], "face": [8.6, 38.6], "action": &"talk"},
	{"id": "vroni", "name": "Vroni", "role": &"villager", "ring": [11.4, 50.0, -1], "pace": &"carry"},
	{"id": "resi", "name": "Resi", "role": &"villager", "ring": [10.0, 25.0, 1], "pace": &"walk"},
	{"id": "josef", "name": "Josef", "role": &"villager", "spot": [3.45, 33.97], "face": 30.0, "action": &"relaxed"},
	{"id": "max", "name": "Max", "role": &"villager", "spot": [-3.45, 33.97], "face": 330.0, "action": &"watch"},
	{"id": "anna", "name": "Anna", "role": &"villager", "spot": [8.6, 38.6], "face": [7.9, 39.6], "action": &"drink"},
	{"id": "lena", "name": "Lena", "role": &"villager", "ring": [10.0, -10.0, 1], "pace": &"walk"},
	{"id": "greta", "name": "Greta", "role": &"villager", "spot": [3.7, 41.2], "face": [2.6, 40.6], "action": &"nod"},
	{"id": "hans", "name": "Hans", "role": &"villager", "ring": [11.2, 0.0, -1], "pace": &"walk"},
	{"id": "leni", "name": "Leni", "role": &"child", "spot": [-5.3, 42.9], "face": [-3.6, 41.8], "action": &"relaxed"},
	{"id": "toni", "name": "Toni", "role": &"child", "ring": [12.0, 70.0, -1], "pace": &"jog"},
	{"id": "mia", "name": "Mia", "role": &"visitor", "ring": [11.6, 33.0, -1], "pace": &"walk"},
	{"id": "tom", "name": "Tom", "role": &"visitor", "ring": [11.0, 30.0, -1], "pace": &"walk"},
]

static func count() -> int:
	return PEOPLE.size()

## The point on a person's ring at `bearing_deg` (clockwise from north round the tree), [east, north].
static func ring_point(radius: float, bearing_deg: float) -> Vector2:
	var b := deg_to_rad(bearing_deg)
	return TREE + Vector2(sin(b), cos(b)) * radius

## Where person `n` starts, [east, north].
static func start_of(n: int) -> Vector2:
	var p: Dictionary = PEOPLE[n]
	if p.has("ring"):
		var r: Array = p["ring"]
		return ring_point(float(r[0]), float(r[1]))
	var s: Array = p["spot"]
	return Vector2(float(s[0]), float(s[1]))

## Person `n`'s record: home where they start, on the place's plane.
static func record(n: int) -> NpcRecord:
	var at := start_of(n)
	return NpcRecord.make(StringName(ID % PEOPLE[n]["id"]), species_of(PEOPLE[n]["role"]), SITE,
		Vector3(at.x, 0.0, -at.y), seed_of(n), HERD)

static func records() -> Array[NpcRecord]:
	var out: Array[NpcRecord] = []
	for n in PEOPLE.size():
		out.append(record(n))
	return out

## The species a role is.
static func species_of(role: StringName) -> StringName:
	match role:
		&"key":
			return &"kerzental_key"
		&"child":
			return &"kerzental_child"
	return &"kerzental_villager"

static func seed_of(n: int) -> int:
	return hash("kerzental:%s" % PEOPLE[n]["id"]) & 0x7FFFFFFF

## Which person a record is, or -1.
static func index_of(id: StringName) -> int:
	var s := String(id)
	if not s.begins_with("kerzental:"):
		return -1
	var tag := s.get_slice(":", 1)
	for n in PEOPLE.size():
		if PEOPLE[n]["id"] == tag:
			return n
	return -1

## Person `n` as their look and mind read them: their entry, with `model`, `seed` and `title` filled in.
static func person(n: int) -> Dictionary:
	var p: Dictionary = PEOPLE[n].duplicate()
	p["model"] = p["id"]
	p["seed"] = seed_of(n)
	p["title"] = p.get("title", p["name"])
	return p

## The way a person faces at their spot, as [east, north] unit direction, or ZERO for no wish.
static func facing(p: Dictionary) -> Vector2:
	var f: Variant = p.get("face")
	if f is Array:
		var at: Array = p["spot"]
		return (Vector2(float(f[0]), float(f[1])) - Vector2(float(at[0]), float(at[1]))).normalized()
	if f != null:
		var b := deg_to_rad(float(f))
		return Vector2(sin(b), cos(b))
	return Vector2.ZERO
