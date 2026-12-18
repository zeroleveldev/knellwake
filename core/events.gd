extends Node
## Global signal bus. Areas talk through these, never by reaching into each other.
@warning_ignore_start("unused_signal")

# Combat
signal damage_dealt(target: Node3D, info: DamageInfo, amount: float, result: int)
signal enemy_killed(enemy: Node3D, enemy_id: StringName, level: int, tier: String)
signal boss_engaged(boss: Node3D, title: String)
signal boss_disengaged(boss: Node3D)
signal player_died
signal player_respawned
signal lock_target_changed(target: Node3D)
signal hit_stop(seconds: float)
signal camera_shake(strength: float, seconds: float)

# Character
signal character_changed ## stats, equipment or talents were recalculated
signal xp_gained(amount: int)
signal leveled_up(level: int)
signal ability_unlocked(id: StringName)
signal ability_used(slot: int, id: StringName, cooldown: float)
signal inventory_changed
signal currency_changed(amount: int)
signal item_looted(item: Dictionary)

# World and story
signal biome_entered(id: StringName)
signal location_discovered(id: String, title: String)
signal interact_target_changed(target: Node)
signal quest_updated(id: StringName)
signal quest_completed(id: StringName)
signal event_started(id: StringName, title: String, position: Vector3)
signal event_finished(id: StringName, success: bool)
signal dungeon_entered(id: String)
signal dungeon_completed(id: String)
signal dungeon_left(id: String) ## back in the open world, cleared or not
signal waybell_rung(id: String)
signal mounted_changed(mounted: bool)

# Interface
signal open_screen(id: StringName, payload: Dictionary) ## inventory, talents, vendor, smith, dialogue, map, ...
signal close_screens
signal toast(text: String, kind: StringName) ## info, good, bad, lore
signal input_mode_changed(mode: StringName) ## desktop, touch, gamepad
