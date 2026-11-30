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

A real Godot 4.7.2 runtime matrix on the unmodified Anvil-Warden in the Trial
map passed for all four classes on commit
`ebb879e3121e40178fcdbfb35a2f3dc4904c0c63`:

| Class | Result | Time | HP remaining | Dodges |
| --- | --- | ---: | ---: | ---: |
| Warrior | Boss defeated | 15.22 s | 64 / 64 | 3 |
| Mage | Boss defeated | 8.73 s | 48 / 48 | 2 |
| Rogue | Boss defeated | 33.45 s | 62 / 62 | 10 |
| Paladin | Boss defeated | 19.93 s | 68 / 68 | 6 |

The Rogue correction uses its 460 px Khadang Arrow range and keeps it roughly
205–265 px from the boss instead of repeatedly entering melee range. The
four-class result is from the actual Godot runtime adapter, not only a Python
policy simulation.

CI run: https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46353459681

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
