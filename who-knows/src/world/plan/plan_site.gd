class_name PlanSite
extends RefCounted

## A place the plan sets aside (docs/superpowers/specs/2026-11-19-wadis-land-design.md
## §5.5): where an oasis, a stretch of shore, a kept disc or the lab lies. Plain
## data, written while the plan is built and only read after.

## OASIS: low, level, dry open ground a wild oasis may be built on. SHORE: a flat
## ledge by the sea. KEPT: a hand-made place, the plan's kept disc round it. LAB:
## a stretch of the lab canyon's wall near its head, with open sky beside it, for
## the lab to be sunk into (the smaller WADIS spec §7; WorldPlan.lab_site).
enum Kind { OASIS, SHORE, KEPT, LAB }

var kind: Kind
## The site's middle, a unit direction: on a LAB site, the middle of the wall
## stretch, at the wall's foot.
var dir := Vector3.UP
## Metres: how far the site reaches from its middle.
var radius := 0.0
## Degrees, as PlaceDesign.heading: clockwise from north, seen from above, the
## way the site's layout faces (a shore site faces the water, a lab site out
## from its wall).
var heading := 0.0
## 0 for flat to 1 for rough: the plan's base's slope over the site's radius,
## WorldPlan.SITE_ROUGH_SLOPE (a rise of 1 in 10) being 1.
var level := 0.0
## Lower is better, within a kind.
var rank := 0.0
## A LAB site's alone: the ends of its wall stretch, unit directions at the
## wall's foot; the least the wall stands over the floor along it, metres; and
## the middle of the circle of open floor beside it, a unit direction
## (WorldPlan.LAB_SKY across).
var wall_from := Vector3.ZERO
var wall_to := Vector3.ZERO
var wall_height := 0.0
var sky_centre := Vector3.ZERO
