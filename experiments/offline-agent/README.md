# Divslayer offline player-agent baseline

This folder contains an API-free, deterministic decision policy and an opt-in
Godot runtime adapter. It is separate from production game startup and does not
change player stats, boss HP/damage, enemy attack timing, or combat balance.

## Current capability

The Godot adapter reads structured runtime telemetry from the live game:
player HP/position/cooldowns, nearby enemies, boss identity, active attack
telegraphs, spell readiness, and interactables. It maps bounded policy actions
to existing player methods. It does **not** yet use screenshot-based computer
vision; visual perception and sprite/telegraph recognition remain a separate
future layer.

Supported decisions include movement, attack, dodge, heal, spell cast, class
signature, ultimate, Rogue stealth, and nearby interaction. The adapter is
opt-in and must never be added to the production autoload list.

## Verified runtime baseline

A repeatable Godot 4.7.2 runtime matrix on the unmodified Anvil-Warden in the
Trial map passed for all four classes on commit
`9a15e54334c49c8b67af3882db34a452adbdb75b`:

| Class | Result | Time | HP remaining | Dodges |
| --- | --- | ---: | ---: | ---: |
| Warrior | Boss defeated | 15.42 s | 64 / 64 | 3 |
| Mage | Boss defeated | 11.33 s | 48 / 48 | 4 |
| Rogue | Boss defeated | 20.72 s | 54 / 54 | 6 |
| Paladin | Boss defeated | 15.46 s | 60 / 60 | 4 |

Rogue's policy keeps the boss as its movement objective, attacks an add only
when it reaches melee range, and uses stealth Khadang Arrow plus available
Bolt/Nova spells between safe spacing adjustments. It finished without taking
damage or making a melee swing in this run. The matrix is from the actual Godot
runtime adapter, not only a Python policy simulation.

The verbose teardown now explicitly stops and releases SFX/Music autoload
streams and pooled players; the latest run emitted no ObjectDB/resource leak
warnings.

CI run: https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46355527271

## Contract and safety

The policy consumes a versioned JSON observation with finite player/enemy
coordinates and health values. Invalid observations produce a no-op. Movement
vectors are normalized and bounded. The runtime adapter is only used in
explicit QA sessions; it does not change production combat scripts or balance.

## Run policy tests

```sh
python3 -m unittest discover -s experiments/offline-agent -p 'test_*.py' -v
```

## Remaining validation

- Screenshot-based perception of the player, enemies, bosses, and attack
  telegraphs is not implemented yet.
- The current four-class test is a controlled single-boss Trial encounter. It
  does not prove the full campaign, surrounding enemy pressure, inventory,
  return-to-Jamshid, or quest progression.
- Future visual/combat tests must preserve real boss mechanics and stats, and
  must save observations, actions, outcomes, screenshots, and termination
  reasons as evidence.


## Quest-aware campaign navigation (experimental)

The runtime adapter now has an opt-in navigation mode. When enabled by a QA runner,
it reads the game's existing `Game.quest_target()`, `Game.compass_point()`,
`Game.next_hop()`, and `Game.objective()` outputs rather than maintaining a
parallel hand-written story route. It moves to the correct exit between maps,
approaches the active NPC / quest point / boss objective, and only interacts
with an interactable that is spatially associated with the current objective.
Unrelated distant bosses are not selected while travelling.

Navigation mode also reads Rostam's live tutorial state. It can reach the
training post and execute the real strike, heavy strike, dodge, block, spell,
and class-signature steps. When dialogue pauses the scene tree, the adapter
switches to an always-processing mode and advances the current dialogue using
the first enabled response; it does not skip the tutorial or mutate quest flags.

This is still an experimental bounded player, not a human-equivalent agent:
- Movement currently steers toward the game's compass waypoint; it does not
  yet use full tile/obstacle pathfinding or recover every possible stuck state.
- It uses structured engine state, not screenshot-based visual perception.
- The first campaign validation is a bounded Chapter I journey; it does not
  claim full-game completion or prove optional quests / endings.
- Navigation remains disabled by default. Existing boss-matrix tests continue
  to use the previous combat-only contract unless a runner explicitly opts in.


## Akvan shockwave and falling-ice defense (experimental)

The runtime observer now samples the live `BossFx.waves` and `BossFx.lobs`
queues in addition to the ordinary circle/lane/cone telegraphs:
- Expanding waves expose the actual ring center, radius, speed-derived time
  until contact, and a radial escape direction. The policy attempts a timed
  dodge in the final contact window, matching the game's roll-through mechanic.
- Falling rocks expose their actual landing point, blast radius, and remaining
  flight time. The policy leaves the landing area early and reserves dodge for
  the final impact window.
- Both observations are read-only snapshots of effects already created by the
  boss. The agent does not change boss attack timing, damage, radius, or stats.

Python and Godot regression tests cover timed wave dodges, wave behavior when
dodge is cooling down, early movement from an ice-boulder landing zone, and
last-moment boulder dodge. A successful policy test does not itself prove a
boss kill; the seven-story-boss runtime matrix must be rerun and checked
against the actual encounter results.
