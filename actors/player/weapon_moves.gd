class_name WeaponMoves
extends RefCounted
## Basic attacks per weapon type. This is the main feel table.
##  power     multiplies weapon damage          range, angle  reach in metres and arc in degrees
##  poise     stagger dealt                     step          metres the swing carries you forward
##  stamina   cost                              tilt          roll of the visible slash, degrees (90 = overhead)
##  pace      playback speed of the clip        flip          true swings left to right
##  turn      degrees per second you can still steer during the wind-up
## Timing (hit frames, cancel points) comes from assets/anims/timing.json through Timing.

const TABLE := {
	&"dagger": {"nominal_speed": 1.75, "poise": 0.8, "light": [
			{"anim": &"attack_light_dagger_1", "power": 0.72, "range": 2.0, "angle": 95, "poise": 6, "step": 0.9, "stamina": 7, "tilt": -20},
			{"anim": &"attack_light_dagger_2", "power": 0.72, "range": 2.0, "angle": 95, "poise": 6, "step": 0.8, "stamina": 7, "tilt": 25, "flip": true},
			{"anim": &"attack_light_dagger_3", "power": 0.46, "range": 2.2, "angle": 60, "poise": 5, "step": 1.0, "stamina": 8, "tilt": 0, "hits": 2},
			{"anim": &"attack_light_dagger_4", "power": 0.82, "range": 2.0, "angle": 110, "poise": 7, "step": 0.8, "stamina": 7, "tilt": 10, "flip": true},
			{"anim": &"attack_light_dagger_5", "power": 0.74, "range": 2.3, "angle": 100, "poise": 10, "step": 1.3, "stamina": 10, "tilt": -35, "hits": 2, "knockback": 2.0}],
		"heavy": [
			{"anim": &"attack_heavy_dagger_1", "power": 2.0, "range": 2.4, "angle": 50, "poise": 20, "step": 1.8, "stamina": 17, "tilt": 0, "crit_chance": 0.15},
			{"anim": &"attack_heavy_dagger_2", "power": 0.85, "range": 2.3, "angle": 130, "poise": 9, "step": 1.2, "stamina": 18, "tilt": 15, "hits": 3}],
		"sprint": {"anim": &"attack_heavy_dagger_1", "power": 1.7, "range": 2.5, "angle": 60, "poise": 16, "step": 3.4, "stamina": 14, "tilt": 0}},
	&"sword": {"nominal_speed": 1.15, "poise": 1.0, "light": [
			{"anim": &"attack_light_1h_1", "power": 0.85, "range": 2.5, "angle": 120, "poise": 12, "step": 0.8, "stamina": 10, "tilt": -18},
			{"anim": &"attack_light_1h_2", "power": 0.85, "range": 2.5, "angle": 120, "poise": 12, "step": 0.8, "stamina": 10, "tilt": 18, "flip": true},
			{"anim": &"attack_light_1h_3", "power": 0.95, "range": 2.9, "angle": 55, "poise": 14, "step": 1.3, "stamina": 11, "tilt": 0},
			{"anim": &"attack_light_1h_4", "power": 1.35, "range": 2.6, "angle": 90, "poise": 24, "step": 1.0, "stamina": 14, "tilt": 78, "knockback": 3.0}],
		"heavy": [
			{"anim": &"attack_heavy_1h_1", "power": 1.80, "range": 2.7, "angle": 80, "poise": 32, "step": 1.2, "stamina": 22, "tilt": 80, "knockback": 3.0},
			{"anim": &"attack_heavy_1h_2", "power": 1.90, "range": 2.8, "angle": 170, "poise": 34, "step": 1.1, "stamina": 24, "tilt": 8, "flip": true, "knockback": 4.0}],
		"sprint": {"anim": &"dash_strike", "power": 1.35, "range": 2.9, "angle": 60, "poise": 22, "step": 3.6, "stamina": 16, "tilt": 0}},
	&"mace": {"nominal_speed": 0.95, "poise": 1.0, "light": [
			{"anim": &"attack_light_1h_1", "power": 0.95, "range": 2.3, "angle": 100, "poise": 20, "step": 0.7, "stamina": 12, "tilt": -30, "pace": 0.92},
			{"anim": &"attack_light_1h_2", "power": 0.95, "range": 2.3, "angle": 100, "poise": 20, "step": 0.7, "stamina": 12, "tilt": 30, "flip": true, "pace": 0.92},
			{"anim": &"attack_light_1h_4", "power": 1.45, "range": 2.4, "angle": 80, "poise": 36, "step": 0.9, "stamina": 16, "tilt": 85, "knockback": 3.0}],
		"heavy": [
			{"anim": &"attack_heavy_1h_1", "power": 2.00, "range": 2.5, "angle": 80, "poise": 48, "step": 1.0, "stamina": 25, "tilt": 88, "pace": 0.95, "knockback": 4.0},
			{"anim": &"attack_heavy_1h_2", "power": 2.00, "range": 2.6, "angle": 160, "poise": 44, "step": 1.0, "stamina": 25, "tilt": 5, "flip": true, "pace": 0.95, "knockback": 5.0}],
		"sprint": {"anim": &"attack_heavy_1h_1", "power": 1.50, "range": 2.5, "angle": 80, "poise": 36, "step": 3.0, "stamina": 18, "tilt": 85}},
	&"greatsword": {"nominal_speed": 0.8, "poise": 1.0, "armor_windup": true, "light": [
			{"anim": &"attack_light_2h_1", "power": 1.00, "range": 3.3, "angle": 150, "poise": 24, "step": 0.9, "stamina": 15, "tilt": -12, "knockback": 2.0},
			{"anim": &"attack_light_2h_2", "power": 1.00, "range": 3.3, "angle": 150, "poise": 24, "step": 0.9, "stamina": 15, "tilt": 12, "flip": true, "knockback": 2.0},
			{"anim": &"attack_light_2h_3", "power": 1.50, "range": 3.4, "angle": 80, "poise": 40, "step": 1.2, "stamina": 20, "tilt": 82, "knockback": 4.0}],
		"heavy": [
			{"anim": &"attack_heavy_2h_1", "power": 2.35, "range": 3.5, "angle": 75, "poise": 62, "step": 1.4, "stamina": 30, "tilt": 88, "knockback": 5.0},
			{"anim": &"attack_heavy_2h_2", "power": 1.35, "range": 3.5, "angle": 300, "poise": 34, "step": 1.2, "stamina": 32, "tilt": 4, "hits": 2, "knockback": 4.0}],
		"sprint": {"anim": &"attack_light_2h_1", "power": 1.35, "range": 3.4, "angle": 160, "poise": 34, "step": 3.2, "stamina": 20, "tilt": -8, "knockback": 4.0}},
	&"greataxe": {"nominal_speed": 0.7, "poise": 1.0, "armor_windup": true, "light": [
			{"anim": &"attack_light_2h_1", "power": 1.05, "range": 3.0, "angle": 180, "poise": 28, "step": 0.8, "stamina": 16, "tilt": -8, "pace": 0.95, "knockback": 3.0},
			{"anim": &"attack_light_2h_2", "power": 1.05, "range": 3.0, "angle": 180, "poise": 28, "step": 0.8, "stamina": 16, "tilt": 8, "flip": true, "pace": 0.95, "knockback": 3.0},
			{"anim": &"attack_light_2h_3", "power": 1.65, "range": 3.0, "angle": 85, "poise": 50, "step": 1.0, "stamina": 22, "tilt": 86, "pace": 0.95, "knockback": 3.0}],
		"heavy": [
			{"anim": &"attack_heavy_2h_2", "power": 1.45, "range": 3.2, "angle": 360, "poise": 40, "step": 1.3, "stamina": 32, "tilt": 2, "hits": 2, "knockback": 5.0},
			{"anim": &"attack_heavy_2h_1", "power": 2.60, "range": 3.2, "angle": 80, "poise": 75, "step": 1.2, "stamina": 33, "tilt": 88, "knockback": 4.0}],
		"sprint": {"anim": &"attack_light_2h_3", "power": 1.60, "range": 3.1, "angle": 90, "poise": 48, "step": 3.0, "stamina": 22, "tilt": 85, "knockback": 5.0}},
	&"staff": {"nominal_speed": 0.9, "poise": 1.0, "ranged": true, "light": [
			{"anim": &"attack_light_staff_1", "kind": "projectile", "power": 0.80, "speed": 27.0, "range": 26, "homing": 1.6, "poise": 8, "step": 0.0, "stamina": 6, "width": 0.5},
			{"anim": &"attack_light_staff_2", "kind": "projectile", "power": 0.80, "speed": 27.0, "range": 26, "homing": 1.6, "poise": 8, "step": 0.0, "stamina": 6, "width": 0.5},
			{"anim": &"attack_light_staff_3", "kind": "projectile", "power": 0.50, "speed": 25.0, "range": 26, "homing": 2.2, "poise": 8, "step": 0.0, "stamina": 9, "width": 0.5, "count": 3, "spread": 16.0}],
		"heavy": [
			{"anim": &"attack_heavy_staff_1", "kind": "projectile", "power": 1.90, "speed": 21.0, "range": 28, "homing": 1.0, "poise": 32, "step": -0.4, "stamina": 20, "width": 0.9, "explode_radius": 2.6, "knockback": 3.0}],
		"sprint": {"anim": &"attack_light_staff_3", "kind": "melee_arc", "power": 1.10, "range": 2.8, "angle": 150, "poise": 26, "step": 2.4, "stamina": 14, "tilt": 5, "knockback": 6.0}},
	&"bow": {"nominal_speed": 0.88, "poise": 1.0, "ranged": true, "draw": true, "light": [
			{"anim": &"bow_release", "kind": "projectile", "power": 1.0, "speed": 54.0, "range": 60, "poise": 12, "step": 0.0, "stamina": 8, "width": 0.4, "arrow": true}],
		"heavy": [
			{"anim": &"bow_heavy_release", "kind": "projectile", "power": 1.95, "speed": 72.0, "range": 80, "poise": 34, "pierce": 2, "step": -0.5, "stamina": 20, "width": 0.45, "arrow": true, "knockback": 4.0}],
		"sprint": {"anim": &"bow_release", "kind": "projectile", "power": 0.8, "speed": 50.0, "range": 50, "poise": 12, "step": 0.0, "stamina": 8, "width": 0.4, "arrow": true}},
	&"": {"nominal_speed": 1.0, "poise": 0.8, "light": [
			{"anim": &"attack_light_1h_1", "power": 0.6, "range": 1.8, "angle": 90, "poise": 8, "step": 0.7, "stamina": 8, "tilt": 0},
			{"anim": &"attack_light_1h_2", "power": 0.6, "range": 1.8, "angle": 90, "poise": 8, "step": 0.7, "stamina": 8, "tilt": 0, "flip": true}],
		"heavy": [{"anim": &"attack_heavy_1h_2", "power": 1.2, "range": 2.0, "angle": 100, "poise": 24, "step": 1.2, "stamina": 18, "tilt": 0, "knockback": 4.0}],
		"sprint": {"anim": &"dash_strike", "power": 1.0, "range": 2.0, "angle": 70, "poise": 18, "step": 3.0, "stamina": 14, "tilt": 0}},
}
## Falling attack for melee weapons: damage grows with the drop.
const PLUNGE := {"anim": &"leap_slam", "kind": "nova", "scaling": &"melee", "power": 1.5, "radius": 2.4, "poise": 55, "stamina": 18, "step": 0.0, "knockback": 4.0}


static func of(type: StringName) -> Dictionary:
	return TABLE.get(type, TABLE[&""])
