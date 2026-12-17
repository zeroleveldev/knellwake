# Balance

**It is a model, not a playtest.** Every time below comes from `tests/balance_sim.gd`, an expected-value calculation run on the real tables with real `CharacterData`. It is good for comparing builds and catching broken curves. It cannot tell whether a fight feels right. Replace its assumptions with measured values as soon as people have played.

Run it again after any change to `data/`:

```
godot --headless -s tests/sim_cli.gd -- brief                        # medians and spread
godot --headless -s tests/sim_cli.gd                                 # every class and path
godot --headless -s tests/sim_cli.gd -- xp                           # time to level 30
godot --headless -s tests/sim_cli.gd -- detail vanguard 1 25 elite   # damage by source
tools/test.sh rpg
```

## Curves

| What | Formula | Where |
|---|---|---|
| Experience for the next level | `60 l^1.65 + 40 l` | `CharacterData`, copied in `data/curves.gd` (a test compares them) |
| Enemy health | `x 1.2^(l-1)` to level 30, then `x 1.12` a level; 80% at level 1, full from level 5 | `Enemies.scaled()` |
| Enemy damage | `x 1.09^(l-1)` | `Enemies.scaled()` |
| Enemy armour | follows the armour formula, so the share stopped at equal level stays constant | `Enemies.scaled()` |
| Enemy poise | `x (1 + 0.045 (l-1))` | `Enemies.scaled()` |
| Enemy experience | `x (1 + 0.115 (l-1))` | `Enemies.xp_for()` |
| Deep Toll | +2 enemy levels per tier | `Enemies.DEEP_TOLL_LEVELS` |
| Quest experience | share of the level's need `x 0.62` | `Quests.XP_SCALE` |

Health grows faster than damage because player damage multiplies from several sources (weapon, attribute, talents, criticals), while survival grows mostly from health and armour. Combat must read enemy numbers through `Enemies.scaled(row, level, toll_tier)`.

## Rules the numbers rely on

- **Stat operators.** Stats read with `value()` take `flat`; stats read with `mult()` take `inc` or `more`. The lists are in `data/affixes.gd`.
- **`power`** is per hit, projectile or tick. `leave_ground.power` is per second.
- **`heal_on_hit`** is a share of **maximum health** per enemy struck. **`companion_heal`** is too, per companion hit. Player damage grows many times faster than player health, so a share of damage would be nothing early and immortality late.
- **`crit_bleed`** is based on weapon damage, not on the size of the critical hit, so that slow heavy hits do not gain twice.
- **Companions** (`companion: true`) take health as a share of the owner's health, and attack power as a share of the owner's weapon damage times `summon_damage`.

## Fight model

Seven classes, three paths each, at levels 1, 5, 10, 15, 20, 25 and 30, against the average foe of the tier at the same level.

| Assumption | Value |
|---|---|
| Gear | Items one level behind the player, each with the average of suitable properties: 1 property an item at level 5, 2 at 10, 3.2 at 20, 4.5 at 30. Upgrades 1 / 2 / 5 / 8 at the same levels. No relics. |
| Talents | All points into one path, deepest first, the remainder into the next path |
| Time spent attacking, melee / ranged | normal 80 / 90%, elite 68 / 74%, boss 55 / 60% |
| Attacks aimed at the player | one every 2.4 s (normal), 1.1 s (pack of three), 2.2 s (elite), 2.1 s (boss) |
| Attacks avoided | by class: shield users block 45%, parry 14% and dodge 14%; ranged classes avoid 68% |
| Enemies inside lasting ground | 60-70% of its duration |
| Flasks | 4, each 40% of health |
| Race | Stoneborn for everyone, so race differences are not measured |

A time to die of 999 s means the model never dies. It is a cap, not a measurement.

## Results

Median of the 21 builds, in seconds. Spread is the fastest and slowest build against the median.

| Level | 1 | 5 | 10 | 15 | 20 | 25 | 30 | Target |
|---|---|---|---|---|---|---|---|---|
| Normal | 3.3 | 4.4 | 4.2 | 4.3 | 4.0 | 3.6 | 3.8 | 3-6 |
| Normal spread | .86-1.38 | .59-1.51 | .50-1.59 | .49-1.92 | .52-2.00 | .56-2.45 | .52-2.25 | .75-1.25 |
| Pack of three | 6.6 | 7.4 | 6.2 | 6.4 | 4.6 | 4.8 | 5.5 | |
| Elite | 13.8 | 15.8 | 17.1 | 17.7 | 15.2 | 14.4 | 15.2 | 12-25 |
| Elite spread | .80-1.16 | .87-1.33 | .66-1.30 | .78-1.18 | .65-1.47 | .65-1.33 | .75-1.33 | .75-1.25 |
| Boss | 97 | 133 | 121 | 136 | 109 | 116 | 121 | 90-200 |
| Boss spread | .73-1.14 | .72-1.24 | .75-1.23 | .73-1.16 | .81-1.22 | .80-1.26 | .76-1.28 | .75-1.25 |
| Time to die to a boss | 118 | 161 | 203 | 229 | 213 | 221 | 243 | longer than the kill |
| Unavoided hits to die, normal / elite / boss | 14 / 9 / 8 | 17 / 11 / 10 | 18 / 12 / 10 | 17 / 12 / 10 | 15 / 10 / 9 | 14 / 10 / 8 | 13 / 9 / 7 | |

**Level 30 arrives after 19.0 hours** with 36 of the 47 story and side quests done (target 18-25). Levels 5 / 10 / 15 / 20 / 25 arrive at 0.8 / 3.1 / 6.4 / 10.6 / 14.8 hours. Experience comes from kills 44%, quests 35%, exploration 9%, events 6% and bounties 5%. The model assumes 62 normal and 4 elite kills an hour, 42 minutes a main quest, 21 a side quest, 5 discoveries an hour and a dungeon every four to five hours.

## Outside the targets

All medians are inside their targets. These single builds are not. Paths are numbered from 0, in the order of `Talents.PATHS`.

- **Normals vary the most**, from half to 2.45 times the median. A normal dies in two to five actions, so one extra swing moves the result a long way.
- **Elites: 26 of 147 cells are more than 25% from the median.**
  - Fast: vanguard path 1 at levels 20 and 25 (0.70, 0.65; 9.4 s at the quickest), emberwright path 2 at 10 and 20 (0.65, 0.64), with smaller misses for emberwright paths 0 and 1 and strider path 1.
  - Slow: duskblade path 2 at level 20 (1.47), and oathkeeper paths 0 and 2 at 25 and 30 (1.26 to 1.34). The rest are between 1.26 and 1.32.
  - 19 cells take less than the 12 s target; none takes more than 25 s.
- **Bosses: 10 of 147 cells are more than 25% out**, all between 0.72 and 1.28. Stormcaller (71 s) and emberwright (77 s) finish a level 1 boss too fast, but no boss is met at level 1. Above that, only stormcaller path 1 at level 20 is under 90 s (88 s).
- **Oathkeeper path 2 is close to unkillable from level 20** in the model (679 s against a boss at 20, the cap from 25), paid for with the slowest boss kills. Watch it first in play.
- **Vanguard paths 0 and 1 at level 5 have no margin** against a boss: they kill in 153 and 158 s and die in 152 s. Hroda is meant to be met nearer level 7.

## What the tests hold

`tests/test_rpg.gd` is looser than the design targets, so that a small edit to one talent does not break the build:

- median normal 2.5-6.5 s, elite 12-25 s, boss 90-200 s at every level
- from level 10, each build's average over elites and bosses within 25% of the median, and no single cell outside 0.6-1.5
- from level 5, time to die above 95% of the time to kill, for elites and bosses
- level 30 in 18-25 hours, with at least 33 quests done

## Needed in core

Class passives live in `flags` on the class row. `CharacterData.recalculate()` reads only race flags, so the strider's `moving_regen` does nothing yet. After `_add_flags(r.get("flags", {}))` add:

```gdscript
_add_flags(c.get("flags", {}))
```
