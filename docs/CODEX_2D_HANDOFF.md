# Divslayer 2D / Android: Codex handoff

Divslayer is a classic fantasy action-adventure RPG in development for Android. Its world draws on Iranian mythology, Persian folktales, the Shahnameh and One Thousand and One Nights.

دیوکش یک بازی اکشن‌ماجراجویی و نقش‌آفرینی در سبک فانتزی کلاسیک است که با موتور گودوت برای اندروید ساخته می‌شود. دنیای بازی از اساطیر و افسانه‌های ایرانی، شاهنامه و داستان‌های هزار و یک شب الهام می‌گیرد.

## Start here

- **Source baseline:** draft [PR #116](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/116), head `f0899f7be8c5d564f6fe48973270032b236cf8af` on `fix/zal-jamshid-handoff`. This handoff branch starts there, not at `main`, and now restores the executable changes from QA-1510. Neither the PR nor this handoff is merged into `main`.
- **QA-1510 gameplay changes are now restored to source.** The saved APK was built on the PR baseline plus 15 local fixes. Its original local commit history was not available. The executable GDScript token buffers were compared with a fresh Godot 4.7.2 export from this branch; only changed source was reconstructed, retaining the existing source and comments where possible. At the [recovery commit](https://github.com/miladesmaeilpoor85-cell/Divslayer/commit/02f00b8af68e4553947854e47e8b0c1332f319d1), all 240 script buffers shared by the APK and restored export matched byte for byte, including the recovered potion test. The follow-up changes only the Alborz test driver and suite scheduling, not gameplay. The Alborz map also matched byte for byte. Three additional Android checkpoint test scripts already on the branch were retained. See [QA-1510 recovery](QA_1510_RECOVERY.md) for scope and verification. The five shrine fixes below are now integrated on top of that baseline. The historical APK was not built from this commit, and the GitHub draft release has no attached binary. No signing or distribution settings were changed.
- The launch scene is `scenes/main.tscn`. Start gameplay investigation in `scripts/main.gd`, `scripts/game.gd`, `scripts/player.gd`, the relevant chapter script, map, or UI file. `project.godot` wires `Game` through `visual3d/session.gd` (which extends `scripts/game.gd`); do not remove shared wiring just because the work is 2D. Shrines use `scripts/shrine.gd`, `data/Tables/V16_SHRINE_LIST.json`, and corresponding maps in `data/Maps/`.

## Forest fork and five shrine fixes (base 18dc961)

After one forest sign, follow either map ring. Gold pulses on the closer sign, turquoise marks the other. The first two signs determine which clue about Arzhang appears. The northern gate still needs two distinct signs. Existing saves use the same collection.

The patches below are historical references. Do not reapply. The two heat hints share a per-shrine cooldown.

| Candidate | What to reproduce and protect |
| --- | --- |
| [01 Shadows](codex-candidates/01-shadows-catch-feedback.patch) | After a Watcher catches the player, the reason should appear near where they restart; leave detection and the catch effect unchanged. |
| [02 Embers](codex-candidates/02-embers-cold-blade-hint.patch) | A cold blade hitting an unresolved, unlit brazier should explain the required heat. A miss should stay silent. |
| [03 Weight](codex-candidates/03-weight-safe-reset.patch) | A single lever strike should reset both dependent blocks when safe, including when one occupies the other's home. A blocked home must not move a stone onto the player or an enemy. |
| [04 Fuse](codex-candidates/04-fuse-cold-blade-hint.patch) | A cold hit on the barrel should explain ignition. A miss stays silent; keep the hot-blade fuse and blast unchanged. |
| [05 Tides](codex-candidates/05-tides-plate-feedback.patch) | Stepping on the far plate while toads remain should show their count once per step-on. Both gate requirements and one-time altar reward still apply. |

Godot 4.7.2 headless checks: run tides_feedback_test, shrine_interactions_test and forest_wagon_compass_test both with and without --en. Run crypt_gate_route_test for every clue order in both languages. Tides uses simulated touch with staged AI. The wagon route uses simulated Talk taps and driven movement without roamers. Check visual ring contrast, real enemy pressure, HUD and input on Android separately. Some legacy test processes report live resources at exit. Run all four shards before merge review.

A prior exact-source run on normal difficulty with simulated touch completed five shrines (Shadows, Embers, Weight, Fuse, Tides), including return/re-entry checks on altar payouts. Light and Echoes were not completed in that sequence; this is not a whole-game, audiovisual, or device test.

## Then: Android demo priorities

1. **Observe a real game start and a save/resume.** Test fresh start and Continue on physical Android if available, including the route from Zabol through the forest to Arzhang. Record base/head/build, the device and exact result. Verify HP, stamina, mana and coins can be read while moving and during boss UI. Exercise the crypt retry, no duplicate one-time rewards, and the existing save upgrade path. On narrow screens and safe areas, check Persian and English without assuming headless layout asserts prove readability.
2. **Improve what players do between fights.** Inventory main and side quests; flag those that repeat objective, route, rhythm and consequence. Make later challenges teach and combine skills rather than merely inflate enemy HP or length. Compare four classes on the same encounter: melee action, ranged magic, agile stealth, and heavy defense. Each should have a real tradeoff and viable choices. Audit earnings and costs from playthroughs before adjusting the economy.
3. **Keep release gated.** Use [Android QA workflow](../.github/workflows/android-qa-apk.yml) and [headless CI workflow](../.github/workflows/godot-ci.yml) as the current build/test definitions. On a non-default branch verify what actually triggers; do not assume the branch push exports an APK. Check the exact run SHA, APK digest and signer; do not present debug signing as release signing. Track old-to-new saves, physical-device input/performance, rendered HUD and heard audio, and the artwork/music rights audit separately. A green run does not clear any of those gates by itself.

## Zal’s optional forest trials

After sign one, try a class skill before inspecting sign two. The second sign opens a harder challenge until first Crypt entry, even if the first trial was skipped. The map repeats the current task. Both are optional. Each grants 10 base ultimate charge once, subject to gear and the 100 cap. Existing saves without deed flags remain valid.

| Class | First window | Second window |
| --- | --- | --- |
| Warrior | Land a heavy swing | Catch two enemies with one heavy swing |
| Mage | Land a spell | Keep three hero body lengths of separation at impact |
| Rogue | Strike from sneak | Finish an enemy from sneak |
| Paladin | Block or parry a forest contact hit | Perfectly parry one |

Check forest_deeds_test in both locales and forest_deed_save_test. These use staged targets and checkpoints. On Android check the second dialogue page, map text, live encounter availability, charge timing and touch parries with a fresh hero. Critical path remains two signs, north gate and inscription.

## The first pillar in the Sunken Crypt

After reading the inscription, the player can choose how to break the first shield pillar in each story attempt. Spend mana and break it directly to recover up to four MP, or lure Arzhang into it to extend the usual 3.2-second stagger to 4.2 seconds. Breaking it at full mana still consumes the choice. Later pillar waves, wall impacts and practice give no extra benefit. A fresh boss instance starts a new attempt.

Test both orders with arzhang_first_pillar_test. The shield HUD tests check live danger priority and the remaining-pillar instruction. The crypt lesson resume test uses a shared disposable profile across two processes. On phone, check readability during charge and the visible window for counterplay.

## Jamshid’s qanat

After receiving the Kindling Key, speak to Jamshid again before defeating Pulad. Route the remaining water north to cool the two upper vents near Puladvand or south to cool the vent beneath Pulad. Defer to scout first. No choice is required for travel. The diversion is permanent for this cycle. Rehearsal and Boss Rush keep the original hazards.

The cool cracks have turquoise chevrons and appear on the map. All unselected vents keep their original cycles. The return conversation reflects the choice. Test jamshid_water_test in both locales for choice input and forge_channels_test for hazard ticks, saved decisions, rewards and NG+ reset. Verify on Android that the cooled stone reads clearly under combat effects.

### 2026-12-13 — Class tactics, Peaks and the Trial of Embers

Base 7c71426. Compare identical attacks with all four classes using class_rhythm_test. A heavy sweep through two foes earns the Pahlavan 4 extra ultimate points. The Sage recovers 1 extra mana on melee contact with burning or frozen foes. A successful stealth strike restores 15 stamina and readies the Ayyar's dodge. A perfect parry heals the Oathbearer for 1. Check the FA/EN cards on a narrow phone.

At Sindokht before completing quest 1, compare buying both potions separately (14 gold) with the one-time pair (10). The 4 gold saved is 10% of the 40-gold starting purse and 6.7% of 60. With the earlier merchant discount, compare 11 versus 8. shop_economy_test simulates touch and a failed checkpoint. Check that the shorter catalogue remains comfortable to scroll on Android.

In the Peaks, choose a slower isolated foe west or separate the faster eastern foe from its partner. peaks_encounter_test checks first aggro from staged positions, not a continuous walk. In the trial, use the central gap, then break one flank, then keep the southern escape corridor open. In wave four, use pillars against a northern archer. trial_fronts_test covers three hero positions and the first shot. Existing enemy counts, wave rewards and difficulty multipliers are unchanged. Test actual survival and time to clear by class before tuning further.
