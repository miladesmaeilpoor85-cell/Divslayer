# External Android QA — Divslayer 0.43.0-qa
# آزمون بیرونی اندروید — دیوکش 0.43.0-qa

**QA evidence date / تاریخ شواهد آزمون:** 10 December 2026

**Draft PR #116 head / شناسهٔ نسخهٔ پیشنهادی:** `6ecee4825b633d99b4eb50c74e6666f47fc04924`

**Exact CI checkout / شناسهٔ ترکیب آزمایشی CI:** `144fd9b3fef86bbd608babe108c55601025f366c` (GitHub's test merge with `main`, not a merge into `main`).

**Status / وضعیت:** The standard Android emulator checks passed for this QA APK. The optional in-place upgrade test was skipped, and there is no recorded physical-device result for this APK. This is not a production release.

آزمون‌های عادی این APK در شبیه‌ساز اندروید موفق بودند. آزمون اختیاری به‌روزرسانی روی نصب قبلی اجرا نشد و هنوز گزارشی از آزمون این APK روی گوشی واقعی ثبت نشده است. این نسخهٔ رسمی انتشار نیست.

## Download / دریافت

- Android QA workflow: [run 48498192674](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674).
- Download after signing in to GitHub: [Divslayer-Android-QA-APK — 16379951088](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674/artifacts/16379951088).
- ZIP size: **199,974,306 bytes** (about 200 MB). GitHub lists expiry as **24 December 2026, 07:53:53 UTC**.
- APK filename inside ZIP: `Divslayer-QA.apk`
- Package ID: `com.example.divslayer.qa`
- Version: `0.43.0-qa` (version code 1)
- Android manifest: minimum SDK 24; target SDK 36; ABIs ARM64-v8a, ARMv7, x86_64.
- APK SHA-256: `bc6ac819c810618db3eca9040f1aa46a1360aa6fbf44adca782d8583332924b7`

The job verified the APK package and signature and printed the APK SHA-256 above. The ZIP also includes package metadata, emulator logs and selected QA screenshots. The SHA-256 above is for the extracted APK, not the ZIP.

در اجرای GitHub، شناسهٔ بسته و امضای APK بررسی شد و مقدار SHA-256 بالا ثبت شد. این مقدار برای APK پس از استخراج است، نه برای فایل ZIP.

## Installation / نصب

1. Open the artifact link while signed in to GitHub; download the ZIP.
2. Extract the ZIP and locate `Divslayer-QA.apk`.
3. Open the APK on Android. If prompted, permit installation for the browser or file manager that opened it.
4. Launch **Divslayer QA** and confirm that the title/menu screen appears.
5. Keep any production app installed; the QA package is separate and uses `com.example.divslayer.qa`.

۱. لینک Artifact را باز کن و در صورت درخواست، وارد GitHub شو؛ سپس ZIP را دریافت کن.  
۲. فایل ZIP را استخراج و `Divslayer-QA.apk` را پیدا کن.  
۳. APK را در اندروید باز کن و در صورت درخواست، اجازهٔ نصب برای همان مرورگر یا فایل‌منیجر را فعال کن.  
۴. برنامهٔ **Divslayer QA** را اجرا و ظاهرشدن منوی اصلی بازی را بررسی کن.  
۵. برنامهٔ رسمی را حذف نکن؛ شناسهٔ بستهٔ QA جداست.

### Important signing/save warning / هشدار مهم امضا و ذخیره

This workflow generates a new temporary debug signing key for every run. A later QA APK may not install as an update over an earlier QA build. If Android reports a signature conflict, stop rather than uninstalling to force an update. **Uninstalling deletes the old QA app's local save data.** For a clean-install test, use a fresh device/profile or first make and verify a backup of any important QA save. Never uninstall the production app to install a QA build.

کلید Debug این workflow برای هر اجرا به‌صورت موقت و جدید ساخته می‌شود. ممکن است APK جدید روی نسخهٔ آزمایشی قبلی نصبِ به‌روزرسانی نشود. در صورت تعارض امضا، نصب را متوقف کن. **حذف نسخهٔ آزمایشی، ذخیره‌های محلی همان برنامه را پاک می‌کند.** برای آزمون نصب تازه از دستگاه یا پروفایل تازه استفاده کن، یا ابتدا از ذخیرهٔ مهم پشتیبان بگیر و مطمئن شو قابل بازیابی است. نسخهٔ رسمی را برای نصب QA حذف نکن.

This QA APK is not signed with the production key. It must not be used for production update continuity, production save migration, Google Play submission, or as proof of store acceptance. Do not share it as an official public release.

این APK با کلید انتشار رسمی امضا نشده و برای به‌روزرسانی نسخهٔ رسمی، مهاجرت ذخیرهٔ رسمی، ارسال به Google Play یا اثبات پذیرش فروشگاه مناسب نیست. آن را به‌عنوان نسخهٔ رسمی منتشرشده معرفی نکن.

## Verify the download / بررسی صحت فایل

Linux / Termux:

```sh
sha256sum Divslayer-QA.apk
```

Windows PowerShell:

```powershell
Get-FileHash .\Divslayer-QA.apk -Algorithm SHA256
```

Expected SHA-256:

```text
bc6ac819c810618db3eca9040f1aa46a1360aa6fbf44adca782d8583332924b7
```

## Physical-device test checklist / چک‌لیست آزمایش روی گوشی واقعی

Please record only tests you actually performed. Report failures with steps to reproduce; do not mark an untested item as passed.

- [ ] Clean installation succeeds.
- [ ] Game reaches the title/menu screen and starts a new game.
- [ ] Persian and English language selection displays correctly.
- [ ] Movement, light/heavy attack, dodge, block/parry, skills, and simultaneous touch work correctly.
- [ ] Ashkbus of Kushan's Turanian Arrowfall warning, dodge gaps, one-hit-per-volley protection, and stagger cancellation behave correctly.
- [ ] Anvil Warden's Forge Furrows behaves correctly.
- [ ] Pause/resume, Android Back, background/foreground, and lock/unlock work correctly.
- [ ] Save, fully close the app, relaunch, and confirm the QA save remains.
- [ ] Audio, music, and volume settings work.
- [ ] Check display cut-outs, touch target size, HUD overlap, and landscape layout.
- [ ] Play for 20–30 minutes; note approximate FPS, stutter, crashes, battery use, and heating.
- [ ] Test boss-phase changes and confirm old projectiles/pools do not keep damaging the player.

## Tester report / قالب گزارش

```text
Divslayer QA version: 0.43.0-qa
PR head: 6ecee4825b633d99b4eb50c74e6666f47fc04924
CI checkout: 144fd9b3fef86bbd608babe108c55601025f366c
Device model:
Android version:
RAM / storage (if known):
Display resolution (if known):
Install result:
Title/menu reached:
Language tested:
Movement / combat / touch:
Ashkbus Arrowfall:
Anvil Warden:
Boss phase cleanup:
Save / relaunch:
Audio:
Session duration:
Approximate FPS / frame-time (if measured):
Battery / thermal observations:
Crashes / bugs:
Steps to reproduce:
Screenshots / screen recording:
```

Share bug reports through [GitHub Issues](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues). Include the APK version and device model, but do not publish passwords, signing files, private account data, or personal information.

گزارش باگ را در [GitHub Issues](https://github.com/miladesmaeilpoor85-cell/Divslayer/issues) ثبت کن. نسخهٔ APK و مدل دستگاه را بنویس؛ اما رمز عبور، فایل امضا، اطلاعات خصوصی حساب یا اطلاعات شخصی را در Issue عمومی قرار نده.

## What the automated run proves / نتیجهٔ تست خودکار

- [Run 48498192674](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674) exported and signed the debug APK, verified the package and installed it on the **Android API 35 x86_64 emulator**. It passed the title → class-selection touch check, synthetic Shadowfen Continue and Matriarch dodge, Rostam Continue and charge lane, Hom swipe, and the Crypt restart/Continue check.
- [Hom swipe evidence](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674/artifacts/16380016703) and [Crypt restart evidence](https://github.com/miladesmaeilpoor85-cell/Divslayer/actions/runs/48498192674/artifacts/16380801383) are separate artifacts. The older November run's splash screenshot is historical; it is not the evidence for the checks above.
- The optional `upgrade_qa` lane was **skipped** on this pull-request run. The same-build synthetic Continue checks do not prove an old APK can be updated in place and keep its save. There is no physical-device, production-signing, store-acceptance, or commercial-rights clearance in this run.

در شبیه‌ساز API 35، بازشدن انتخاب شخصیت با لمس، ادامه از ذخیرهٔ مصنوعی Shadowfen و جاخالی در نبرد Matriarch، ادامه در میدان رستم، کشیدن صفحهٔ Hom و ادامه پس از راه‌اندازی دوبارهٔ سرداب تأیید شد. آزمون به‌روزرسانی از APK قبلی اجرا نشد. این نتایج تأیید گوشی واقعی یا آمادگی انتشار رسمی نیست.

## Physical testing still outstanding / آزمایش فیزیکی باقی‌مانده

The previous device reports in `ANDROID_DEVICE_QA.md` refer to older QA builds and do not count for artifact `16379951088`, even though the version label is also `0.43.0-qa`. Record the artifact ID and APK checksum with fresh results.

گزارش‌های قدیمی‌تر ثبت‌شده در `ANDROID_DEVICE_QA.md` مربوط به نسخه‌های قبلی QA هستند و نباید به‌عنوان آزمایش این APK جدید محسوب شوند. پیش از تکمیل مرحلهٔ QA بیرونی، گزارش تازه‌ای برای همین نسخه ثبت کن.
