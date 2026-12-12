# Divslayer 2D / Android: Codex handoff

Divslayer is a classic fantasy action-adventure RPG in development for Android. Its world draws on Iranian mythology, Persian folktales, the Shahnameh and One Thousand and One Nights.

دیوکش یک بازی اکشن‌ماجراجویی و نقش‌آفرینی در سبک فانتزی کلاسیک است که با موتور گودوت برای اندروید ساخته می‌شود. دنیای بازی از اساطیر و افسانه‌های ایرانی، شاهنامه و داستان‌های هزار و یک شب الهام می‌گیرد.

## Start here

- **Source baseline:** draft [PR #116](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/116), head `f0899f7be8c5d564f6fe48973270032b236cf8af` on `fix/zal-jamshid-handoff`. This handoff branch starts there, not at `main`, and now restores the executable changes from QA-1510. Neither the PR nor this handoff is merged into `main`.
- **QA-1510 gameplay changes are now restored to source.** The saved APK was built on the PR baseline plus 15 local fixes. Its original local commit history was not available. The executable GDScript token buffers were compared with a fresh Godot 4.7.2 export from this branch; only changed source was reconstructed, retaining the existing source and comments where possible. At the [recovery commit](https://github.com/miladesmaeilpoor85-cell/Divslayer/commit/02f00b8af68e4553947854e47e8b0c1332f319d1), all 240 script buffers shared by the APK and restored export matched byte for byte, including the recovered potion test. The follow-up changes only the Alborz test driver and suite scheduling, not gameplay. The Alborz map also matched byte for byte. Three additional Android checkpoint test scripts already on the branch were retained. See [QA-1510 recovery](QA_1510_RECOVERY.md) for scope and verification. The five shrine candidates below remain newer, separate proposed changes. The historical APK was not built from this commit, and the GitHub draft release has no attached binary. No signing or distribution settings were changed.
- The launch scene is `scenes/main.tscn`. Start gameplay investigation in `scripts/main.gd`, `scripts/game.gd`, `scripts/player.gd`, the relevant chapter script, map, or UI file. `project.godot` wires `Game` through `visual3d/session.gd` (which extends `scripts/game.gd`); do not remove shared wiring just because the work is 2D. Shrines use `scripts/shrine.gd`, `data/Tables/V16_SHRINE_LIST.json`, and corresponding maps in `data/Maps/`.

## First task: review and integrate the shrine fixes

The files below are **patch candidates**, not active source changes. Each was checked against the exact source base and tested separately in Godot. They edit the same script, so apply and test one at a time, in small commits. Reconcile overlapping hunks by preserving the behavior of both changes; do not force-apply or assume all individual results carry over to the combined version.

| Candidate | What to reproduce and protect |
| --- | --- |
| [01 Shadows](codex-candidates/01-shadows-catch-feedback.patch) | After a Watcher catches the player, the reason should appear near where they restart; leave detection and the catch effect unchanged. |
| [02 Embers](codex-candidates/02-embers-cold-blade-hint.patch) | A cold blade hitting an unresolved, unlit brazier should explain the required heat. A miss should stay silent. |
| [03 Weight](codex-candidates/03-weight-safe-reset.patch) | A single lever strike should reset both dependent blocks when safe, including when one occupies the other's home. A blocked home must not move a stone onto the player or an enemy. |
| [04 Fuse](codex-candidates/04-fuse-cold-blade-hint.patch) | A cold hit on the barrel should explain ignition. A miss stays silent; keep the hot-blade fuse and blast unchanged. |
| [05 Tides](codex-candidates/05-tides-plate-feedback.patch) | Stepping on the far plate while toads remain should show their count once per step-on. Both gate requirements and one-time altar reward still apply. |

Begin with **05 Tides**: reproduce the silent blocked plate with three and two live toads, review the patch, add a tracked FA/EN touch regression, and verify no message while off the plate, no repeat while standing, and unchanged opening and payout. Then take the other candidates individually. Use the existing shrine suite and all four headless shards before recommending a merge. Keep patch and verification work separate from rebalancing.

A prior exact-source run on normal difficulty with simulated touch completed five shrines (Shadows, Embers, Weight, Fuse, Tides), including return/re-entry checks on altar payouts. Light and Echoes were not completed in that sequence; this is not a whole-game, audiovisual, or device test.

## Then: Android demo priorities

1. **Observe a real game start and a save/resume.** Test fresh start and Continue on physical Android if available, including the route from Zabol through the forest to Arzhang. Record base/head/build, the device and exact result. Verify HP, stamina, mana and coins can be read while moving and during boss UI. Exercise the crypt retry, no duplicate one-time rewards, and the existing save upgrade path. On narrow screens and safe areas, check Persian and English without assuming headless layout asserts prove readability.
2. **Improve what players do between fights.** Inventory main and side quests; flag those that repeat objective, route, rhythm and consequence. Make later challenges teach and combine skills rather than merely inflate enemy HP or length. Compare four classes on the same encounter: melee action, ranged magic, agile stealth, and heavy defense. Each should have a real tradeoff and viable choices. Audit earnings and costs from playthroughs before adjusting the economy.
3. **Keep release gated.** Use [Android QA workflow](../.github/workflows/android-qa-apk.yml) and [headless CI workflow](../.github/workflows/godot-ci.yml) as the current build/test definitions. On a non-default branch verify what actually triggers; do not assume the branch push exports an APK. Check the exact run SHA, APK digest and signer; do not present debug signing as release signing. Track old-to-new saves, physical-device input/performance, rendered HUD and heard audio, and the artwork/music rights audit separately. A green run does not clear any of those gates by itself.

## Suggested first Codex prompt (FA)

«روی همین شاخه و فقط روی نسخهٔ دوبعدی اندروید کار کن. اول AGENTS.md و docs/CODEX_2D_HANDOFF.md رو بخون. ایراد صفحهٔ زیارتگاه جزر و مد رو روی خط مبنا بازتولید کن، اصلاح 05 رو بررسی و در یک تغییر کوچک وارد کن و برای فارسی و انگلیسی آزمون لمس اضافه کن. تست زیارتگاه‌ها رو اجرا کن. نتیجه و چیزهایی که واقعاً تست نکردی رو بگو. روی main ادغام نکن و چیزی منتشر نکن.»
