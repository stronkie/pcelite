class_name Ent
extends Node3D
## Anything in space: ships, missiles, rocks, crates, mines, stations,
## bases, gates, lane rings, jump holes, planets, the sun.

var kind = ""            # ship missile rock frag crate mine station base gate ring hole planet sun derelict belt
var label = ""
var radius = 1.0
var vel = Vector3.ZERO
var speed = 0.0
var max_speed = 0.0
var turn = 1.0
var hull = 1.0
var max_hull = 1.0
var shield = 0.0
var role = -1
var hostile = false
var provoked = false
var def = {}
var model = ""
var data = {}            # what else the thing needs (link id, base index, cargo good...)
var timer = 0.0
var fire_t = 0.0
var stun = 0.0
var target: Ent = null
var dead = false
var age = 0.0
var engine: Node3D = null
var wing_slot = 0
var spin = Vector3.ZERO
var big = false          # stations, bases, planets: not removed far away

func fwd() -> Vector3:
	return -global_transform.basis.z

func is_ship() -> bool:
	return kind == "ship"
