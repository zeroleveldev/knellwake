extends RefCounted
## Every behaviour flag, with its meaning. actors/ implements them; tests reject unlisted flags.
## `v` is the summed value from race, class, talents, relics and active buffs; 0 or absent means off.
## "weapon damage" means the same base an ability with power 1.0 would use, including the player's damage stats.
## "class element" means the damage type of the class: vanguard physical, duskblade poison, emberwright fire,
## oathkeeper radiant, strider physical, stormcaller storm, spellreaver hollow (ELEMENT below).
## Damage caused by a flag never triggers another flag.
const ELEMENT := {
	&"vanguard": &"physical", &"duskblade": &"poison", &"emberwright": &"fire", &"oathkeeper": &"radiant",
	&"strider": &"physical", &"stormcaller": &"storm", &"spellreaver": &"hollow",
}
const ALL := {
	# Race and class traits
	&"extra_talents": "One extra talent point at levels 10 and 20 (read by CharacterData).",
	&"bleed_immune": "The bleed status cannot be applied to you (set Combatant.immune).",
	&"dodge_recovery": "The recovery part of a dodge, after the invulnerable part, lasts v longer (0.05 = 5%).",
	&"rest_regen": "health_regen is multiplied by 1 + v while you have neither dealt nor taken damage for 5 s.",
	&"moving_regen": "Resource regeneration is multiplied by 1 + v while you are moving.",
	&"low_health_damage": "You deal v more damage while below 50% health.",
	# Defence
	&"cheat_death": "A hit that would kill you instead leaves you at v of maximum health and invulnerable for 1.5 s; at most once every 120 s.",
	&"block_reflect": "Blocking or parrying a hit deals v x weapon damage to the attacker if it is within 5 m.",
	&"guard_counter": "Your first basic attack or ability hit within 2 s of blocking or parrying deals v more damage.",
	&"parry_window": "The parry window lasts v seconds longer.",
	&"parry_burst": "A successful parry deals v x weapon damage in your class element to all enemies within 4 m.",
	&"hurt_nova": "Losing health to a hit releases v x weapon damage in your class element within 4 m; at most once every 0.8 s.",
	&"unstoppable": "You cannot be staggered while attacking or using an ability (any v above 0).",
	&"resource_shield": "A share v of incoming damage (at most 0.8) is taken from your resource instead, 1 point for each 1% of maximum health; no effect at 0 resource.",
	&"overheal_ward": "Healing beyond full health becomes a ward of up to v x maximum health that absorbs damage first and fades after 10 s without healing.",
	# Dodging and position
	&"evade_crit": "After a dodge avoids a hit, your next damaging hit within 3 s is a critical hit and deals v more damage.",
	&"evade_cooldown": "When a dodge avoids a hit, all ability cooldowns drop by v seconds.",
	&"dodge_blink": "Your dodge becomes a short teleport that passes through enemies and is invulnerable for its whole length (any v above 0).",
	&"backstab": "Hits on an enemy from behind (over 110 degrees from its facing) deal v more damage.",
	&"distance_damage": "Hits deal up to v more damage with distance: nothing at 6 m, all of it at 20 m.",
	# Damage conditions
	&"execute": "Hits on enemies below 30% health deal v more damage.",
	&"stagger_damage": "Hits on staggered, stunned or frozen enemies deal v more damage.",
	&"status_damage": "Hits deal v more damage for each different status on the target, up to four.",
	&"resource_damage": "You deal up to v more damage in proportion to how full your resource is.",
	# Basic attacks
	&"basic_burn": "Basic attacks have chance v to apply burn (4 s, potency 0.15).",
	&"basic_chill": "Basic attacks have chance v to apply one stack of chill (4 s).",
	&"basic_shock": "Basic attacks have chance v to apply shock (4 s).",
	&"basic_poison": "Basic attacks have chance v to apply one stack of poison (6 s, potency 0.08).",
	&"light_projectile": "Every light attack also sends a piercing bolt 12 m ahead for v x weapon damage in your class element.",
	&"heavy_shockwave": "Every heavy attack also sends a ground wave 9 m ahead, 2 m wide, for v x weapon damage.",
	&"basic_cooldown": "Each basic attack that hits reduces all ability cooldowns by v seconds (once per swing).",
	# Triggers
	&"crit_bleed": "Critical hits apply one stack of bleed (5 s) dealing v x weapon damage per second per stack (pass the finished amount as the status potency; it does not grow with the hit).",
	&"shock_chain": "A hit on a shocked enemy arcs to the nearest other enemy within 7 m for v of the damage dealt; with none in reach it strikes the same enemy for half that.",
	&"freeze_shatter": "The first hit on a frozen enemy ends the freeze and deals v x weapon damage as frost to everything within 4 m, the target included.",
	&"status_spread": "When an enemy dies, its statuses are copied to enemies within v metres, with their remaining time and stacks.",
	&"kill_explode": "Enemies you kill burst for v x weapon damage in your class element within 4 m.",
	&"kill_frenzy": "Each kill, and each critical hit on an elite or boss, grants v attack and cast speed for 6 s, stacking 5 times.",
	# Resource and abilities
	&"spend_heal": "Every 10 resource spent restores v of maximum health.",
	&"spend_empower": "After an ability that costs resource, your next basic attack within 4 s deals v more damage.",
	&"blood_price": "Abilities you cannot afford may still be used, paying v of maximum health for each 10 resource missing; this cannot kill you.",
	&"ability_echo": "Damaging abilities have chance v to repeat once, free, at half power, 0.4 s later.",
	# Companions (anything created by a summon ability, posts included)
	&"companion_heal": "Every hit landed by a companion restores v of your maximum health.",
	&"companion_burst": "A companion that expires or dies deals v x weapon damage in your class element within 5 m.",
	&"companion_strike": "Each time you use an ability that costs resource, every companion at once hits its nearest enemy for v x weapon damage.",
}
