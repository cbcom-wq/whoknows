class_name OldWadisSave
extends RefCounted

## A save made on the old WADIS (world generator below 5) restarts at Wadoo's
## pad (the smaller WADIS spec §5): its stored places no longer stand on WADIS's
## ground. The ship you were aboard, if it was within WADIS's air, is landed on
## the pad and you are aboard it; each other ship within that air hovers
## HOVER m over the pad, SPACING m apart along its east axis. A save elsewhere,
## or in space, is left exactly as it was.
##
## Every position here is a UniversePoint (the floating origin), worked from
## WADIS's centre, never an engine Vector3.

## The world generator version this migration is for: saves below it are changed.
const FROM_VERSION := 5
## How high over the pad the other ships hover, and how far apart, metres.
const HOVER := 1000.0
const SPACING := 300.0

## True when `data` was made by a world generator older than FROM_VERSION.
static func applies(data: Dictionary) -> bool:
	var generators: Dictionary = data.get("generators", {})
	return generators.has("world") and int(generators["world"]) < FROM_VERSION

## `data` with its ships and you moved to Wadoo's pad, if any was within
## WADIS's air; `data` itself otherwise. The dictionary passed in is not changed.
static func restart(data: Dictionary) -> Dictionary:
	if not applies(data):
		return data
	var seed_value: Variant = data.get("world", {}).get("seed")
	if seed_value == null:
		return data
	var system := SystemRecipe.from_seed(int(seed_value))
	if system.design == null:
		return data
	var place: PlaceDesign = null
	for b in system.bodies:
		for p in system.design.places_on(b.id):
			if p.id == WadooSource.PLACE:
				place = p
	var body := system.body(place.body_id) if place != null else null
	if body == null or body.recipe == null:
		return data
	# Everything within the air of the old WADIS (ground_radius_m, the rolled
	# radius, which air_top() is sized by) or of the new, smaller one: a ship
	# landed on the old surface stands farther from the centre than the new
	# radius reaches.
	var reach := maxf(body.recipe.radius_m, body.recipe.ground_radius_m) + body.recipe.air_top()
	var aboard := String(data.get("aboard", Fleet.STARTER))
	var in_air := func(part: Dictionary) -> bool:
		return SaveCodec.to_upoint(part.get("hull", {}).get("at")).minus(body.point).length() <= reach
	var you: Dictionary = data.get("avatar", {})
	var out_in_air: bool = ["suit", "field"].has(String(you.get("mode", ""))) \
		and SaveCodec.to_upoint(you.get("at")).minus(body.point).length() <= reach
	var any := out_in_air
	for part: Dictionary in data.get("ships", []):
		any = any or in_air.call(part)
	if not any:
		return data
	var out := data.duplicate(true)
	var terrain := WorldTerrain.new(body.recipe)
	var pad: Array = place.layout().get("pad", {}).get("at", [0.0, 0.0])
	var d := place.local_dir(float(pad[0]), float(pad[1]), terrain.radius)
	var ground := terrain.radius + terrain.height_at(d)
	var frame := place.frame()
	var hovering := 0
	for part: Dictionary in out.get("ships", []):
		if not in_air.call(part):
			continue
		var hull: Dictionary = part.get("hull", {})
		var here: Vector3
		var landed := String(part.get("name", "")) == aboard
		if landed:
			here = d * (ground + Ship.stance_depth_of(Ship.layout_of(part)))
		else:
			here = d * (ground + HOVER) + frame.x * SPACING * hovering
			hovering += 1
		hull["at"] = SaveCodec.upoint(body.point.plus(here))
		hull["turn"] = SaveCodec.basis(frame)
		hull["v"] = SaveCodec.vec3(Vector3.ZERO)
		hull["w"] = SaveCodec.vec3(Vector3.ZERO)
		hull["landed"] = landed
		part["hull"] = hull
	# You are aboard the ship you were aboard: one standing in the world's air
	# on foot comes back inside it.
	if out_in_air:
		var inside: Dictionary = out["avatar"]
		inside["mode"] = "walking"
		for key in ["at", "turn", "v", "airlock", "place"]:
			inside.erase(key)
	(out["generators"] as Dictionary)["world"] = FROM_VERSION
	return out
