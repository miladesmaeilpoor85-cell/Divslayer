# Android release APK structural preflight (local only)

The `ci/android-release-export-presets.cfg` non-Gradle APK preset must inherit
SDK values from the verified official Godot 4.7.2 template; explicit Gradle SDK
values are invalid when Gradle export is disabled. Preserve explicit values for
AAB/Gradle. The separate `ci/android-release-unsigned-split-presets.cfg` is only
for a private structural experiment: package `com.divslayer.release.candidate`,
provisional version, no signing, distinct ABI/version codes. Never upload or
install an unsigned candidate. Never substitute this identity for a confirmed
production package; neither file contains production keys.

From a disposable, exact-tree checkout, with verified Godot 4.7.2 editor +
matching `android_release.apk` and official Android Build Tools 36.0.0, copy
only the unsigned split preset to `export_presets.cfg`; import the project and
export `Android Unsigned Candidate arm64-v8a` and `Android Unsigned Candidate
armeabi-v7a` separately. Don't dispatch GitHub Actions or publish the outputs.

Run the read-only parser/validator on each candidate. Example for arm64:

```sh
python3 tools/android_release_apk_audit.py build/android/Divslayer-UNSIGNED-arm64-v8a.apk \
  --package com.divslayer.release.candidate --version-name 1.0.0-candidate \
  --version-code 12 --abi arm64-v8a --zipalign "$ANDROID_HOME/build-tools/36.0.0/zipalign"
# armeabi-v7a: corresponding filename, --version-code 11 --abi armeabi-v7a
python3 -m unittest tools.test_android_release_apk_audit -v
```

This preflight refuses duplicate or incorrect AndroidX provider authorities,
malformed binary manifests, wrong identity/SDK/ABI, a missing exported MAIN and
LAUNCHER in the same intent filter, debug builds, undeclared permissions,
size above the conservative Bazaar 150,000,000-byte budget, missing runtime
resources, source/test leakage, archive CRC failures, ELF PT_LOAD mismatches,
uncompressed native ZIP offset mismatches, and missing/failing official modern
`zipalign -c -P 16 4`. ARM64 uses 16 KiB ELF alignment; ARMv7 requires 4 KiB.
Compressed `.so` files are permitted only with `extractNativeLibs=true`.
The optional vibration permission is denied unless explicitly approved and
recorded with `--allow-permission android.permission.VIBRATE`.

Historical Godot non-Gradle debug export rewrote AndroidX Startup's authority
to the same `.fileprovider` string as FileProvider. Both must instead retain
distinct package-derived authorities. The validator rejects this regression;
it never repairs or modifies a binary. Prefer an official corrected template or
verified Gradle manifest merger before any production signing. If Godot's
current exporter reproduces the defect, the candidate fails and must be held.
Older Debian zipalign packages lacking `-P 16` are not release-compatible and
must not be treated as a successful fallback. Native ELF and ZIP checks are
structural; a real Android 16 KiB device/emulator test is still required.

The validator does not attest commercial licenses, signing, AAB, installation,
runtime or legal/store panel approval. Verify `apksigner`, certificate identity,
all bundled licenses and real-device QA separately on the exact signed final
artifact after owner authorization. No workflow is changed by this patch and
no signing key is generated; later production workflow integration must call
this validator BEFORE artifact upload and fail on any nonzero exit.

## Exact unsigned-only workaround for the known Godot authority defect

The proven Godot 4.7.2 non-Gradle exporter defect can be repaired before
production signing only, using the tightly restricted local tool below. This
is not a generic manifest editor and does not change any source game assets.
Prefer an official corrected exporter/template if available. If validation
fails for any reason other than the exact duplicate FileProvider authority,
hold the candidate; do not run this workaround as a generic fix.

```sh
python3 tools/android_unsigned_provider_repair.py \
  build/android/Divslayer-UNSIGNED-arm64-v8a.apk \
  build/android/Divslayer-UNSIGNED-arm64-v8a-authority-fixed.apk \
  --package com.divslayer.release.candidate \
  --zipalign "$ANDROID_HOME/build-tools/36.0.0/zipalign"
python3 tools/android_release_apk_audit.py \
  build/android/Divslayer-UNSIGNED-arm64-v8a-authority-fixed.apk \
  --package com.divslayer.release.candidate --version-name 1.0.0-candidate \
  --version-code 12 --abi arm64-v8a --zipalign "$ANDROID_HOME/build-tools/36.0.0/zipalign"
python3 -m unittest tools.test_android_unsigned_provider_repair -v
```

The tool refuses v1 signature metadata, v2/v3 Signing Blocks, overwrite,
unknown manifest layout, unexpected providers or package, already-correct
providers and shared/extra string references. It requires the exact two
expected non-exported provider names and duplicate authority text in two
distinct unstyled UTF16 records. Changes only InitializationProvider's one
unique string record, preserves every other string and XML node byte, validates
the entire decoded manifest afterward, repacks to a private temporary path,
realigns with official Build Tools 36.0.0 (`-P 16`), confirms all entry names and
compression types, CRC and SHA of all non-manifest contents unchanged, and
atomically writes a new unsigned candidate. Input remains unchanged. No key
or signing operation is allowed. Inspect actual AAPT2 XML tree diff and repeat
the full APK validator on the exact output, then verify all store rights and
other gates independently. Never upload an unsigned APK.

The root-verified unsigned ARM64 candidate for the frozen December 23 source
had precisely this defect; the repaired output passed the full structural
validator and `apksigner verify` correctly rejected it because it was unsigned.
No device-runtime claim is made. The optional theme icon resource warning and
any unrelated issue are not silently modified by this workaround.
