# QA-1510 source recovery — 2026-12-12

The owner requested that the 15 local fixes from the existing private 2D Android QA-1510 build be restored to the Codex branch. Source baseline: PR #116 head `f0899f7be8c5d564f6fe48973270032b236cf8af`; original Codex handoff head `b933ebd0d0fd3c5ec5a3dccf83eb2f3f75b97e18`.

## Recovery evidence

- Input: saved `Divslayer-2D-Android-Private-QA-1510.apk`, version 0.43.0-qa-bundle1510. Verified SHA-256: `5b69c2166c3e66099e7f27e447c2f1a8806e69cc16fdc4e456b0853c0bb44296`.
- The historical bundle README identifies 15 local fixes, but their original patches/commit history were not available. The recovery uses the compiled GDScript tokenizer buffers of the owner's APK, not guessed fixes.
- A new Godot 4.7.2 pack produced from the reconstructed source matched **240/240 shared GDScript buffers byte for byte**, including all 16 changed game scripts, two revised tests, and one new test. The sole changed raw game map (`data/Maps/alborz.json`) also matched exactly.
- The source branch retains three pre-existing Android checkpoint fixture scripts absent from that particular APK. Source formatting/comments may not be identical to the historical local originals; runtime tokens are verified. Compared the non-cache common files in the APK and exported pack: all identical. The two scene cache differences were already present in the unmodified branch export; UID cache is build-generated.
- No APK, signing material, cache, test save, or private artifact is committed. No merge to main or public release. The five newer shrine candidates remain separate.

## Recovered behavior (grouped by feature; not claimed to reproduce the original commit boundaries)

- Story Pulad/Puladvand cannot engage simultaneously; attacks and stagger/status cannot activate the inactive sibling.
- Story King waits for the actual approach; the intro owns its opening frame.
- King core remains visibly exposed during the armor reheating window; corrected HUD and reheating wording.
- King's stomp and Pulad's furrow warnings reflect their contact padding.
- Arzhang's eclipse danger circle has explicit dodge feedback.
- Responsive boss bar width and wrapping; suppress overlapping map titles and reserve the entire visible bar for toast placement.
- Boss intro is acknowledged only after intentional skip/completion; stale timers cannot close a replacement intro. Acknowledgment saves without rotating the previous backup.
- Potions and crafting/shop labels use one current heal formula; combat text reports actual healed HP even when capped or fractional. Added the recovered bilingual touch regression to the ordinary test suite.
- Alborz's three authored guards have stable IDs; partial defeats remain credited on reload, dynamic guards cannot satisfy the story requirement, and tests cover reload and repeated kills.
- Correct bilingual promise on Hom's reward, Rostam's return-to-training lines, Jamshid's Kindling Key road progression, and rematch/respawn potion wording.

## Verification and release boundary

Godot headless source import and pack export were completed. Godot tokenizer buffer equality is evidence that the recovered executable code corresponds to the original private QA build; it is not a physical Android playtest or an APK signing/release procedure.
