# Release readiness | آمادگی انتشار

**Status checked: 10 December 2026 · QA scope: draft PR #116 · [Live `main` history](https://github.com/miladesmaeilpoor85-cell/Divslayer/commits/main/)**

This file separates verified engineering status from items that still require the project owner's private files, evidence, device testing, or legal review. A passing CI run is not a release approval.

**وضعیت در ۱۰ دسامبر ۲۰۲۶ · شواهد آزمون مربوط به پیش‌نویس PR شمارهٔ ۱۱۶ است، نه انتشار رسمی.**

این سند وضعیت فنیِ تأییدشده را از مواردی که به فایل‌های خصوصی مالک، مدارک، آزمایش روی دستگاه یا بررسی حقوقی نیاز دارند جدا می‌کند. موفقیت CI به‌معنای تأیید انتشار نیست.

## Current release-preparation checkpoint — 23 December 2026

**NO-GO for store submission.** This checkpoint supersedes the older status below for current release decisions; historical evidence is retained, not relabeled as current. Exact development source tree `49f7874fdeb73fc503d06b7df30bcda4c32908ec`, remote dev commit `848726e28d48b160665ac138ae1c8290743078ef`; default `main` was unchanged. Private prototypes were built from that same source tree. No store submission or production signing occurred.

Prior private prototype audit recorded both unsigned ARM architectures below 150 MB and a separate test-certificate QA package, with no production signing. Exact artifact identities and detailed audit evidence are retained privately; these prototypes are not release downloads.

The two unsigned prototypes used a provisional candidate package and version; the QA package used a test certificate, not a production key. Prior reports record zero permissions, minSDK 24 and targetSDK 36, identical 2266 runtime asset entries across all three, and 676 registered media paths with no unregistered or contradicted rows. These are historical structural reports, not a current final-build inspection. A rebuild may have different bytes/hashes; identify and audit any new package independently. Never represent a prior prototype as the final signed installable release.

Current source contains four story chapters and recent verified original replacements for Pahlavan artwork, Warden artwork and six shaders; the previous missing CC0 cue metadata was reconciled. The current registry labels and packaging correspondence are not independent legal clearance of private commercial receipts. Keep the prior historical rights warnings below as context, not current row counts. Ordinary native play and WebGL captures are development evidence, not proof of final Android rendering, sound, touch, backup/restore or performance.

Remaining publication gates:
- Confirm one production package identity, version/code history and the owner-authorized securely managed production signing identity for both stores. Use the private split procedure [ANDROID_LOCAL_SPLIT_RELEASE.md](ANDROID_LOCAL_SPLIT_RELEASE.md); do not use retired test keys.
- Retain and verify commercial-use evidence and permissions for the actual packaged assets, including AI-provider commercial-use terms/receipts. No fabricated evidence or external disclosure of private receipts.
- Validate the exact final signed APKs (signature/identity, SDK/ABI, permissions, size, rights, alignment, integrity), then install and comprehensively playtest the same bytes on real Android, including offline flows, release saves, audio, graphics, touch and lifecycle. Do not use prior source/emulator/WebGL results as a substitute.
- Confirm publisher identity/contact, store package reservation, age rating/ESRA status, current panel requirements, pricing and lawful approvals; complete [privacy_policy.md](privacy_policy.md) and [store_listing_fa.md](store_listing_fa.md) without placeholders; capture genuine final-build screenshots. No submission or public distribution until separately authorized.

**وضعیت فعلی: غیرآماده برای ارسال.** خروجی‌های خصوصی گزارش‌شده، بیلدهای انتشار امضاشده نیستند و آزمایش واقعی همان APK نهایی، هویت ناشر/بسته، امضا، حقوق دارایی‌ها و الزامات فروشگاه هنوز شرط انتشارند.

---
## Historical record — 10 December 2026

## Verified engineering status | وضعیت فنی تأییدشده

The current QA artifact and external testing steps are documented in [ANDROID_EXTERNAL_TESTING.md](ANDROID_EXTERNAL_TESTING.md). Production identity, signing continuity, and private export settings remain owner-only inputs.

- Public source repository: `miladesmaeilpoor85-cell/Divslayer`, default branch `main`.
- Godot project main scene: `res://scenes/main.tscn`.
- A historical tested game-code baseline, `9fc428df9475e066d9403c9cd77e4d50f95302e8`, passed all four Godot 4.7.2 headless test shards in [run 46307002397](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46307002397). Creative Tools validation also passed in [run 46307002502](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46307002502). Later PRs #80, #81 and #82 changed documentation only; they did not change game code. These automated repository checks are not physical-device or store-release approval.
- Current draft QA evidence: [PR #116](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/116) head `6ecee4825b633d99b4eb50c74e6666f47fc04924`; exact GitHub CI test-merge checkout `144fd9b3fef86bbd608babe108c55601025f366c`. [Android QA run 48498192674](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674) exported and signed a debug APK, checked the package and passed title/class selection, synthetic Shadowfen Continue and dodge, Rostam Continue/lane, Hom swipe and Crypt restart in the API 35 x86_64 emulator. The previous November APK was splash-only for visual evidence; that does not describe the current run. See the [external QA guide](ANDROID_EXTERNAL_TESTING.md) for the exact download and scope.
- The QA build added Ashkbus of Kushan's exclusive Turanian Arrowfall attack: three separated warning zones, falling arrows, dodgeable gaps, one-hit-per-volley protection, and cancellation when Ashkbus is staggered during the warning.
- The CI workflow downloads Godot 4.7.2 and verifies its SHA-256 before importing the project and running the headless suite. The asset pipeline in [ASSET_PIPELINE.md](ASSET_PIPELINE.md) adds dependency-free artwork/audio integrity checks and exact coverage validation against the artwork rights register.
- The production Android export preset, production package identity, and production signing configuration remain private and must be verified separately. QA manifest values must not be treated as proof of production release readiness.
- The `main` branch history was rewritten on 18 November 2026. Anyone holding an older clone must create a fresh clone; do not merge or push old history back into `main`.

## Merged Chapter IV work | فصل چهارم ادغام‌شده

- PR #38 integrated the coordinated weather, dodge, Thornwood, and Alborz vertical-slice work into `main`; PR #37 subsequently integrated the High Eyrie side-area and three-phase Gale Warden encounter. See [PR #38](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/38) and [PR #37](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/37).
- These integrations do not mean every environment asset is final. Alborz still has temporary/reused ground and character/prop art; the remaining dedicated art and its rights evidence are release tasks.
- Main now has multi-frame Starter attacks for Warrior and Rogue. Mage Starter and Paladin Starter still need genuine attack poses; the other 30 directional hero attack clips are one-pose clips. See [the animation pipeline audit](ANIMATION_PIPELINE.md).

## Latest animation readiness | آمادگی انیمیشن

The production manifest has 36 directional hero attack clips across 12 class/gear appearances. Warrior Starter and Rogue Starter have three four-frame directional clips each (six multi-frame clips total); the other 30 clips remain single-pose attacks. The runtime/asset import path supports reviewed attack atlases and contact-frame timing, but this is not evidence that all four classes or all gear tiers have complete combat animation. Commercial-use evidence for the currently registered attack artwork remains unverified.

## Android release blockers | موارد لازم برای خروجی اندروید

- **Private export preset:** `export_presets.cfg` is present in `.gitignore` and is not tracked in the public tree. The public `project.godot` does not declare the production Android application ID/package identifier. Confirm the established package ID, version code, target/minimum SDK, architecture, permissions, and asset exclusions from the owner's private export settings. Do not invent a new package ID for an app that may already have been distributed.
- **Signing key:** The legacy test keystore/private key/certificate in an older private project archive are exposed and retired. The owner confirmed on 18 November 2026 that no APK signed with them was distributed to external testers or users, so no external install base requires that test key for updates. Never use or upload that material. Before the first external release, generate a **new production signing key locally**, keep two secure offline backups, and keep its password out of GitHub and chat.
- **Credential/cache follow-up:** A sample signing password appeared in an older public developer note. The current branches no longer contain that note's password, but GitHub's cached view from an old commit was previously observed and cache removal remains unconfirmed. The legacy test key is retired; never reuse its password for any production key or other service. A history rewrite does not invalidate old clones or caches.
- **QA build versus release:** [current QA download](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674/artifacts/16379951088) is a temporary-key debug APK (`com.example.divslayer.qa`, `0.43.0-qa`, version code 1). GitHub lists the ZIP at 199,974,306 bytes, ending **24 December 2026, 07:53:53 UTC**. APK SHA-256: `bc6ac819c810618db3eca9040f1aa46a1360aa6fbf44adca782d8583332924b7`. The optional in-place upgrade/Continue workflow was skipped on this PR run; there is no current physical-device sign-off, production AAB or production-signed release evidence. No draft or QA evidence establishes a store release.
- **Google Play target API:** As of 31 August 2026, new apps and app updates submitted to Google Play must target Android 16 / API level 36 or higher. The 0.43.0 QA APK manifest was verified at target SDK 36, but its export preset is QA-only. The *production* target SDK remains unverified until the owner's private production export configuration is reviewed. See [Google Play's official target API policy](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en-en).
- **Play signing:** Decide whether to use Play App Signing and distinguish the private upload key from the app-signing key. If the game has already been distributed, preserve the established application ID and valid update-signing continuity. See [Google Play App Signing](https://support.google.com/googleplay/android-developer/answer/9842756).

## Asset rights audit | ممیزی حقوق دارایی‌ها

### Current soundtrack rights-policy check — 21 November 2026

Suno's current paid-plan help article says commercial-use rights apply to outputs downloaded while subscribed to a paid plan; its Terms (effective 3 September 2026) further require a permitted download within the plan's allowance through a Suno-approved channel. The 30 recorded Suno V6 / Hoosha API tracks have no per-track receipts, download-path evidence, account-plan proof, or written confirmation of Hoosha's authorization in the repository. **All 30 remain UNVERIFIED.** A Hoosha listing or feature description does not independently prove that this exact route qualifies under Suno's approved-channel terms. Request written confirmation from Suno and Hoosha, and retain each track's generation ID, task ID, date, plan/payment evidence, approved-download proof, and dated terms privately. Do not publish account details or credentials. See [Suno paid-plan rights](https://help.suno.com/en/articles/9601665) and [Suno Terms effective 3 September 2026](https://suno.com/terms).

The artwork register at this draft contains **409 records: 404 `UNVERIFIED` and five `VERIFIED` with a recorded proof reference**. These are repository status counts, not an independent review of the private evidence.

- **Music:** All 30 soundtrack tracks are present under `assets/audio/music/`; project records identify them as generated with Suno V6 through the Hoosha API and explicitly say that commercial-use status still needs verification. The credits now track `UNVERIFIED` status and a per-track private-proof reference, rather than implying a blanket commercial-use grant. The repository does not contain independent evidence for each track. Suno's current help page says commercial-use rights apply to songs downloaded while on a paid plan; its Terms restrict permitted commercial exploitation to downloads through an approved Suno channel. The Hoosha API route is not independently verified. Retain receipts, generation/task IDs, dates, plan/account status, API authorization, download route, and dated terms in a private archive. Do not treat the current metadata claim as proof. See [Suno commercial rights](https://help.suno.com/en/articles/9601665) and [Suno Terms](https://suno.com/terms).
- **Ambience and SFX:** The metadata records 7 ambience items and 8 sound-effect entries as CC0. Verify their source files and matching license notices individually; do not extend these notices to the soundtrack or artwork.
- **Artwork:** [`docs/ASSET_RIGHTS_REGISTER.csv`](ASSET_RIGHTS_REGISTER.csv) records actual review status. Keep private supporting evidence out of the repository and do not mark a row verified without checking it. Green technical asset CI is not evidence that the unresolved rows are cleared.
- **Fonts and icons:** The repository contains separate license notices for its fonts and icon sets. Preserve those notices in any distribution and re-check them if assets are replaced.

## Technical/security audit | ممیزی فنی و امنیتی

See [TECHNICAL_SECURITY_AUDIT_0.40.0.md](TECHNICAL_SECURITY_AUDIT_0.40.0.md) for a historical read-only review of the 0.40.0 tree; it is not a fresh audit of the current 0.43.0 code.

## Legal and community status | وضعیت حقوقی و مشارکت

- The project is **source-available, not open source** under its current provisional proprietary notice.
- The current `LICENSE` is provisional and has not been reviewed as a final agreement.
- `CLA.md` is a draft only. Obtain qualified legal review in Germany and other relevant markets before accepting code, art, audio, translation, or other contributions under commercial-use terms.
- Until the contributor process is reviewed and explicitly published, accept bug reports and feature discussions through Issues only; do not treat a pull request as accepted or promise payment/rights terms.

## Historical cache follow-up | پیگیری cache تاریخچهٔ قدیمی

The current `main` branch no longer contains the old sample password in its rewritten `DEV_NOTES.md` history. However, GitHub still served the original file when it was requested directly through an old commit SHA. This means server-side cache removal has **not** been confirmed.

GitHub Support's documented policy says it will assist with cached-view and unreachable-object removal only for sensitive data where the risk cannot be mitigated by rotating the affected credential. Rotate a real affected credential first, if applicable, and then submit a private request through [GitHub Support](https://support.github.com/contact). Provide the repository name, affected PR count (0 known), the original affected commit, and an honest explanation that this history was reconstructed through the GitHub Git Data API rather than `git-filter-repo`; therefore no `git-filter-repo` First Changed Commit report exists. Support may decline if the data is not considered sensitive or rotation is sufficient.

## Fresh clone after the history rewrite | دریافت clone تازه پس از بازنویسی تاریخچه

In Termux, create a new directory instead of trying to push an older clone:

```sh
cd ~/storage/downloads
git clone https://github.com/miladesmaeilpoor85-cell/Divslayer.git Divslayer-clean
cd Divslayer-clean
git status
git log -1 --oneline
```

If the directory already exists, choose a different new folder name. Back up uncommitted personal changes from the old folder before discarding it. Never push or merge the old clone's pre-rewrite history into the new `main`.

---

**Release decision:** Not ready for store release or commercial distribution. Verify production app identity/signing and export settings, complete physical-device release testing, and resolve outstanding asset-rights, privacy and legal gates. For this draft, the artwork register records 404 unresolved entries and the soundtrack register lists 30 tracks without verified evidence. No production signing, device acceptance or commercial clearance has been inferred from green QA.
