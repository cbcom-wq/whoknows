class_name SeaWater
extends Node

## The sea as something you wade and tread (the wadis land spec §7.3): each
## physics tick, for the avatar on foot on a world with a sea, it tells the
## avatar how deep the water is over the ground under it (Avatar.sea_depth,
## which Avatar.wade_depth takes the deeper of with a PoolWater's), whether it
## is treading (deeper than Avatar.TREAD_DEPTH), and how far the surface is over
## its feet. Out of the water, or off foot, all three are put back to 0.
##
## The avatar and items stand on the seabed physically (the water's collision
## layer is masked by hulls alone, WorldSurface.WATER_LAYER); this only changes
## how it feels. A plain Node with no position, and it keeps nothing between
## ticks but who to ask: nothing here a floating-origin shift can move.

var avatar: Avatar
var gravity: WorldGravity

## Watches `p_avatar` in `p_gravity`'s world.
func setup(p_avatar: Avatar, p_gravity: WorldGravity) -> void:
	avatar = p_avatar
	gravity = p_gravity

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(avatar) or gravity == null:
		return
	if avatar.mode != Avatar.Mode.FIELD:
		_dry()
		return
	var sea := gravity.sea_at(avatar.global_position)
	avatar.sea_depth = sea.x
	avatar.treading = sea.x > Avatar.TREAD_DEPTH
	avatar.surface_over_feet = -sea.y if sea.x > 0.0 else 0.0

func _dry() -> void:
	avatar.sea_depth = 0.0
	avatar.treading = false
	avatar.surface_over_feet = 0.0

func _exit_tree() -> void:
	if is_instance_valid(avatar):
		_dry()
