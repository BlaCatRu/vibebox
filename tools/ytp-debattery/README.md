# ytp-debattery

Removes the "disable battery optimization" dialog from `ytp.apk` by patching
ReVanced's `GmsCoreSupport.batteryOptimizationsEnabled()` to always return
`false`, so `checkGmsCore()` never shows the dialog. See the main repo
conversation history for the original analysis.

## Usage

```sh
tools/ytp-debattery/build.sh /path/to/new/ytp.apk
# -> /path/to/new/ytp-patched.apk (zipaligned, signed)

# or specify output path explicitly:
tools/ytp-debattery/build.sh /path/to/new/ytp.apk /path/to/output.apk
```

Installing: since the output is signed with `keystore/ytp-release.keystore`
(not the original developer's key), it will not install over an existing
install signed differently — uninstall the old APK first:

```sh
adb uninstall <package.name>
adb install /path/to/output.apk
```

## Requirements (already installed via Homebrew on this machine)

```sh
brew install apktool jadx
brew install --cask android-commandlinetools
JAVA_HOME=/opt/homebrew/opt/openjdk sdkmanager \
  --install "build-tools;35.0.0" \
  --sdk_root=/opt/homebrew/share/android-commandlinetools
```

## Keystore

`keystore/ytp-release.keystore` (alias `ytp`) is a self-signed key generated
for this project. Its password lives in `keystore/keystore.env`, which is
**gitignored** along with the `.keystore` file itself — never commit either
to version control. Both only exist on this machine; if you set up a new
machine, copy `tools/ytp-debattery/keystore/` over manually (not via git).

## If a future YTP update breaks the patch

`patch_smali.py` locates the method by name, not by line number, so minor
upstream changes (reordering, added comments) won't break it. It will fail
loudly (non-zero exit, clear message) instead of silently shipping an
unpatched APK if:
- `GmsCoreSupport.smali` moves to a different path, or
- `batteryOptimizationsEnabled()` is renamed/restructured.

In that case, re-run the manual analysis (decompile with `apktool d`, grep
for `isIgnoringBatteryOptimizations` / `BatteryOptimization` under `smali*/`)
and update `METHOD_RE` / `PATCHED_BLOCK` in `patch_smali.py` accordingly.
