#!/usr/bin/env python3
"""
Patches app/revanced/extension/shared/patches/GmsCoreSupport.smali so that
batteryOptimizationsEnabled() always returns false, which stops
checkGmsCore() from ever showing the "disable battery optimization" dialog.

Finds the method by name (not by line number), so it should keep working
across YTP updates as long as ReVanced doesn't rename/restructure it.

Usage: patch_smali.py <decoded_apk_dir>
Exits non-zero (with an explanation) if the target method can't be found,
so the build script stops instead of silently shipping an unpatched APK.
"""
import re
import sys
from pathlib import Path

TARGET_REL = "app/revanced/extension/shared/patches/GmsCoreSupport.smali"

PATCHED_BLOCK = """.method private static batteryOptimizationsEnabled(Landroid/content/Context;)Z
    .locals 1

    # Patched: always report that battery optimizations are not enabled,
    # so checkGmsCore() never shows the "disable battery optimization" dialog.
    const/4 v0, 0x0

    return v0
.end method"""

METHOD_RE = re.compile(
    r"\.method private static batteryOptimizationsEnabled\(Landroid/content/Context;\)Z"
    r".*?"
    r"\.end method",
    re.DOTALL,
)


def find_target(decoded_dir: Path) -> Path:
    matches = sorted(decoded_dir.glob(f"smali*/{TARGET_REL}"))
    if not matches:
        sys.exit(
            f"ERROR: could not find {TARGET_REL} under any smali*/ folder in "
            f"{decoded_dir}. The class may have moved or been renamed upstream — "
            f"inspect manually before patching."
        )
    if len(matches) > 1:
        sys.exit(f"ERROR: found multiple candidates: {matches}. Inspect manually.")
    return matches[0]


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit(f"Usage: {sys.argv[0]} <decoded_apk_dir>")
    decoded_dir = Path(sys.argv[1])
    target = find_target(decoded_dir)
    text = target.read_text()

    if PATCHED_BLOCK in text:
        print(f"OK: {target} already patched, nothing to do.")
        return

    new_text, count = METHOD_RE.subn(PATCHED_BLOCK, text)
    if count == 0:
        sys.exit(
            f"ERROR: batteryOptimizationsEnabled() method not found in {target}. "
            f"Its signature/body may have changed upstream — inspect manually, "
            f"update METHOD_RE/PATCHED_BLOCK in this script, then retry."
        )
    if count > 1:
        sys.exit(f"ERROR: matched {count} times in {target}, expected exactly 1.")

    target.write_text(new_text)
    print(f"OK: patched {target}")


if __name__ == "__main__":
    main()
