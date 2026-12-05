extends GutTest

## The save file (docs/superpowers/specs/2026-09-26-saving-design.md §8, §9):
## written safely, read with a fallback, a newer format left alone, and never
## the owner's real save in a test.

const DIR := "user://test_save_game"
const PATH := DIR + "/game.json"

func before_each():
	_clear()

func after_each():
	_clear()

func _clear() -> void:
	for suffix in ["", ".bak", ".tmp", ".old"]:
		if FileAccess.file_exists(PATH + suffix):
			DirAccess.remove_absolute(PATH + suffix)

func _write_text(file_path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(file_path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func test_headless_runs_save_nothing_by_default():
	assert_false(SaveGame.enabled_by_default())

func test_a_missing_save_reads_as_a_new_game():
	var sg := SaveGame.new(PATH)
	assert_false(sg.exists())
	assert_eq(sg.read(), {})
	assert_eq(sg.status, &"missing")

func test_what_is_written_reads_back_with_its_header():
	var sg := SaveGame.new(PATH)
	assert_eq(sg.write({"world": {"seed": 99}}, 12.5), OK)
	var data := SaveGame.new(PATH).read()
	assert_eq(int(data["world"]["seed"]), 99)
	assert_eq(int(data["format"]), SaveGame.FORMAT)
	assert_eq(float(data["play_time"]), 12.5)
	assert_eq(int(data["generators"]["asteroids"]), AsteroidRecipe.VERSION)
	assert_eq(int(data["generators"]["salvage"]), SalvageField.VERSION)
	assert_false(FileAccess.file_exists(PATH + ".tmp"), "the temp file became the save")

func test_the_save_before_is_kept_as_a_backup():
	var sg := SaveGame.new(PATH)
	sg.write({"n": 1}, 0.0)
	sg.write({"n": 2}, 0.0)
	assert_true(FileAccess.file_exists(PATH + ".bak"))
	assert_eq(int(SaveGame._parse(PATH + ".bak")["n"]), 1)
	assert_eq(int(sg.read()["n"]), 2)

func test_a_truncated_save_falls_back_to_its_backup():
	var sg := SaveGame.new(PATH)
	sg.write({"n": 1}, 0.0)
	sg.write({"n": 2}, 0.0)
	_write_text(PATH, "{\"n\": 3, \"wor")
	var data := SaveGame.new(PATH).read()
	assert_eq(int(data["n"]), 1)
	assert_push_error("will not parse")

func test_two_bad_files_start_a_new_game_and_stay_on_disk():
	_write_text(PATH, "not json")
	_write_text(PATH + ".bak", "nor this")
	var sg := SaveGame.new(PATH)
	assert_eq(sg.read(), {})
	assert_eq(sg.status, &"unreadable")
	assert_true(FileAccess.file_exists(PATH))
	assert_true(FileAccess.file_exists(PATH + ".bak"))
	assert_push_error(2, "both files fail to parse")

func test_a_newer_format_is_refused_and_never_written_over():
	_write_text(PATH, JSON.stringify({"format": SaveGame.FORMAT + 1, "n": 7}))
	var sg := SaveGame.new(PATH)
	assert_eq(sg.read(), {})
	assert_eq(sg.status, &"newer")
	assert_true(sg.locked)
	assert_eq(sg.write({"n": 8}, 0.0), ERR_FILE_NO_PERMISSION)
	assert_eq(int(SaveGame._parse(PATH)["n"]), 7, "left alone")
	assert_push_error("newer than this game")

## Many ships (docs/superpowers/specs/2026-10-02-many-ships-design.md §6.1):
## format 1's one ship becomes the first of a list, named Ship, with you
## aboard it.
func test_a_format_1_save_becomes_one_ship_named_ship_with_you_aboard():
	var old := {"format": 1, "ship": {"layout": {"cells": []}, "hull": {}}, "avatar": {"mode": "walking"}}
	var now := SaveGame.migrate(old)
	assert_eq(int(now["format"]), SaveGame.FORMAT, "through every step")
	assert_false(now.has("ship"))
	assert_eq(now["ships"].size(), 1)
	assert_eq(now["ships"][0]["name"], "Ship")
	assert_eq(now["ships"][0]["hull"], {})
	assert_eq(now["aboard"], "Ship")
	assert_eq(now["fleet"], {"next": 2})
	assert_eq(now["avatar"], old["avatar"], "the rest untouched")
	assert_true(old.has("ship"), "the dictionary passed in is not changed")

## Habitat modules (docs/superpowers/specs/2026-09-26-habitat-modules-design.md
## §11.1): format 2 had no bases, and you were in none.
func test_format_2_migrates_to_3_with_no_bases():
	var two := {"format": 2, "ships": [], "aboard": "Ship", "fleet": {"next": 2}}
	var three := SaveGame.migrate(two)
	assert_eq(int(three["format"]), 3)
	assert_eq(three["bases"], {"next": 1, "sites": []})
	assert_eq(three["home"], {})
	assert_eq(three["fleet"], two["fleet"], "the rest untouched")
	assert_false(two.has("bases"), "the dictionary passed in is not changed")

func test_a_format_3_save_is_left_as_it_is():
	var d := {"format": 3, "ships": [], "aboard": "Ship", "fleet": {"next": 2},
		"bases": {"next": 1, "sites": []}, "home": {}}
	assert_eq(SaveGame.migrate(d), d)

func test_starting_over_sets_the_save_aside():
	var sg := SaveGame.new(PATH)
	sg.write({"n": 1}, 0.0)
	sg.write({"n": 2}, 0.0)
	sg.set_aside()
	assert_false(sg.exists())
	assert_eq(int(SaveGame._parse(PATH + ".old")["n"]), 2)

# --- generator version 5: saves from the old WADIS (the smaller WADIS spec §5) ---

const SEED := 1337
var _system: SystemRecipe
var _body: SystemBody
var _place: PlaceDesign
var _grid: ShipGrid

func _wadis() -> void:
	if _system != null:
		return
	_system = SystemRecipe.from_seed(SEED)
	for b in _system.bodies:
		for p in _system.design.places_on(b.id):
			if p.id == WadooSource.PLACE:
				_place = p
				_body = b
	_grid = ShipLibrary.resolve(String(ShipLibrary.STARTER), ShipLibrary.load_from_dir())["grid"]

## A saved ship at `at`, flying, with its layout.
func _part(ship_name: String, at: UniversePoint, landed := false) -> Dictionary:
	return {"name": ship_name, "layout": ShipBlueprint.from_grid(_grid, ship_name).to_dict(),
		"hull": {"at": SaveCodec.upoint(at), "turn": SaveCodec.basis(Basis.from_euler(Vector3(0.3, 1.0, 0.2))),
			"v": [3.0, 4.0, 5.0], "w": [0.1, 0.0, 0.0], "landed": landed}}

## A version-`world` save, aboard `aboard`, of `ships`.
func _save(world: int, ships: Array, aboard := "Ship", avatar := {"mode": "walking"}) -> Dictionary:
	return {"format": SaveGame.FORMAT, "world": {"seed": SEED}, "ships": ships, "aboard": aboard,
		"avatar": avatar, "fleet": {"next": 3}, "bases": {"next": 1, "sites": []}, "home": {},
		"generators": {"asteroids": 1, "salvage": 1, "system": 1, "world": world}}

## The point `metres` from Wadoo along `bearing` on WADIS's ground.
func _near_wadoo(metres: float) -> UniversePoint:
	var terrain := WorldTerrain.new(_body.recipe)
	var d := _place.local_dir(metres, 0.0, terrain.radius)
	return _body.point.plus(d * (terrain.radius + terrain.height_at(d) + 5.0))

func _pad_point() -> UniversePoint:
	var terrain := WorldTerrain.new(_body.recipe)
	var at: Array = _place.layout()["pad"]["at"]
	var d := _place.local_dir(float(at[0]), float(at[1]), terrain.radius)
	return _body.point.plus(d * (terrain.radius + terrain.height_at(d)))

func _hull_at(part: Dictionary) -> UniversePoint:
	return SaveCodec.to_upoint(part["hull"]["at"])

func test_a_version_4_save_landed_20_km_from_wadoo_restarts_on_the_pad():
	_wadis()
	var old := _save(4, [_part("Ship", _near_wadoo(20000.0), true)])
	var now := SaveGame.migrate(old)
	var ship: Dictionary = now["ships"][0]
	var above := _hull_at(ship).minus(_pad_point())
	var stance := Ship.stance_depth_of(_grid)
	assert_almost_eq(above.length(), stance, 0.5, "its stance plane on the pad's ground")
	assert_true(bool(ship["hull"]["landed"]), "landed")
	assert_eq(SaveCodec.to_vec3(ship["hull"]["v"]), Vector3.ZERO, "at rest")
	assert_eq(int(now["generators"]["world"]), 5)
	assert_eq(now["aboard"], "Ship", "you are aboard it")
	assert_eq(now["avatar"]["mode"], "walking")
	assert_eq(_hull_at(old["ships"][0]).minus(_near_wadoo(20000.0)).length(), 0.0, "the dictionary passed in is not changed")

func test_a_version_4_save_with_you_outside_on_wadis_brings_you_aboard():
	_wadis()
	var me := {"mode": "field", "at": SaveCodec.upoint(_near_wadoo(20000.0)), "v": [1.0, 0.0, 0.0], "pitch": 0.2}
	var now := SaveGame.migrate(_save(4, [_part("Ship", _near_wadoo(20000.0), true)], "Ship", me))
	assert_eq(now["avatar"]["mode"], "walking")
	assert_false(now["avatar"].has("at"))
	assert_eq(now["avatar"]["pitch"], 0.2, "the rest is kept")

func test_a_second_ship_on_wadis_hovers_over_the_pad_300_m_from_the_next():
	_wadis()
	var ships := [_part("Ship", _near_wadoo(20000.0), true), _part("Ship2", _near_wadoo(8000.0), true),
		_part("Ship3", _near_wadoo(9000.0))]
	var now := SaveGame.migrate(_save(4, ships))
	var pad := _pad_point()
	var one := _hull_at(now["ships"][1]).minus(pad)
	var two := _hull_at(now["ships"][2]).minus(pad)
	var up := (pad.minus(_body.point)).normalized()
	assert_almost_eq(one.dot(up), OldWadisSave.HOVER, 5.0, "1000 m over the pad")
	assert_almost_eq(one.distance_to(two), OldWadisSave.SPACING, 1.0, "300 m from the next")
	assert_almost_eq(absf((two - one).dot(_place.frame().x)), OldWadisSave.SPACING, 1.0, "along the pad's east axis")
	assert_false(bool(now["ships"][1]["hull"]["landed"]))

func test_a_version_4_save_in_space_is_unchanged():
	_wadis()
	var far := _body.point.plus(Vector3(5.0e7, 0.0, 0.0))
	var old := _save(4, [_part("Ship", far)])
	assert_eq(SaveGame.migrate(old), old)

func test_a_version_5_save_is_untouched():
	_wadis()
	var old := _save(5, [_part("Ship", _near_wadoo(20000.0), true)])
	assert_eq(SaveGame.migrate(old), old)

## A point `above` m over the centre of WADIS, along Wadoo's direction.
func _over_centre(above: float) -> UniversePoint:
	return _body.point.plus(_place.dir() * above)

## The old WADIS was about twice as wide: a ship landed on its surface stands
## ground_radius_m from the centre, far past the new 27.5 km radius.
func test_a_ship_landed_on_the_old_larger_surface_is_found_and_moved():
	_wadis()
	gut.p("radius_m %.1f, ground_radius_m %.1f, air_top %.1f" % [_body.recipe.radius_m,
		_body.recipe.ground_radius_m, _body.recipe.air_top()])
	assert_eq(_body.recipe.radius_m, 27500.0)
	assert_gt(_body.recipe.ground_radius_m, 40000.0, "the old radius, a good deal larger")
	var old_surface := _over_centre(_body.recipe.ground_radius_m + 300.0)
	var now := SaveGame.migrate(_save(4, [_part("Ship", old_surface, true)]))
	assert_almost_eq(_hull_at(now["ships"][0]).minus(_pad_point()).length(), Ship.stance_depth_of(_grid), 0.5,
		"on the pad")

## And one parked in the old air, just under where it ended; one just past it stays.
func test_a_ship_in_the_old_air_is_found_and_one_past_it_is_not():
	_wadis()
	var top := _body.recipe.ground_radius_m + _body.recipe.air_top()
	var inside := SaveGame.migrate(_save(4, [_part("Ship", _over_centre(top - 100.0))]))
	assert_true(bool(inside["ships"][0]["hull"]["landed"]), "moved to the pad")
	var past := _save(4, [_part("Ship", _over_centre(top + 100.0))])
	assert_eq(SaveGame.migrate(past), past)

func test_a_home_in_a_base_is_left_as_it_is():
	_wadis()
	var old := _save(4, [_part("Ship", _near_wadoo(20000.0), true)])
	old["home"] = {"base": "Base1"}
	assert_eq(SaveGame.migrate(old)["home"], {"base": "Base1"}, "a base's name, no place to move")
