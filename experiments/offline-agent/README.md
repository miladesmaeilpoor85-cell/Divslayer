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

## Main synchronization — 2026-12-02

The branch now includes current `main` through merge commit
`8afa8dee36e54a62c6af314fd6882dd1f8bcc687`. The synchronization brought in
the current player script, animation regression suite, and Visual Agent
dispatcher workflow without overlapping or rewriting the offline-agent files.

The earlier four-class Anvil-Warden matrix above is historical evidence from
its recorded commit; it is not automatically evidence for the synchronized
head. Re-run the Python policy tests, Godot suite, and four-class runtime
scenario on the final head before promoting this PR. The agent remains an
opt-in QA tool and the documented limits above remain unchanged.
