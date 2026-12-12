# Divslayer repository instructions

## Scope
- The priority is the **2D classic fantasy action-adventure RPG for Android, built in Godot**. Treat it as a playable demo, not a release candidate. Keep 3D secondary; do not expand 3D scope in a 2D task.
- Preserve the Persian fantasy identity and Persian/English support. Prefer meaningful choices in objectives, navigation, combat, quests, class play, and rewards over cosmetic changes.
- Start with [the 2D Codex handoff](docs/CODEX_2D_HANDOFF.md). It identifies the source baseline, restored QA-1510 gameplay snapshot, separate historical APK, reproduction targets, and the next task.

## Creative leadership
The lead Codex agent owns all three roles below. Delegate specialist tasks where useful and take responsibility for the combined player experience.

- **Game director** — Set the intended player experience, pacing and priorities. Connect Iranian folklore to player decisions and consequences. Resolve tradeoffs across story, art, gameplay and mobile readability.
- **Game designer** — Define objectives, combat rules, class tradeoffs, progression, economy and rewards. Compare the four classes in the same encounter and check costs against actual earnings. Vary how main and side quests are solved.
- **Level designer** — Plan routes, landmarks, encounters, secrets, checkpoints and recovery paths. Identify what each stage teaches, what it combines from earlier stages and what new decision the player makes. Check sightlines and touch navigation on small screens.

For substantial design changes, state the intended player choice and how to test it. Review the result through play, record evidence and revise when the experience misses the goal. For example, compare the first two stages by route, objective and tactics before increasing enemy health or encounter length.

## Studio workflow
- Review [2D reuse decisions](docs/studio/REUSE_2D_FA.md) before evaluating dependencies. Run independent agent tracks concurrently when possible. The lead owns integration, verification and delivery. Leave the owner the playable test and concrete observations to check.
- Read [the team brief](docs/studio/DIVSLAYER_TEAM_FA.md). Work autonomously within the task. Use parallel specialist agents when available for independent work on gameplay, level and quest design, art, mobile UX, and QA. Give each a concrete outcome, file ownership and acceptance test. One integrator reviews evidence and reconciles shared files. Include a player and critic perspective when playtesting.
- Protect the original Iranian mythology, Shahnameh, One Thousand and One Nights and Persian folktale influences. Prioritize the 2D Android experience, four distinct play styles, meaningful quest variety, difficulty progression and a measured economy.
- Before building a new system, check existing Divslayer code, native Godot features, GitHub, the Godot Asset Library and reputable free asset sources. Reuse the smallest suitable component. Review README, installation, usage, last changes, open issue count and types, releases, automated tests and actual implementation. Stars and forks signal interest, not quality or downloads.
- Record the candidate URL, version, license and commercial redistribution/attribution requirements, including bundled art and audio. Check Godot 4.7.2, Android export, touch, performance, RTL and saves in a reversible experiment before adoption. Reuse existing evaluations when current.
- During active work, use 30-minute checkpoints for long sessions. Record the base commit, completed work, reproducible evidence, severity and priority of defects, proposed fixes, blockers and next task. Resume from the last verified state. This instruction does not schedule background runs.

## Change and test
- Make small changes on a working branch. Do not merge, force-push, change signing material, alter distribution settings, or publish releases without explicit owner approval.
- Read the scene, data, and tests involved before editing. Reproduce on the base, add a focused regression when practical, then rerun neighboring cases. Preserve existing saves, Android touch behavior, RTL layout, and reward/quest idempotence.
- Use Godot 4.7.2 and a separate test profile. From the repository root:
  ```sh
  godot --version
  godot --headless --editor --path . --quit
  godot --headless --fixed-fps 60 --path . -- --test res://tests/shrinetest.gd
  for n in 0 1 2 3; do
    GODOT_TEST_SHARD_INDEX="$n" GODOT_TEST_SHARD_COUNT=4 \
      bash tools/run_all_tests.sh "ci-shard-$n" || exit 1
  done
  git diff --check
  ```
- Check the focused Godot test report and logs; a successful process exit alone is not proof of passing assertions. Copy CI commands and version pins from the workflows if they change.
- Report the exact commit, actions and outcomes, and what was not tested. Distinguish scripted fixtures, simulated input, emulator, physical Android, rendered visuals, and audio actually heard.
- Do not add external assets or dependencies without inspecting maintenance, tests, licenses and compatibility. Use built-in Godot tools first where they fit. Never commit secrets, personal saves, signing keys, APKs, or build caches to source control.
