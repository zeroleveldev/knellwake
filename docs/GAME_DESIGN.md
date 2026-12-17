# KNELLWAKE — design bible

## Premise
The land of **Orrowmere** drowned long ago. What remains is remembered by a bell. Each time the
**Great Knell** tolls, the sea withdraws and the land is remembered again, never quite the same way
(this is why every new game is a different world). The player is **Wakebound**: a drowned soul the
bell refuses to let rest. Death returns you to the last **Waybell** you rang.
Five **Wardens** were each given a *Clapper* of the Knell. They kept them, and the land rots around them.
Take all five, enter the **Unrung Court**, and face **Osmerath, the Unrung King**, who silenced the bell.
After his defeat the player can toll the Knell: **Deep Tolls** (endgame tiers) raise enemy level,
add modifiers to elites and improve loot, in the same world, as far as the player can push.

Tone: melancholy, weathered, restrained. Humour is dry and rare. Short sentences. Show by place, not by lore dump.
No names, terms, or designs from existing games.

## Visual identity
Stylised low-poly with strong silhouettes, **vertex colour only (no textures)**, soft gradient shading,
heavy coloured fog, emissive accents in verdigris `#4fd6b0` (the Knell's colour) against muted land.
UI: ink-dark panels `#12141a`, bone text `#e6dfcf`, tarnished brass `#b08d4c`, verdigris accent.
Every biome has one dominant hue, one accent and one sky.

## Biomes (level bands are fixed per biome; enemies do NOT scale to the player)
| id | name | lvl | look | enemy families | Warden (boss) |
|---|---|---|---|---|---|
| gloamwood | The Gloamwood | 1-7 | giant old trees, moss, amber shafts | gloam wolves, rootbound (bark men), hollow brigands | **Hroda, the Antlered Warden** |
| mirefen | Mirefen | 6-13 | black water, dead trees, pale fog lanterns | drowned, bog spitters, fen wisps | **Mother Sallow** |
| saltbone | The Saltbone Reach | 12-19 | salt dunes, giant ribs, sunk temples | salt scarabs, dune reavers, tomb sentinels | **Azhkarat, the Buried Sun** |
| hoarpeaks | The Hoarpeaks | 18-25 | cliffs, snow pines, frozen forts | rime wolves, frost revenants, ice golems | **Jorund Pale-Iron** |
| cinderreach | Cinderreach | 23-30 | basalt, lava cracks, ash fall | cinder hounds, ashen legion, magma brutes | **Vharn, the Furnace Saint** |
| glasswild | The Glasswild | 27-30 | singing crystal, violet dusk | shardlings, mirror knights, prism wyrmlets | Court: **Osmerath, the Unrung King** (30) |

Max level 30. Deep Tolls push enemy level to 30 + 2 x tier.

## Races (id: trait summary; all balanced, none mandatory for a class)
- `human` Orrowfolk: +8% XP, one extra talent point at 10 and 20.
- `elf` Vaelin: tall, long-eared; +6% move speed, +5% crit chance, dodge costs 10% less.
- `dwarf` Durnhald: broad, short; +12% armour, +25% poise, potions heal 15% more.
- `stoneborn` Graveling (stone elementals): craggy bulk, glowing seams; 8% less physical damage taken, immune to bleed, 5% slower dodge recovery.
- `fenn` Marsh-folk: hunched, amphibian, finned crest; 30% poison/frost resistance, health regen out of combat doubled.
- `ashkin` horned, ember-veined; +10% fire damage, gain 6% damage below 50% health.

## Classes (resource; loop)
- `vanguard` Warrior. **Fury**: builds by hitting and being hit, decays. Greatswords, axes; stagger, cleave, armour breaking.
- `duskblade` Rogue. **Edge**: fast regen, dodge-through refunds it. Daggers; bleed, poison, backstab, shadowstep.
- `emberwright` Mage. **Mana**. Staff; fire/frost/storm spells, burn/chill/shock combos, blink.
- `oathkeeper` Paladin. **Vow**: builds by blocking, parrying, healing. Mace+shield; radiant damage, wards, self heal.
- `strider` Ranger. **Focus**: regen, faster while moving. Bow; charged shots, traps, evasive leaps, hawk companion.
- `stormcaller` Shaman. **Spirit**. Mace/staff; totems, chain lightning, earth spikes, spirit beast summon.
- `spellreaver` Battle mage. **Charge**: melee hits store Charge, spells spend it. Sword; enchanted blade, teleport slashes, spellburst.

Each class: 8 abilities (unlock at 1,1,3,6,10,14,18,24), 5 hotbar slots; talent tree of 3 paths x 9 nodes
(1 point per level from 2; capstones at the end of each path), most nodes changing behaviour.

## Loot
Rarities: common, fine (1-2 affixes), rare (3-4), storied (5-6), relic (hand-made, build-changing, named).
Prefix/suffix affixes with tiers by item level. Materials: `shards` from salvage; used to upgrade, reroll and add affixes at the smith.
Currency: **Tolls** (coins).

## World content
Settlements (hub in Gloamwood + one per biome): vendor, smith, healer/respec, quest givers, stablemaster.
POIs: Waybells (respawn + fast travel), ruins, shrines (timed blessings), camps, hidden caches, sealed vaults, barrows,
dungeons (1-2 per biome, procedurally assembled rooms, traps, elite, boss), Warden arenas, rare named beasts, secret passages.
Dynamic events: ambush, caravan under attack, wandering rare, tolling rift (waves), cursed chest, duelist, treasure runner,
meteor/shard fall, lost traveller escort, hunting pack fighting another family.
Mounts: 5+, bought, quest-earned or rare drops; different speed/handling.

## Controls (desktop)
WASD move, mouse camera, LMB light, RMB heavy, Q block/parry, Space dodge, C jump, Shift sprint, Tab lock-on, E interact,
1-5 abilities, R flask, X mount, I inventory, N talents, J journal, M map, K character, Esc menu.
