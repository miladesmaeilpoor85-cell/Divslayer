# Divslayer | دیوکش

A Persian-mythology-inspired action RPG made with Godot.

یک بازی اکشن نقش‌آفرینی با الهام از شاهنامه و اسطوره‌های ایرانی، ساخته‌شده با Godot.

[![Godot CI](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/workflows/godot-ci.yml/badge.svg?branch=main)](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/workflows/godot-ci.yml)

**Status / وضعیت:** The project remains under development. Version: **0.43.0**. Current `main` HEAD is shown in the [live commit history](https://github.com/miladesmaeilpoor85-cell/Divslayer/commits/main/). The latest tested game-code baseline `9fc428df9475e066d9403c9cd77e4d50f95302e8` passed all four Godot 4.7.2 headless shards in [run 46307002397](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46307002397); the documentation refresh and later importer/QA-tool update on `main` do not change gameplay code, project settings or Android export settings; the latest main CI result is tracked by [run 46318587541](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46318587541). The latest installable Android QA artifact was exported by [run 46054264277](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46054264277) from game-code commit `2ed61c97dc83b91ff5ebb6ae4d96541d33af1864` (the same game-code baseline remains on current `main`; later changes added documentation and importer/QA tooling, not gameplay or Android export configuration). The workflow verified the APK package/signature, installed and launched it on an Android emulator, detected `OnGodotSetupCompleted`, confirmed the app remained in the foreground, and found no fatal native signal or Godot script/parse error among the checks it runs. The captured image is the Godot splash screen, not proof of the title menu or gameplay. Installable artifact [15225259008](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46054264277/artifacts/15225259008) is retained until **11 December 2026, 19:09:27 UTC**. APK SHA-256: `935a941ac6a9c696979c89b42bdc90b6a07c57d505965ab7f9bd6df4bd6352ac`. Package: `com.example.divslayer.qa`; version `0.43.0-qa` (code 1); min SDK 24; target SDK 36; ABIs ARM64-v8a, ARMv7 and x86_64. This temporary-debug-signed QA package is not a production release or a fresh Android export from the current `main` HEAD. See [the current external tester guide](docs/ANDROID_EXTERNAL_TESTING.md). Chapter IV and High Eyrie/Gale Warden remain integrated through merged PRs [#37](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/37) and [#38](https://github.com/miladesmaeilpoor85-cell/Divslayer/pull/38).

**وضعیت:** پروژه همچنان در حال توسعه است. نسخهٔ فعلی **0.43.0** است و آخرین HEAD شاخهٔ `main` را می‌توان در [تاریخچهٔ زندهٔ commitها](https://github.com/miladesmaeilpoor85-cell/Divslayer/commits/main/) دید. آخرین خط مبنای کد بازی یعنی `9fc428df9475e066d9403c9cd77e4d50f95302e8` هر چهار بخش تست headless در Godot 4.7.2 را در [اجرای 46307002397](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46307002397) با موفقیت گذرانده است؛ به‌روزرسانی مستندات و اصلاح بعدی ابزار importer/QA در `main` تغییری در کد گیم‌پلی، تنظیمات پروژه یا خروجی Android ایجاد نکرده‌اند؛ وضعیت CI فعلی شاخهٔ اصلی در [اجرای 46318587541](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46318587541) دنبال می‌شود. جدیدترین APK آزمایشی قابل نصب در [اجرای Android QA شمارهٔ 46054264277](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46054264277) از commit کد بازی `2ed61c97dc83b91ff5ebb6ae4d96541d33af1864` ساخته شده است؛ تغییرات بعدی شاخهٔ اصلی که در این بازه ثبت شده‌اند مستنداتی بوده‌اند. گردش‌کار، شناسه و امضای APK را بررسی کرد، آن را در شبیه‌ساز اندروید نصب و اجرا کرد، نشانگر `OnGodotSetupCompleted` را ثبت کرد، باقی‌ماندن برنامه در پیش‌زمینه را تأیید کرد و در بررسی‌های تعریف‌شدهٔ خود هیچ سیگنال fatal بومی یا خطای اسکریپت/Parse گودوت پیدا نکرد. تصویر ذخیره‌شده فقط صفحهٔ آغاز Godot را نشان می‌دهد و اثبات منوی اصلی یا گیم‌پلی نیست. فایل نصب‌پذیر [Artifact 15225259008](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/46054264277/artifacts/15225259008) تا **۱۱ دسامبر ۲۰۲۶، ساعت ۱۹:۰۹:۲۷ UTC** نگهداری می‌شود. SHA-256 فایل APK: `935a941ac6a9c696979c89b42bdc90b6a07c57d505965ab7f9bd6df4bd6352ac`. شناسهٔ بسته `com.example.divslayer.qa`، نسخهٔ `0.43.0-qa` (کد ۱)، حداقل SDK برابر ۲۴، target SDK برابر ۳۶ و معماری‌های ARM64-v8a، ARMv7 و x86_64 است. این بستهٔ QA با کلید موقت Debug امضا شده و نسخهٔ انتشار رسمی یا خروجی تازه از HEAD فعلی `main` نیست. راهنمای تست‌کنندگان در [این سند](docs/ANDROID_EXTERNAL_TESTING.md) قرار دارد.

## Repository history / تاریخچه مخزن

On 18 November 2026, the `main` branch history was rewritten to remove an old sample signing password from historical developer notes. Anyone with a clone created before that date should make a fresh clone before contributing; do not merge or push the old clone's history back into `main`. Back up any uncommitted personal work separately first.

در ۱۸ نوامبر ۲۰۲۶ تاریخچه شاخهٔ `main` برای حذف یک گذرواژهٔ نمونه از یادداشت‌های قدیمی بازنویسی شد. اگر پیش از این تاریخ مخزن را clone کرده‌اید، پیش از هر مشارکت clone تازه بگیرید؛ تاریخچهٔ clone قدیمی را دوباره با `main` ادغام یا push نکنید. ابتدا از تغییرات شخصیِ commit‌نشده جداگانه پشتیبان تهیه کنید.

## Development documents / اسناد توسعه

- [AAA implementation roadmap — 2 December 2026](docs/AAA_IMPLEMENTATION_ROADMAP_2026-12-02.md) — phased implementation tasks, current repository evidence, acceptance criteria, reusable-tool decisions and release blockers.
- [Combat Feel and RPG progression standard](docs/COMBAT_AND_RPG_DESIGN_STANDARD.md) — action readability, game feel, enemy roles, boss phases, progression, balance and quest structure.
- [Level Design Standard](docs/LEVEL_DESIGN_STANDARD.md) — stage structure, spatial guidance, dungeon topology, pacing, environmental storytelling and mobile UX.

- [Release readiness](docs/RELEASE_READINESS.md) — current Android, rights, legal, and security blockers.
- [Development status — 30 November 2026](docs/DEVELOPMENT_STATUS_2026-11-30.md) — verified map/class coverage, natural-player journeys, Dialogue Manager routes, and remaining acceptance gates.
- [Asset-rights evidence requirements](docs/ASSET_RIGHTS_EVIDENCE_REQUEST.md) — per-file proof needed for all image, music, CC0 audio, font, and icon records.
- [External Android testing](docs/ANDROID_EXTERNAL_TESTING.md) — current verified QA APK, checksum, installation notes, and tester checklist.
- [Production Android release setup](docs/ANDROID_RELEASE_SETUP.md) — private identity/signing checklist; no production signing workflow is enabled.
- [Integration review — 20 November 2026](docs/INTEGRATION_REVIEW_2026-11-20.md) — coordination status for PRs #25, #26, and #36.
- [Chapter IV wind system](docs/CHAPTER_04_WIND_SYSTEM_IMPLEMENTATION.md) — implemented controller and remaining gameplay integration.
- [Alborz art production brief](docs/ALBORZ_ART_PRODUCTION_BRIEF.md) — dedicated environment and scout asset requirements.
- [Animation pipeline audit](docs/ANIMATION_PIPELINE.md) — current atlas facts and runtime limits.
- [Animation production plan](docs/ANIMATION_PRODUCTION_PLAN.md) — real multi-frame work for Warrior, Mage, Rogue, and Paladin.
- [Visual upgrade program](docs/VISUAL_UPGRADE_PROGRAM.md) — staged character, combat, VFX, and Alborz art priorities.
- [Art direction guide](docs/ART_DIRECTION_GUIDE.md) — visual identity, character/creature/environment design, and Godot sprite standards.
- [Class visual design](docs/CLASS_VISUAL_DESIGN.md) — class identities, combat animation beats, and sprite-sheet requirements.
- [Asset pipeline](docs/ASSET_PIPELINE.md) — image/audio integrity checks and the artwork rights-register workflow; the current evidence gaps are documented in [the asset-rights checklist](docs/ASSET_RIGHTS_EVIDENCE_REQUEST.md).
- [Multi-tool production pipeline](docs/MULTITOOL_PIPELINE.md) — GDScript/Python analysis, FFmpeg audio checks, image inspection, and map-layout previews.
- [Creative applications workflow](docs/CREATIVE_TOOLS.md) — Krita, Audacity, LMMS, and Blender smoke tests and source-project handling.
- [Google Flow cinematic production pack](docs/GOOGLE_FLOW_PRODUCTION_PACK.md) — a bilingual teaser shot plan and prompt pack; generation remains a manual task in the owner's Flow account.
- [Gemini Omni video generation](docs/GEMINI_OMNI_VIDEO_SETUP.md) — a manual, cost-controlled GitHub Actions workflow; generation requires an owner-configured `GEMINI_API_KEY` secret and is never triggered by pull-request validation.


## Current combat animation status / وضعیت فعلی انیمیشن مبارزه

The production manifest now has six multi-frame directional light-attack clips: Warrior Starter and Rogue Starter, each with four frames in down/up/side directions. Mage and Paladin still need authored Starter attack frames, and the other 30 directional attacks remain one-pose clips. Six-pose class illustrations in the menu/hero folio are not gameplay combat animation. See [the animation pipeline audit](docs/ANIMATION_PIPELINE.md).

در Manifest فعلی شش کلیپ حملهٔ سبکِ چندفریمی ثبت شده است: Warrior Starter و Rogue Starter، هرکدام با چهار فریم در سه جهت پایین، بالا و نیم‌رخ. برای Mage و Paladin هنوز فریم‌های اختصاصی حملهٔ Starter لازم است و ۳۰ کلیپ جهت‌دار دیگر همچنان تک‌فریمی‌اند. تصاویر شش‌حالتهٔ کلاس‌ها در منو و دفترچهٔ قهرمان، انیمیشن مبارزهٔ داخل بازی محسوب نمی‌شوند. جزئیات در [ممیزی خط لولهٔ انیمیشن](docs/ANIMATION_PIPELINE.md) آمده است.

## Goals / اهداف

- Share project progress and receive feedback from the community.
- Keep official publishing, distribution, branding, and release decisions under the project owner's control.

- نمایش روند پیشرفت پروژه و دریافت بازخورد از جامعه.
- حفظ کنترل انتشار رسمی و تصمیم‌های تجاری نزد مالک پروژه.

## Community feedback / بازخورد جامعه

You are welcome to report bugs, suggest features, and discuss the project through GitHub Issues. **Please do not submit code, art, audio, or other pull requests for inclusion at this time.** The contributor terms and third-party asset review are not yet finalized. This notice will be updated when a clear, reviewed contribution process is ready.

از ثبت باگ، پیشنهاد قابلیت و گفت‌وگو درباره پروژه در بخش Issues استقبال می‌شود. **لطفاً در حال حاضر درخواست ادغام شامل کد، تصویر، صدا یا سایر مشارکت‌ها ارسال نکنید.** شرایط مشارکت و بررسی مجوز دارایی‌های اشخاص ثالث هنوز نهایی نشده است. پس از آماده‌شدن روند روشن و بررسی‌شده، این اطلاعیه به‌روزرسانی خواهد شد.

## Release and asset records / انتشار و سوابق دارایی‌ها

See [release readiness](docs/RELEASE_READINESS.md) and the [per-file image rights register](docs/ASSET_RIGHTS_REGISTER.csv) for verified status and outstanding release checks.

برای مشاهده وضعیت انتشار و موارد باقی‌مانده، [چک‌لیست آمادگی انتشار](docs/RELEASE_READINESS.md) و [فهرست حقوق تک‌تک تصاویر](docs/ASSET_RIGHTS_REGISTER.csv) را ببینید.

## License / مجوز

**Source-available, not open source.** Public access does not grant redistribution, modified-build publication, commercial use, or asset-reuse rights. See [LICENSE](LICENSE). Third-party materials remain subject to their own licenses.

**کد منبع قابل مشاهده است، اما پروژه متن‌باز نیست.** عمومی‌بودن مخزن به‌خودی‌خود اجازه بازتوزیع، انتشار نسخه تغییریافته، استفاده تجاری یا استفاده مجدد از دارایی‌ها را نمی‌دهد. فایل [LICENSE](LICENSE) را ببینید. دارایی‌های اشخاص ثالث تابع مجوزهای خود هستند.

## Security / امنیت

Signing keys, certificates, passwords, API tokens, and private data must never be committed. The published source was prepared to exclude signing material and generated build files, but contributors should still review changes carefully. See [SECURITY.md](SECURITY.md).

هرگز کلیدهای امضا، گواهی‌ها، رمزهای عبور، توکن‌های API یا اطلاعات خصوصی را در مخزن قرار ندهید. سورس منتشرشده برای کنارگذاشتن فایل‌های امضا و خروجی‌های تولیدی آماده شده است؛ بااین‌حال همه تغییرات باید با دقت بررسی شوند. فایل [SECURITY.md](SECURITY.md) را ببینید.
