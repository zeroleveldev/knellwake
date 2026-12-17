class_name DamageInfo
extends RefCounted

enum Result { HIT, BLOCKED, PARRIED, EVADED, KILLED, IGNORED }
const TYPES: Array[StringName] = [&"physical", &"fire", &"frost", &"storm", &"poison", &"radiant", &"hollow"]

var source: Node3D ## attacker body, may be freed by the time damage lands
var amount := 0.0 ## after attacker bonuses, before defender mitigation
var type := &"physical"
var level := 1
var crit_chance := 0.0
var crit_mult := 1.5
var is_crit := false
var poise := 10.0
var knockback := 0.0
var origin := Vector3.ZERO
var can_block := true
var can_parry := true
var can_evade := true
var is_dot := false
var is_player_owned := false
var status: Dictionary = {} ## {id, chance, duration, potency}
var bonus_vs: Dictionary = {} ## {status, more}
var tags: Array[StringName] = [] ## melee, ranged, spell, heavy, light, ability id ...
